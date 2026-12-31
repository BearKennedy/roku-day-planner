sub init()
    m.maxEventRows = 6
    m.maxTodoRows = 7
    m.maxNewsRows = 4
    m.plannerSeconds = 60
    m.newsSeconds = 30
    m.refreshSeconds = 900
    m.retrySeconds = 60 ' Sooner after a failure, such as Wi-Fi not being up yet.

    m.top.backgroundUri = ""
    m.top.backgroundColor = "0x0B0F14FF"

    for each id in ["stage", "pages", "date", "clock", "dayTitle", "eventRows", "emptyDay", "moreEvents", "todoRows", "emptyTodos", "moreTodos", "newsTitle", "newsRows", "status", "slide", "slideMove", "clockTimer", "pageTimer", "refreshTimer"]
        m[id] = m.top.findNode(id)
    end for
    sizes = { date: 66, clock: 84, dayTitle: 48, todoTitle: 48, newsTitle: 48, emptyDay: 45, moreEvents: 33, emptyTodos: 42, moreTodos: 33, status: 30 }
    for each id in sizes
        m.top.findNode(id).font.size = sizes[id]
    end for

    m.data = invalid
    m.news = invalid
    m.newsStart = 0 ' First headline to show next time.
    m.emptyDay.text = "Loading your calendar..."
    m.dayOffset = 0 ' 0 = today, 1 = tomorrow, -1 = yesterday
    m.onNews = false
    m.shiftStep = 0
    m.lastMinute = -1

    m.clockTimer.observeField("fire", "onClockTick")
    m.pageTimer.observeField("fire", "onPageTimer")
    m.clockTimer.control = "start"
    onClockTick()

    m.dataTask = CreateObject("roSGNode", "DataTask")
    m.dataTask.observeField("result", "onDataLoaded")
    m.dataTask.observeField("news", "onNewsLoaded")
    m.dataTask.observeField("problem", "onLoadFinished")
    m.refreshTimer.observeField("fire", "onRefresh")
    m.dataTask.control = "RUN"

    startTimer(m.pageTimer, m.plannerSeconds)
    m.top.setFocus(true)
end sub

sub onDataLoaded()
    m.data = m.dataTask.result
    m.status.text = m.data.status
    m.emptyDay.text = "Nothing scheduled"
    renderDay()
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
            m.emptyDay.text = problem
        else
            m.status.text = problem + "  |  " + m.data.status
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
    for i = first to last
        event = events[i]
        row = m.eventRows.createChild("EventRow")
        row.translation = [0, (i - first) * 112]
        row.row = {
            time: eventTime(event, dayStart),
            title: event.title,
            detail: eventDetail(event, dayStart),
            highlighted: (i = highlight),
            past: (event.endSec <= now)
        }
    end for

    hidden = events.count() - (last - first + 1)
    m.moreEvents.text = ""
    if hidden > 0 then m.moreEvents.text = "+ " + hidden.toStr() + " more"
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
    m.moreTodos.text = ""
    if todos.count() > m.maxTodoRows then m.moreTodos.text = "+ " + (todos.count() - m.maxTodoRows).toStr() + " more"

    clearRows(m.todoRows)
    for i = 0 to todos.count() - 1
        if i >= m.maxTodoRows then exit for
        bullet = m.todoRows.createChild("Rectangle")
        bullet.update({ width: 12, height: 12, color: "0xFFC247FF", translation: [0, i * 96 + 15] })
        addText(m.todoRows, todos[i], [36, i * 96], 522, 42)
    end for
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
        addText(m.newsRows, headlines[i], [0, (i - m.newsStart) * 168], 1716, 54)
    end for
    m.newsStart = last + 1
end sub

sub addText(parent as object, text as string, position as object, width as integer, size as integer)
    label = parent.createChild("Label")
    label.font = "font:MediumBoldSystemFont"
    label.font.size = size
    label.color = "0xF5F7F9FF"
    label.width = width
    label.wrap = true
    label.maxLines = 2
    label.translation = position
    label.text = text
end sub

sub clearRows(group as object)
    group.removeChildrenIndex(group.getChildCount(), 0)
end sub

' ---------- Moving between screens ----------

sub onPageTimer()
    if m.onNews
        showPage(false)
    else
        ' Go back to today, in case someone browsed to another day and left.
        m.dayOffset = 0
        if m.news <> invalid then renderNews()
        showPage(m.news <> invalid)
        renderDay()
    end if
    shiftStage()
end sub

sub showPage(news as boolean)
    seconds = m.plannerSeconds
    if news then seconds = m.newsSeconds
    startTimer(m.pageTimer, seconds)

    if news = m.onNews then return
    m.onNews = news
    target = 0
    if news then target = -1920
    m.slide.control = "stop"
    m.slideMove.keyValue = [m.pages.translation, [target, 0]]
    m.slide.control = "start"
end sub

sub startTimer(timer as object, seconds as integer)
    timer.control = "stop"
    timer.duration = seconds
    timer.control = "start"
end sub

sub shiftStage()
    offsets = [[0, 0], [6, 3], [0, 6], [-6, 3]]
    m.shiftStep = (m.shiftStep + 1) mod offsets.count()
    m.stage.translation = offsets[m.shiftStep]
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "left"
        moveDay(-1)
    else if key = "right"
        moveDay(1)
    else if key = "OK"
        m.dayOffset = 0
    else
        return false
    end if
    showPage(false) ' Any of these keys also returns to the planner and restarts its timer.
    renderDay()
    return true
end function

' Stops at the edges of the loaded range, where an empty day would be misleading.
sub moveDay(change as integer)
    if m.data = invalid then return
    target = LocalNow() \ 86400 + m.dayOffset + change
    if target >= m.data.firstDay and target <= m.data.lastDay then m.dayOffset = m.dayOffset + change
end sub
