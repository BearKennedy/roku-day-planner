sub init()
    m.maxEventRows = 6
    m.maxTodoRows = 7
    m.maxNewsRows = 4
    m.pageSeconds = { "plannerPage": 60, "newsPage": 30, "habitPage": 20 }
    m.refreshSeconds = 900
    m.retrySeconds = 60 ' Sooner after a failure, such as Wi-Fi not being up yet.

    for each id in ["stage", "pages", "plannerPage", "newsPage", "habitPage", "date", "clock", "dayTitle", "eventRows", "emptyDay", "moreEvents", "todoTitle", "todoRows", "emptyTodos", "newsTitle", "newsRows", "status", "boot", "slide", "slideMove", "shiftMove", "reveal", "dayMove", "dayMoveRows", "dataFade", "clockTimer", "pageTimer", "refreshTimer"]
        m[id] = m.top.findNode(id)
    end for
    applyTheme()

    m.data = invalid
    m.news = invalid
    m.newsStart = 0 ' First headline to show next time.
    m.dayOffset = 0 ' 0 = today, 1 = tomorrow, -1 = yesterday
    m.page = "plannerPage"
    m.booting = true
    m.sliding = false
    m.redrawAfterSlide = false
    m.shiftStep = 0
    m.lastMinute = -1

    m.clockTimer.observeField("fire", "onClockTick")
    m.pageTimer.observeField("fire", "onPageTimer")
    m.refreshTimer.observeField("fire", "onRefresh")
    m.boot.observeField("handover", "finishBoot")
    m.slide.observeField("state", "onSlideState")
    m.clockTimer.control = "start"
    onClockTick()

    ' Loading starts behind the boot animation, so it costs no extra waiting.
    m.dataTask = CreateObject("roSGNode", "DataTask")
    m.dataTask.observeField("result", "onDataLoaded")
    m.dataTask.observeField("news", "onNewsLoaded")
    m.dataTask.observeField("problem", "onLoadFinished")
    m.dataTask.control = "RUN"
    m.top.setFocus(true)
end sub

sub applyTheme()
    m.colors = Theme()
    m.top.backgroundUri = ""
    m.top.backgroundColor = m.colors.background
    styles = {
        date: [66, m.colors.text], clock: [84, m.colors.text],
        dayTitle: [48, m.colors.events[1]], todoTitle: [48, m.colors.events[2]], newsTitle: [48, m.colors.events[3]],
        emptyDay: [45, m.colors.muted], emptyTodos: [42, m.colors.muted],
        moreEvents: [33, m.colors.muted], status: [30, m.colors.muted]
    }
    for each id in styles
        m[id].font.size = styles[id][0]
        m[id].color = styles[id][1]
    end for
end sub

' ---------- Loading ----------

sub onDataLoaded()
    isFirst = m.data = invalid
    m.data = m.dataTask.result
    m.status.text = m.data.status
    m.emptyDay.text = "Nothing scheduled"
    m.emptyDay.color = m.colors.muted
    m.todoTitle.visible = true
    renderDay()
    if isFirst and not m.booting then m.dataFade.control = "start"
end sub

' Drawn when the news screen next slides in, never while it's being read.
sub onNewsLoaded()
    m.news = m.dataTask.news
end sub

' Runs after every download, good or bad. A failure leaves the last good data up.
sub onLoadFinished()
    problem = m.dataTask.problem
    seconds = m.refreshSeconds
    if problem <> ""
        seconds = m.retrySeconds
        if m.data = invalid
            m.emptyDay.text = "! Can't load your calendar" + Chr(10) + problem + ". Trying again in a minute."
            m.emptyDay.color = m.colors.problem
        else
            m.status.text = "! " + problem + "  |  " + m.data.status
        end if
    end if
    startTimer(m.refreshTimer, seconds)
end sub

sub onRefresh()
    m.dataTask.useSaved = false
    m.dataTask.control = "RUN"
end sub

' Checks every second but redraws only when the minute changes.
sub onClockTick()
    now = LocalNow()
    minute = now \ 60
    if minute = m.lastMinute then return
    m.lastMinute = minute
    m.date.text = FormatDate(now)
    m.clock.text = FormatTime(now)
    renderDay()
