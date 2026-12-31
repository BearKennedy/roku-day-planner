' Turns an RRULE into the days it lands on. Works purely in day numbers; the
' caller adds the time of day and handles UNTIL, EXDATE and time zones.

' Returns invalid for rules we don't support (HOURLY, BYWEEKNO and so on).
function ParseRule(text as string) as object
    rule = { freq: "", interval: 1, limit: 0, untilText: "", byDay: [], byMonthDay: [], byMonth: [], bySetPos: [], weekStart: 1 }
    for each part in text.split(";")
        eq = Instr(1, part, "=")
        if eq > 0
            name = UCase(Left(part, eq - 1))
            value = UCase(Mid(part, eq + 1))
            if name = "FREQ"
                rule.freq = value
            else if name = "INTERVAL"
                rule.interval = value.toInt()
            else if name = "COUNT"
                rule.limit = value.toInt()
            else if name = "UNTIL"
                rule.untilText = value
            else if name = "WKST"
                rule.weekStart = WeekdayFromCode(value)
            else if name = "BYMONTH"
                rule.byMonth = ToIntegers(value)
            else if name = "BYMONTHDAY"
                rule.byMonthDay = ToIntegers(value)
            else if name = "BYSETPOS"
                rule.bySetPos = ToIntegers(value)
            else if name = "BYDAY"
                for each code in value.split(",")
                    ' "2TU" = second Tuesday, "-1FR" = last Friday, "MO" = every Monday.
                    nth = 0
                    if Len(code) > 2 then nth = Left(code, Len(code) - 2).toInt()
                    rule.byDay.push({ nth: nth, weekday: WeekdayFromCode(Right(code, 2)) })
                end for
            else if Left(name, 2) = "BY"
                return invalid
            end if
        end if
    end for
    if rule.interval < 1 then rule.interval = 1
    if rule.freq <> "DAILY" and rule.freq <> "WEEKLY" and rule.freq <> "MONTHLY" and rule.freq <> "YEARLY" then return invalid
    return rule
end function

function WeekdayFromCode(code as string) as integer
    codes = { su: 0, mo: 1, tu: 2, we: 3, th: 4, fr: 5, sa: 6 }
    weekday = codes[LCase(code)]
    if weekday = invalid then return 1
    return weekday
end function

function ToIntegers(text as string) as object
    result = []
    for each item in text.split(",")
        result.push(item.toInt())
    end for
    return result
end function

' Days the rule lands on between fromDay and toDay, in order.
function RecurrenceDays(rule as object, startDay as integer, fromDay as integer, toDay as integer) as object
    result = []
    found = 0

    ' The first occurrence always counts, even if the rule wouldn't pick it.
    if not Contains(PeriodDays(rule, startDay, 0), startDay)
        found = 1
        if startDay >= fromDay and startDay <= toDay then result.push(startDay)
    end if

    ' Old events: jump close to the range, unless COUNT needs us to count along.
    period = 0
    if rule.limit = 0 and fromDay > startDay
        longest = { daily: 1, weekly: 7, monthly: 31, yearly: 366 }[LCase(rule.freq)]
        period = (fromDay - startDay) \ (longest * rule.interval) - 1
        if period < 0 then period = 0
    end if

    while PeriodStart(rule, startDay, period) <= toDay
        for each d in PeriodDays(rule, startDay, period)
            if d >= startDay
                found = found + 1
                if rule.limit > 0 and found > rule.limit then return result
                if d > toDay then return result
                if d >= fromDay then result.push(d)
            end if
        end for
        period = period + 1
    end while
    return result
end function

' First day of the rule's Nth day, week, month or year.
function PeriodStart(rule as object, startDay as integer, period as integer) as integer
    ahead = period * rule.interval
    if rule.freq = "DAILY" then return startDay + ahead
    if rule.freq = "WEEKLY" then return startDay - FloorMod(WeekdayOf(startDay) - rule.weekStart, 7) + ahead * 7
    start = DateParts(startDay)
    if rule.freq = "YEARLY" then return DayNumber(start.year + ahead, 1, 1)
    months = start.year * 12 + start.month - 1 + ahead
    return DayNumber(months \ 12, months mod 12 + 1, 1)
