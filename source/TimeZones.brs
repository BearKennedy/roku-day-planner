' Time zones, using the VTIMEZONE rules inside the calendar file itself.
' "utc" is real seconds since 1970. "wall" is what a clock in the zone shows.
'
' A zone is { observances: [{ startWall, offsetFrom, offsetTo, rule, untilUtc, extraWalls }] }.
' No observances means UTC. An invalid zone means "use the TV's own zone".

function ZoneOffset(zone as object, utc as integer) as integer
    if zone = invalid
        dt = CreateObject("roDateTime")
        dt.fromSeconds(utc)
        dt.toLocalTime()
        return dt.asSeconds() - utc
    end if

    if zone.observances.count() = 0 then return 0

    ' Most lookups in a row are for the same year, so keep that year's changes.
    span = zone.span
    if span = invalid
        span = YearSpan(zone, utc)
    else if utc < span.fromUtc or utc >= span.toUtc
        span = YearSpan(zone, utc)
    end if
    offset = span.startOffset
    for each change in span.changes
        if utc >= change.at then offset = change.offset
    end for
    return offset
end function

' The offset a year starts with, and the clock changes during it, in order.
function YearSpan(zone as object, utc as integer) as object
    year = DateParts(FloorDiv(utc, 86400)).year
    key = year.toStr()
    if zone.spans = invalid then zone.spans = {}
    if zone.spans[key] = invalid
        span = { fromUtc: DayNumber(year, 1, 1) * 86400, toUtc: DayNumber(year + 1, 1, 1) * 86400, changes: [] }
        span.startOffset = OffsetFromRules(zone, span.fromUtc)
        for each observance in zone.observances
            for each at in ChangeTimes(observance, year)
                if at > span.fromUtc and at < span.toUtc then span.changes.push({ at: at, offset: observance.offsetTo })
            end for
        end for
        span.changes.sortBy("at")
        zone.spans[key] = span
    end if
    zone.span = zone.spans[key]
    return zone.span
end function

function OffsetFromRules(zone as object, utc as integer) as integer
    ' The most recent clock change before this moment decides the offset.
    found = false
    latest = 0
    offset = 0
    for each observance in zone.observances
        change = LastChange(observance, utc)
        if change <> invalid
            if not found or change > latest
                found = true
                latest = change
                offset = observance.offsetTo
            end if
        end if
    end for
    if found then return offset

    ' Earlier than every rule: use the offset from before the first change.
    earliest = invalid
    for each observance in zone.observances
        if earliest = invalid or observance.startWall < earliest.startWall then earliest = observance
    end for
    if earliest = invalid then return 0
    return earliest.offsetFrom
end function

' When this observance (say, "daylight time") last began, at or before utc.
function LastChange(observance as object, utc as integer) as dynamic
    year = DateParts(FloorDiv(utc, 86400)).year
    if observance.untilUtc <> invalid
        untilYear = DateParts(FloorDiv(observance.untilUtc, 86400)).year
        if year > untilYear then year = untilYear
    end if
    latest = invalid
    for y = year - 1 to year
        for each change in ChangeTimes(observance, y)
            if change <= utc
                if latest = invalid
                    latest = change
                else if change > latest
                    latest = change
                end if
            end if
        end for
    end for
    return latest
end function

' Times this observance begins: its fixed dates, plus its rule's dates that year.
function ChangeTimes(observance as object, year as integer) as object
    walls = [observance.startWall]
    walls.append(observance.extraWalls)
    if observance.rule <> invalid
        startDay = FloorDiv(observance.startWall, 86400)
        startYear = DateParts(startDay).year
        if year >= startYear
            for each d in PeriodDays(observance.rule, startDay, year - startYear)
                walls.push(d * 86400 + FloorMod(observance.startWall, 86400))
            end for
        end if
    end if
    result = []
    for each wall in walls
        change = wall - observance.offsetFrom
        allowed = wall >= observance.startWall
        if allowed and observance.untilUtc <> invalid then allowed = change <= observance.untilUtc
        if allowed then result.push(change)
    end for
    return result
end function

function UtcToWall(zone as object, utc as integer) as integer
    return utc + ZoneOffset(zone, utc)
end function

' Two odd cases, both following the iCal spec by trying the earlier offset first:
' 1:30 AM happens twice in the fall (use the first), and 2:30 AM never happens
' in the spring (it becomes 3:30 AM).
function WallToUtc(zone as object, wall as integer) as integer
    before = ZoneOffset(zone, wall - 86400)
    if ZoneOffset(zone, wall - before) = before then return wall - before
    after = ZoneOffset(zone, wall + 86400)
    if ZoneOffset(zone, wall - after) = after then return wall - after
    return wall - before
end function

' "-0600" -> -21600
function ParseOffset(text as string) as integer
    sign = 1
    digits = text
    if Left(text, 1) = "-" then sign = -1
    if Left(text, 1) = "-" or Left(text, 1) = "+" then digits = Mid(text, 2)
    seconds = Left(digits, 2).toInt() * 3600 + Mid(digits, 3, 2).toInt() * 60
    if Len(digits) >= 6 then seconds = seconds + Mid(digits, 5, 2).toInt()
    return sign * seconds
end function
