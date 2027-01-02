' The habit tracker. An event titled "habit: workout" lights up its day.
' Pure functions with no UI code, so they can be tested off the TV.

function IsHabit(title as string) as boolean
    return LCase(Left(title.trim(), 6)) = "habit:"
end function

' Takes habit events out of the schedule.
' Returns { events, habit: { name, days } }, where days is a set of day numbers.
' There is one habit, so every habit event lights the same grid, and the newest
' one up to today names it.
function SplitHabits(events as object, today as integer) as object
    result = { events: [], habit: { name: "", days: {} } }
    newest = -1
    for each event in events
        if IsHabit(event.title)
            firstDay = FloorDiv(event.startSec, 86400)
            lastDay = firstDay
            if event.allDay then lastDay = FloorDiv(event.endSec - 1, 86400)
            for d = firstDay to lastDay
                result.habit.days[d.toStr()] = true
            end for
            name = Mid(event.title.trim(), 7).trim()
            if name <> "" and firstDay <= today and firstDay > newest
                newest = firstDay
                result.habit.name = name
            end if
        else
            result.events.push(event)
        end if
    end for
    return result
end function

' Lit days from January 1 up to today. Later ones haven't been earned yet.
function LitDays(days as object, today as integer) as object
    lit = []
    for d = DayNumber(DateParts(today).year, 1, 1) to today
        if days[d.toStr()] <> invalid then lit.push(d)
    end for
    return lit
end function

' Days in a row, this year. Today doesn't break it until the day is over.
function HabitStreak(lit as object, today as integer) as integer
    streak = 0
    expected = today
    for i = lit.count() - 1 to 0 step -1
        if i = lit.count() - 1 and lit[i] = today - 1 then expected = today - 1
        if lit[i] <> expected then exit for
        streak = streak + 1
        expected = expected - 1
    end for
    return streak
end function

' "12 days this year  |  3 in a row"
function HabitSummary(lit as object, today as integer) as string
    if lit.count() = 0 then return "Add " + Chr(34) + "habit: workout" + Chr(34) + " to your calendar to light up a day"
    text = lit.count().toStr() + " days this year"
    if lit.count() = 1 then text = "1 day this year"
    streak = HabitStreak(lit, today)
    if streak > 1 then text = text + "  |  " + streak.toStr() + " in a row"
    return text
end function
