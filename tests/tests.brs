' Run with: npm test
sub main()
    m.passed = 0
    m.failed = 0
    testBasics()
    testRecurring()
    testTimeZones()
    testBadInput()
    testDayLogic()
    testHabits()
    testConfig()
    testNews()
    print "RESULT passed=" + m.passed.toStr() + " failed=" + m.failed.toStr()
end sub

sub testBasics()
    m.group = "basic"
    text = ReadAsciiFile("pkg:/tests/fixtures/basic.ics")
    day(text, "2026-01-15", "09:30-10:30 Dentist", "UTC time shown as Central; cancelled event hidden")
    day(text, "2026-01-16", "09:00-10:00 Planning meeting with a title long enough that the calendar file has to split it across two extra lines", "folded lines are joined")
    day(text, "2026-01-17", "09:00-10:00 Commas, semicolons; a back\slash and a line break", "escaped characters")
    day(text, "2026-01-18", "ALLDAY Mom's birthday", "all-day event")
    day(text, "2026-01-19", "", "all-day event ends the day before DTEND")
    day(text, "2026-01-20", "ALLDAY Road trip", "multi-day: first day")
    day(text, "2026-01-22", "ALLDAY Road trip", "multi-day: last day")
    day(text, "2026-01-23", "", "multi-day: day after")
    day(text, "2026-01-24", "22:00-06:30 Overnight train", "past midnight: first day")
    day(text, "2026-01-25", "22:00-06:30 Overnight train", "past midnight: second day")
    day(text, "2026-01-26", "09:00-10:30 Has an alarm", "DURATION works and the alarm inside is ignored")
    day(text, "2026-01-27", "09:00-09:00 Reminder", "event with no end")
    day(text, "2026-01-28", "09:00-10:00 Café ☕ visit", "quoted parameter and accented text")
    events = ParseIcs(text, dayNum("2026-01-15"), dayNum("2026-01-15"))
    check("location is unescaped", events[0].location, "Main Street Dental, Suite 4")
end sub

sub testRecurring()
    m.group = "recurring"
    text = ReadAsciiFile("pkg:/tests/fixtures/recurring.ics")
    day(text, "2026-01-05", "09:00-09:15 Standup", "first occurrence")
    day(text, "2026-01-06", "", "not on other weekdays")
    day(text, "2026-01-07", "", "EXDATE removes one")
    day(text, "2026-01-09", "14:00-14:15 Standup (moved)", "edited occurrence replaces the original")
    day(text, "2026-01-12", "", "cancelled occurrence, named in UTC")
    day(text, "2026-01-14", "09:00-09:15 Standup", "series carries on")
    day(text, "2026-02-17", "10:00-11:00 Physio (3 visits)", "COUNT: last one")
    day(text, "2026-02-24", "", "COUNT: stops")
    day(text, "2026-02-12", "18:00-19:00 Class until the 12th", "UNTIL is inclusive")
    day(text, "2026-02-10", "10:00-11:00 Physio (3 visits); 18:00-19:00 Class until the 12th; 19:00-21:00 Book club", "several on one day, second Tuesday")
    day(text, "2026-01-30", "ALLDAY Payday; 09:00-09:15 Standup", "every two weeks")
    day(text, "2026-01-23", "09:00-09:15 Standup", "every two weeks: week off")
    day(text, "2026-02-28", "ALLDAY Rent due", "last day of a short month")
    day(text, "2026-02-14", "ALLDAY Anniversary", "yearly since 1999")
    day(text, "2027-02-28", "ALLDAY Rent due", "leap day event skips a normal year")
    day(text, "2028-02-29", "ALLDAY Leap day; ALLDAY Rent due", "leap day event returns", true)
    day(text, "2026-03-18", "ALLDAY Holiday week; 09:00-09:15 Standup", "repeating multi-day event: last day")
    day(text, "2027-03-18", "", "EXDATE on a multi-day event clears all its days")
    day(text, "2026-04-05", "12:00-13:00 Extra dates", "RDATE adds dates")
end sub