end sub

' ---------- Drawing ----------

' Draws the schedule and to-dos for whichever day is being viewed.
sub renderDay()
    if m.data = invalid then return
    if m.sliding
        ' Rebuilding rows mid-slide would make a slow Roku stutter.
        m.redrawAfterSlide = true
        return
    end if
    now = LocalNow()
    dayStart = StartOfDay(now) + m.dayOffset * 86400
    day = SplitTodos(EventsForDay(m.data.events, dayStart))
    renderEvents(day.events, dayStart, now)
    renderTodos(day.todos)
end sub

sub renderEvents(events as object, dayStart as integer, now as integer)
    highlight = -1
    if m.dayOffset = 0 then highlight = PickHighlightIndex(events, now)

    m.dayTitle.text = DayTitle(m.dayOffset, dayStart)
    m.emptyDay.visible = (events.count() = 0)

    first = FirstVisibleRow(events.count(), highlight, m.maxEventRows)
    last = first + m.maxEventRows - 1
    if last > events.count() - 1 then last = events.count() - 1

    clearRows(m.eventRows)
    y = 0
    for i = first to last
        event = events[i]
        row = m.eventRows.createChild("EventRow")
        row.translation = [0, y]
        row.row = {
            time: eventTime(event, dayStart),
            title: event.title,
            detail: eventDetail(event, dayStart),
            state: EventState(event, now, i = highlight),
            highlighted: (i = highlight),
            color: EventColor(event)
        }
        y = y + 112
        if i = highlight then y = y + 30 ' The highlighted row is taller.
    end for
    m.moreEvents.text = HiddenRowsText(first, events.count() - 1 - last)
end sub

function eventTime(event as object, dayStart as integer) as string
    if event.allDay then return "All day"
    if event.startSec < dayStart then return "Ongoing"
    return FormatTime(event.startSec)
end function

function eventDetail(event as object, dayStart as integer) as string
    if event.allDay then return event.location
    if event.endSec = event.startSec then return event.location
    detail = "until " + FormatTime(event.endSec)
    if event.endSec > dayStart + 86400 then detail = "until " + FormatDate(event.endSec)
    if event.location <> "" then detail = detail + "  |  " + event.location
    return detail
end function

sub renderTodos(todos as object)
    m.emptyTodos.visible = (todos.count() = 0)
    clearRows(m.todoRows)

    ' If they don't all fit, the last line says how many are left.
    shown = todos.count()
    if shown > m.maxTodoRows then shown = m.maxTodoRows - 1
    for i = 0 to shown - 1
        addPicture(m.todoRows, "check.png", [0, i * 96 + 16], 20, 20, m.colors.events[2])
        addText(m.todoRows, todos[i], [36, i * 96], 522, 42)
    end for
    if shown < todos.count()
        more = addText(m.todoRows, "+ " + (todos.count() - shown).toStr() + " more", [36, shown * 96], 522, 42)
        more.color = m.colors.muted
    end if
end sub

' Shows the next few headlines, so each visit to the news screen has new ones.
sub renderNews()
    clearRows(m.newsRows)
    m.newsTitle.text = "News  |  " + m.news.source
    headlines = m.news.headlines
    if m.newsStart >= headlines.count() then m.newsStart = 0
    last = m.newsStart + m.maxNewsRows - 1
    if last > headlines.count() - 1 then last = headlines.count() - 1
    for i = m.newsStart to last
        slot = i - m.newsStart
        y = slot * 168
        addPicture(m.newsRows, "tile.9.png", [0, y], 1716, 156, m.colors.tile)
        addPicture(m.newsRows, "bar.9.png", [14, y + 20], 8, 116, m.colors.events[slot])
        headline = addText(m.newsRows, headlines[i], [36, y], 1644, 54)
        headline.height = 156
        headline.vertAlign = "center"
    end for
    m.newsStart = last + 1
end sub

function addText(parent as object, text as string, position as object, width as integer, size as integer) as object
    label = parent.createChild("Label")
    label.font = "font:MediumBoldSystemFont"
    label.font.size = size
    label.color = m.colors.text
    label.width = width
    label.wrap = true
    label.maxLines = 2
    label.translation = position
    label.text = text
    return label