end function

' Every matching day inside one period. Testing each day in turn keeps them
' sorted and free of duplicates.
function PeriodDays(rule as object, startDay as integer, period as integer) as object
    first = PeriodStart(rule, startDay, period)
    days = []

    if rule.freq = "DAILY"
        if MatchesMonth(rule, first) and MatchesMonthDay(rule, first) and MatchesWeekday(rule, first, first, 1, true) then days.push(first)

    else if rule.freq = "WEEKLY"
        for d = first to first + 6
            if rule.byDay.count() = 0
                matches = WeekdayOf(d) = WeekdayOf(startDay)
            else
                matches = MatchesWeekday(rule, d, first, 7, true)
            end if
            if matches and MatchesMonth(rule, d) then days.push(d)
        end for

    else if rule.freq = "MONTHLY"
        if MatchesMonth(rule, first) then AddMonthDays(days, rule, startDay, first)

    else
        year = DateParts(first).year
        if rule.byDay.count() > 0 and rule.byMonth.count() = 0 and rule.byMonthDay.count() = 0
            ' "20MO" here means the 20th Monday of the year.
            length = DayNumber(year + 1, 1, 1) - first
            for d = first to first + length - 1
                if MatchesWeekday(rule, d, first, length, false) then days.push(d)
            end for
        else
            for month = 1 to 12
                if rule.byMonth.count() > 0
                    wanted = Contains(rule.byMonth, month)
                else
                    wanted = rule.byMonthDay.count() > 0 or month = DateParts(startDay).month
                end if
                if wanted then AddMonthDays(days, rule, startDay, DayNumber(year, month, 1))
            end for
        end if
    end if

    if rule.bySetPos.count() = 0 then return days
    picked = []
    for i = 0 to days.count() - 1
        ' 1 = first match in the period, -1 = last.
        if Contains(rule.bySetPos, i + 1) or Contains(rule.bySetPos, i - days.count()) then picked.push(days[i])
    end for
    return picked
end function

sub AddMonthDays(days as object, rule as object, startDay as integer, first as integer)
    parts = DateParts(first)
    length = DaysInMonth(parts.year, parts.month)
    if rule.byDay.count() = 0 and rule.byMonthDay.count() = 0
        ' "Monthly on the 31st" skips months that have no 31st.
        dayOfMonth = DateParts(startDay).dayOfMonth
        if dayOfMonth <= length then days.push(first + dayOfMonth - 1)
        return
    end if
    for d = first to first + length - 1
        if MatchesMonthDay(rule, d) and MatchesWeekday(rule, d, first, length, false) then days.push(d)
    end for
end sub

function MatchesMonth(rule as object, d as integer) as boolean
    if rule.byMonth.count() = 0 then return true
    return Contains(rule.byMonth, DateParts(d).month)
end function

function MatchesMonthDay(rule as object, d as integer) as boolean
    if rule.byMonthDay.count() = 0 then return true
    parts = DateParts(d)
    fromEnd = parts.dayOfMonth - DaysInMonth(parts.year, parts.month) - 1
    return Contains(rule.byMonthDay, parts.dayOfMonth) or Contains(rule.byMonthDay, fromEnd)
end function

function MatchesWeekday(rule as object, d as integer, first as integer, length as integer, ignoreNth as boolean) as boolean
    if rule.byDay.count() = 0 then return true
    nth = (d - first) \ 7 + 1
    nthFromEnd = -((first + length - 1 - d) \ 7 + 1)
    for each item in rule.byDay
        if item.weekday = WeekdayOf(d)
            if ignoreNth or item.nth = 0 or item.nth = nth or item.nth = nthFromEnd then return true
        end if
    end for
    return false
end function

function Contains(list as object, value as integer) as boolean
    for each item in list
        if item = value then return true
    end for
    return false
end function