sub testTimeZones()
    m.group = "time zones"
    text = ReadAsciiFile("pkg:/tests/fixtures/timezones.ics")
    day(text, "2026-03-02", "09:00-10:00 Weekly 9 AM", "before clocks change")
    day(text, "2026-03-09", "09:00-10:00 Weekly 9 AM", "still 9 AM after clocks change")
    day(text, "2026-11-02", "09:00-10:00 Weekly 9 AM", "still 9 AM after clocks change back")
    day(text, "2026-01-15", "08:00-09:00 New York call", "another zone")
    day(text, "2026-03-04", "09:00-10:00 London call", "London, 6 hours ahead")
    day(text, "2026-03-11", "10:00-11:00 London call", "London, 5 hours ahead while only the US has changed")
    day(text, "2026-04-01", "09:00-10:00 London call", "London, 6 hours ahead again")
    day(text, "2026-01-20", "09:00-10:00 Winter UTC", "UTC in winter")
    day(text, "2026-07-01", "10:00-11:00 Summer UTC", "UTC in summer")
    day(text, "2026-03-08", "03:30-03:30 Skipped hour", "2:30 AM doesn't exist in spring")
    day(text, "2026-11-01", "01:30-02:30 Repeated hour", "1:30 AM happens twice in fall")
    day(text, "2026-01-22", "08:00-09:00 No zone", "time with no zone")
    day(text, "2026-01-23", "08:00-09:00 Unknown zone", "unknown zone is shown as written")
    day(text, "2026-01-24", "21:30-22:30 Crosses midnight in UTC", "lands on the local day")
end sub

sub testBadInput()
    m.group = "bad input"
    check("web page is rejected", ParseIcs("<html>Sign in</html>", 0, 1) = invalid, true)
    check("cut-off file is rejected", ParseIcs("BEGIN:VCALENDAR" + Chr(10) + "BEGIN:VEVENT", 0, 1) = invalid, true)
    empty = ParseIcs("BEGIN:VCALENDAR" + Chr(10) + "END:VCALENDAR", 0, 1)
    check("empty calendar is fine", empty.count(), 0)
    nl = Chr(10)
    mixed = "BEGIN:VCALENDAR" + nl + "junk" + nl + "BEGIN:VEVENT" + nl + "SUMMARY:No date" + nl + "END:VEVENT" + nl + "BEGIN:VEVENT" + nl + "DTSTART:garbage" + nl + "END:VEVENT" + nl
    mixed = mixed + "BEGIN:VEVENT" + nl + "DTSTART;VALUE=DATE:20260110" + nl + "RRULE:FREQ=HOURLY" + nl + "END:VEVENT" + nl + "END:VCALENDAR"
    day(mixed, "2026-01-10", "ALLDAY (No title)", "broken events are skipped, unsupported rule shows once")
end sub

sub testDayLogic()
    m.group = "day logic"
    check("midnight", FormatTime(0), "12:00 AM")
    check("noon", FormatTime(43200), "12:00 PM")
    check("afternoon", FormatTime(48600), "1:30 PM")

    today = dayNum("2026-01-15") * 86400
    sample = SplitTodos(EventsForDay(GetSampleData(today).events, today))
    check("to-dos are split out", FormatJson(sample.todos), FormatJson(["Take out the trash", "Pay the electric bill", "Update resume", "Call the vet"]))
    check("before the first event", highlighted(sample.events, today, 6.0), "Morning workout")
    check("between events", highlighted(sample.events, today, 15.0), "Grocery run")
    check("newest wins an overlap", highlighted(sample.events, today, 11.0), "Dentist")
    check("day is over", highlighted(sample.events, today, 22.5), "none")
    nested = [{ allDay: false, startSec: 0, endSec: 100 }, { allDay: false, startSec: 20, endSec: 40 }]
    check("back to the longer event", PickHighlightIndex(nested, 50), 0)
    check("both overlapping events are on now", EventState(nested[0], 30, false) + EventState(nested[1], 30, true), "nownow")
    check("next event", EventState(nested[1], 10, true), "next")
    check("finished event", EventState(nested[1], 40, false), "past")
    check("all-day event has no tag", EventState({ allDay: true, startSec: 0, endSec: 86400 }, 50, false), "")
    check("hidden rows", HiddenRowsText(1, 2) + "|" + HiddenRowsText(0, 3) + "|" + HiddenRowsText(0, 0), "1 earlier, 2 later|3 later|")
    check("same title, same color", EventColor({ title: " GYM", allDay: false }), EventColor({ title: "gym", allDay: false }))
    check("all-day events are silver", EventColor({ title: "gym", allDay: true }), Theme().muted)
end sub