end function

' The pictures are plain white, so blendColor sets their real color.
sub addPicture(parent as object, file as string, position as object, width as integer, height as integer, color as string)
    picture = parent.createChild("Poster")
    picture.uri = "pkg:/images/" + file
    picture.width = width
    picture.height = height
    picture.blendColor = color
    picture.translation = position
end sub

sub clearRows(group as object)
    group.removeChildrenIndex(group.getChildCount(), 0)
end sub

' ---------- Moving between screens ----------

' The boot animation is done, or a key was pressed to skip it.
sub finishBoot()
    if not m.booting then return
    m.booting = false
    m.top.removeChild(m.boot)
    m.boot = invalid
    m.reveal.control = "start"
    startTimer(m.pageTimer, m.pageSeconds.plannerPage)
end sub

' Planner, news, habits, and round again. News is skipped until it has loaded.
sub onPageTimer()
    following = "plannerPage"
    if m.page = "plannerPage" and m.news <> invalid
        following = "newsPage"
    else if m.page <> "habitPage" and m.data <> invalid
        following = "habitPage"
    end if

    ' Draw the page that's about to appear first, then move.
    if following = "newsPage"
        renderNews()
    else if following = "habitPage"
        m.habitPage.content = { habit: m.data.habit, today: LocalNow() \ 86400 }
        m.habitPage.arriving = true
    else
        m.dayOffset = 0 ' In case someone browsed to another day and left.
        renderDay()
    end if
    m.shiftStep = (m.shiftStep + 1) mod 4
    showPage(following)
end sub

sub showPage(page as string)
    startTimer(m.pageTimer, m.pageSeconds[page])
    shift = [[0, 0], [6, 3], [0, 6], [-6, 3]][m.shiftStep]
    if page = m.page and m.stage.translation[0] = shift[0] and m.stage.translation[1] = shift[1] then return

    m.reveal.control = "finish"
    m.slide.control = "stop"
    onSlideStopped()

    ' The planner comes back in from the left, and the others from the right.
    side = 0
    if page <> m.page
        side = 1920
        if page = "plannerPage" then side = -1920
        m[page].translation = [side, 0]
        m[page].visible = true
        m.page = page
    end if
    m.slideMove.keyValue = [[0, 0], [-side, 0]]
    m.shiftMove.keyValue = [m.stage.translation, shift]
    m.sliding = true
    m.slide.control = "start"
end sub

sub onSlideState()
    if m.slide.state = "stopped" then onSlideStopped()
end sub

' Puts the page that just arrived at the origin and hides the rest.
sub onSlideStopped()
    if not m.sliding then return
    m.sliding = false
    for each id in m.pageSeconds
        m[id].visible = (id = m.page)
    end for
    m[m.page].translation = [0, 0]
    m.pages.translation = [0, 0]
    if m.redrawAfterSlide
        m.redrawAfterSlide = false
        renderDay()
    end if
end sub

sub startTimer(timer as object, seconds as integer)
    timer.control = "stop"
    timer.duration = seconds
    timer.control = "start"
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key <> "left" and key <> "right" and key <> "OK" then return false
    if m.booting
        finishBoot()
        return true
    end if

    before = m.dayOffset
    if key = "left"
        moveDay(-1)
    else if key = "right"
        moveDay(1)
    else
        m.dayOffset = 0
    end if
    renderDay()
    if m.dayOffset <> before
        ' The new day comes in from the side it's on.
        side = 80
        if m.dayOffset < before then side = -80
        m.dayMoveRows.keyValue = [[102 + side, 267], [102, 267]]
        m.dayMove.control = "start"
    end if
    showPage("plannerPage") ' These keys also return to the planner and restart its timer.
    return true
end function

' Stops at the edges of the loaded range, where an empty day would be misleading.
sub moveDay(change as integer)
    if m.data = invalid then return
    target = LocalNow() \ 86400 + m.dayOffset + change
    if target >= m.data.firstDay and target <= m.data.lastDay then m.dayOffset = m.dayOffset + change
end sub
