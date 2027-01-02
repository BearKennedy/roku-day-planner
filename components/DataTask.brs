sub init()
    m.top.functionName = "loadData"
end sub

' Runs on the Task thread: once at launch, then each time the scene refreshes.
' The calendar and the news load separately, so one failing can't affect the other.
sub loadData()
    configText = ReadAsciiFile("pkg:/config/config.json")
    link = CalendarLink(configText)
    if link = ""
        sample = GetSampleData(StartOfDay(LocalNow()))
        sample.append(SplitHabits(sample.events, LocalNow() \ 86400))
        m.top.result = sample
        m.top.news = sample.news
        m.top.problem = ""
        return
    end if

    problem = loadCalendar(link)
    loadNews(NewsLink(configText))
    m.top.problem = problem ' Last, because it starts the timer for the next load.
end sub

' Returns "" if it worked, or a short reason to show on screen.
function loadCalendar(link as string) as string
    if m.top.useSaved
        saved = LoadSavedCalendar()
        if saved <> invalid then publish(saved.text, saved.savedUtc)
    end if

    response = download(link)
    if response.problem <> "" then return response.problem

    now = CreateObject("roDateTime").asSeconds()
    if not publish(response.text, now) then return "Link didn't return a calendar"
    SaveCalendar(response.text, now)
    return ""
end function

' If this fails, the headlines already on screen simply stay.
sub loadNews(link as string)
    if link = "" then return
    news = ParseNews(download(link).text)
    if news <> invalid then m.top.news = news
end sub

' Reads the calendar text and hands it to the screen. False if it isn't valid.
function publish(text as string, updatedUtc as integer) as boolean
    today = LocalNow() \ 86400
    firstDay = today - 30
    lastDay = today + 90
    ' The habit grid shows the whole year, so those events go back to January 1.
    habitsFrom = DayNumber(DateParts(today).year, 1, 1)
    if habitsFrom > firstDay then habitsFrom = firstDay
    events = ParseIcs(text, firstDay, lastDay, habitsFrom)
    if events = invalid then return false

    updated = UtcToWall(invalid, updatedUtc)
    status = "Last updated " + FormatTime(updated)
    if updated \ 86400 <> today then status = status + ", " + FormatDate(updated)
    split = SplitHabits(events, today)
    m.top.result = { events: split.events, habit: split.habit, status: status, firstDay: firstDay, lastDay: lastDay }
    return true
end function

function download(link as string) as object
    port = CreateObject("roMessagePort")
    request = CreateObject("roUrlTransfer")
    request.setMessagePort(port)
    request.setCertificatesFile("common:/certs/ca-bundle.crt")
    request.initClientCertificates()
    request.enableEncodings(true)
    request.setUrl(link)

    if not request.asyncGetToString() then return { text: "", problem: "Can't reach calendar" }
    msg = wait(30000, port)
    if msg = invalid
        request.asyncCancel()
        return { text: "", problem: "Calendar timed out" }
    end if
    ' getFailureReason() can contain the link, so only the code is ever shown.
    code = msg.getResponseCode()
    if code = 200 then return { text: msg.getString(), problem: "" }
    if code > 0 then return { text: "", problem: "Calendar error " + code.toStr() }
    return { text: "", problem: "Can't reach calendar" }
end function

' cachefs:/ survives closing the app, though Roku may clear it if space runs low.
sub SaveCalendar(text as string, savedUtc as integer)
    WriteAsciiFile("cachefs:/calendar.ics", text)
    WriteAsciiFile("cachefs:/saved-at.txt", savedUtc.toStr())
end sub

function LoadSavedCalendar() as object
    text = ReadAsciiFile("cachefs:/calendar.ics")
    savedAt = ReadAsciiFile("cachefs:/saved-at.txt")
    if text = "" or savedAt = "" then return invalid
    return { text: text, savedUtc: savedAt.toInt() }
end function