sub testHabits()
    m.group = "habits"
    today = dayNum("2026-03-10")
    events = [
        { title: "Habit: Run", location: "", allDay: true, startSec: (today - 3) * 86400, endSec: (today - 1) * 86400 },
        { title: "habit:gym", location: "", allDay: false, startSec: (today - 1) * 86400 + 82800, endSec: today * 86400 + 3600 },
        { title: "habit: later", location: "", allDay: true, startSec: (today + 1) * 86400, endSec: (today + 2) * 86400 },
        { title: "Dentist", location: "", allDay: true, startSec: today * 86400, endSec: (today + 1) * 86400 }
    ]
    split = SplitHabits(events, today)
    lit = LitDays(split.habit.days, today)
    check("habits leave the schedule", split.events.count(), 1)
    check("newest habit up to today gives the name", split.habit.name, "gym")
    check("multi-day lights each day, past midnight lights only the first, future stays dark", lit.count(), 3)
    check("today not done yet keeps the streak", HabitStreak(lit, today), 3)
    check("a missed day ends the streak", HabitStreak(lit, today + 1), 0)
    check("done today counts", HabitStreak([today - 3, today - 1, today], today), 2)
    check("summary", HabitSummary(lit, today), "3 days this year  |  3 in a row")
    check("one day", HabitSummary([today - 9], today), "1 day this year")
    check("last year isn't counted", LitDays(split.habit.days, dayNum("2027-01-01")).count(), 0)

    br = Chr(10)
    text = "BEGIN:VCALENDAR" + br
    for each title in ["habit: run", "Old lunch"]
        text = text + "BEGIN:VEVENT" + br + "UID:" + title + br + "DTSTART;VALUE=DATE:20260102" + br + "SUMMARY:" + title + br + "END:VEVENT" + br
    end for
    events = ParseIcs(text + "END:VCALENDAR", today - 30, today + 90, dayNum("2026-01-01"))
    check("only habits are read from January 1", events.count(), 1)
    check("and it is the habit", events[0].title, "habit: run")
end sub

sub testConfig()
    m.group = "config"
    q = Chr(34)
    check("reads the link", CalendarLink("{" + q + "icalUrl" + q + ": " + q + " https://example.com/a.ics " + q + "}"), "https://example.com/a.ics")
    check("webcal becomes https", CalendarLink("{" + q + "icalUrl" + q + ": " + q + "webcal://example.com/a.ics" + q + "}"), "https://example.com/a.ics")
    check("plain http is refused", CalendarLink("{" + q + "icalUrl" + q + ": " + q + "http://example.com/a.ics" + q + "}"), "")
    check("placeholder is ignored", CalendarLink(ReadAsciiFile("pkg:/config/config.example.json")), "")
    check("missing file", CalendarLink(""), "")
    check("broken file", CalendarLink("{ oops"), "")
    check("news defaults to NPR", NewsLink("{}"), "https://feeds.npr.org/1001/rss.xml")
    check("news can be changed", NewsLink("{" + q + "newsUrl" + q + ": " + q + "https://example.com/rss" + q + "}"), "https://example.com/rss")
    check("news can be turned off", NewsLink("{" + q + "newsUrl" + q + ": " + q + q + "}"), "")
end sub

sub testNews()
    m.group = "news"
    news = ParseNews(ReadAsciiFile("pkg:/tests/fixtures/news.xml"))
    check("source name", news.source, "Example News")
    check("headlines, with blank ones skipped", FormatJson(news.headlines), FormatJson(["Parks & trails reopen", "Team's comeback <wins> it", "Third story"]))
    check("web page is rejected", ParseNews("<html><body>Sign in</body></html>") = invalid, true)
    check("broken feed is rejected", ParseNews("<rss><channel><item>") = invalid, true)
    check("empty download is rejected", ParseNews("") = invalid, true)
end sub

' ---------- Helpers ----------

' Compares everything on one day, written as "09:00-10:00 Title; ...".
sub day(text as string, dateText as string, want as string, label as string, sorted = false as boolean)
    n = dayNum(dateText)
    lines = []
    for each event in EventsForDay(ParseIcs(text, n - 3, n + 3), n * 86400)
        if event.allDay
            lines.push("ALLDAY " + event.title)
        else
            lines.push(clock24(event.startSec) + "-" + clock24(event.endSec) + " " + event.title)
        end if
    end for
    if sorted then lines.sort()
    check(dateText + " " + label, lines.join("; "), want)
end sub

function highlighted(events as object, today as integer, hour as float) as string
    i = PickHighlightIndex(events, today + Int(hour * 3600))
    if i < 0 then return "none"
    return events[i].title
end function

function dayNum(dateText as string) as integer
    parts = dateText.split("-")
    return DayNumber(parts[0].toInt(), parts[1].toInt(), parts[2].toInt())
end function

function clock24(sec as integer) as string
    minutes = FloorMod(sec, 86400) \ 60
    return Right("0" + (minutes \ 60).toStr(), 2) + ":" + Right("0" + (minutes mod 60).toStr(), 2)
end function

sub check(label as string, got as dynamic, want as dynamic)
    if got = want
        m.passed = m.passed + 1
        print "ok    " + m.group + ": " + label
    else
        m.failed = m.failed + 1
        print "FAIL  " + m.group + ": " + label
        print "        want: "; want
        print "        got:  "; got
    end if
end sub
