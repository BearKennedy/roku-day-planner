' Turns .ics text into the simple event list the screen draws.
'   1. UnfoldLines    text    -> whole lines
'   2. ReadCalendar   lines   -> raw VEVENT and VTIMEZONE properties
'   3. BuildEvents    raw     -> events, with repeats expanded for a range of days
' No UI or network code here, so all of it can be tested off the TV.

' Events touching firstDay..lastDay (day numbers), with times in the calendar's
' own zone. Returns invalid if the text isn't a complete calendar, so a login
' page or a cut-off download can't replace good data.
' Habit events are read from habitsFrom, so they can go back further than the rest.
function ParseIcs(text as string, firstDay as integer, lastDay as integer, habitsFrom = firstDay as integer) as object
    if Instr(1, text, "BEGIN:VCALENDAR") = 0 or Instr(1, text, "END:VCALENDAR") = 0 then return invalid
    return BuildEvents(ReadCalendar(UnfoldLines(text)), firstDay, lastDay, habitsFrom)
end function

' ---------- 1. Lines ----------

' Long lines are split in the file; a continuation starts with a space or tab.
function UnfoldLines(text as string) as object
    lines = []
    for each raw in text.split(Chr(10))
        if Right(raw, 1) = Chr(13) then raw = Left(raw, Len(raw) - 1)
        first = Left(raw, 1)
        if (first = " " or first = Chr(9)) and lines.count() > 0
            lines[lines.count() - 1] = lines[lines.count() - 1] + Mid(raw, 2)
        else if raw <> ""
            lines.push(raw)
        end if
    end for
    return lines
end function

' "DTSTART;TZID=America/Chicago:20260105T090000"
'   -> { name: "DTSTART", params: { tzid: "America/Chicago" }, value: "2026..." }
function ParseProperty(text as string) as object
    colon = FindUnquoted(text, ":", 1)
    if colon = 0 then return invalid
    head = Left(text, colon - 1)
    prop = { name: "", params: {}, value: Mid(text, colon + 1) }

    semicolon = FindUnquoted(head, ";", 1)
    if semicolon = 0
        prop.name = UCase(head)
        return prop
    end if
    prop.name = UCase(Left(head, semicolon - 1))
    while semicolon > 0
        following = FindUnquoted(head, ";", semicolon + 1)
        if following = 0
            param = Mid(head, semicolon + 1)
        else
            param = Mid(head, semicolon + 1, following - semicolon - 1)
        end if
        eq = Instr(1, param, "=")
        if eq > 0 then prop.params[LCase(Left(param, eq - 1))] = Mid(param, eq + 1).replace(Chr(34), "")
        semicolon = following
    end while
    return prop
end function

' Position of a character, skipping any inside "quotes". 0 if not found.
function FindUnquoted(text as string, char as string, start as integer) as integer
    found = Instr(start, text, char)
    quote = Instr(start, text, Chr(34))
    if found = 0 or quote = 0 or quote > found then return found
    closing = Instr(quote + 1, text, Chr(34))
    if closing = 0 then return found
    return FindUnquoted(text, char, closing + 1)
end function

' \, \; \\ and \n. One pass, so an escaped backslash can't trigger another escape.
function UnescapeText(text as string) as string
    result = ""
    start = 1
    slash = Instr(1, text, "\")
    while slash > 0
        result = result + Mid(text, start, slash - start)
        char = Mid(text, slash + 1, 1)
        if LCase(char) = "n" then char = " " ' Titles are one line on screen.
        result = result + char
        start = slash + 2
        slash = Instr(start, text, "\")
    end while
    return (result + Mid(text, start)).trim()
end function

' ---------- 2. Components ----------

function ReadCalendar(lines as object) as object
    calendar = { zoneName: "", zones: {}, rawEvents: [] }
    single = { DTSTART: 1, DTEND: 1, DURATION: 1, RRULE: 1, "RECURRENCE-ID": 1, UID: 1, SUMMARY: 1, LOCATION: 1, STATUS: 1, SEQUENCE: 1 }
    event = invalid
    zone = invalid
    zoneId = ""
    observance = invalid
    nested = 0 ' Depth inside parts of an event we ignore, such as VALARM.

    wanted = { BEGIN: 1, END: 1, EXDATE: 1, RDATE: 1, TZID: 1, TZOFFSETFROM: 1, TZOFFSETTO: 1, "X-WR-TIMEZONE": 1 }
    wanted.append(single)
    nameEnd = CreateObject("roRegex", "[;:]", "")

    for each text in lines
        ' Skip descriptions, guests and so on without parsing them.
        prop = invalid
        if wanted[nameEnd.split(Left(text, 20))[0]] <> invalid then prop = ParseProperty(text)
        if prop <> invalid
            name = prop.name
            if name = "BEGIN"
                part = UCase(prop.value)
                if event <> invalid
                    nested = nested + 1
                else if part = "VEVENT"
                    event = { exdates: [], rdates: [] }
                else if part = "VTIMEZONE"
                    zone = { observances: [] }
                    zoneId = ""
                else if zone <> invalid and (part = "STANDARD" or part = "DAYLIGHT")
                    observance = { startWall: 0, offsetFrom: 0, offsetTo: 0, rule: invalid, untilUtc: invalid, extraWalls: [] }
                end if
            else if name = "END"
                part = UCase(prop.value)
                if nested > 0
                    nested = nested - 1
                else if part = "VEVENT" and event <> invalid
                    calendar.rawEvents.push(event)
                    event = invalid
                else if part = "VTIMEZONE" and zone <> invalid
                    calendar.zones[zoneId] = zone
                    zone = invalid
                else if observance <> invalid and (part = "STANDARD" or part = "DAYLIGHT")
                    zone.observances.push(observance)
                    observance = invalid
                end if
            else if nested > 0
                ' Skip it.
            else if event <> invalid
                if name = "EXDATE"
                    event.exdates.push(prop)
                else if name = "RDATE"
                    event.rdates.push(prop)
                else if single[name] <> invalid
                    event[name] = prop
                end if
            else if observance <> invalid
                ReadObservance(observance, prop)
            else if zone <> invalid
                if name = "TZID" then zoneId = prop.value
            else if name = "X-WR-TIMEZONE"
                calendar.zoneName = prop.value
            end if
        end if
    end for
    return calendar
end function

sub ReadObservance(observance as object, prop as object)
    if prop.name = "TZOFFSETFROM"
        observance.offsetFrom = ParseOffset(prop.value)
    else if prop.name = "TZOFFSETTO"
        observance.offsetTo = ParseOffset(prop.value)
    else if prop.name = "DTSTART"
        stamp = ParseStamp(prop.value)
        if stamp <> invalid then observance.startWall = stamp.wall
    else if prop.name = "RDATE"
        for each text in prop.value.split(",")
            stamp = ParseStamp(text)
            if stamp <> invalid then observance.extraWalls.push(stamp.wall)
        end for
    else if prop.name = "RRULE"
        observance.rule = ParseRule(prop.value)
        if observance.rule <> invalid and observance.rule.untilText <> ""
            stamp = ParseStamp(observance.rule.untilText)
            if stamp <> invalid then observance.untilUtc = stamp.wall
        end if
    end if
end sub

' "20260105T090000Z" or "20260105". The zone is not applied yet.
function ParseStamp(text as string) as object
    if Len(text) < 8 then return invalid
    month = Mid(text, 5, 2).toInt()
    dayOfMonth = Mid(text, 7, 2).toInt()
    if month < 1 or month > 12 or dayOfMonth < 1 or dayOfMonth > 31 then return invalid
    stamp = { dateOnly: Len(text) < 15, isUtc: UCase(Right(text, 1)) = "Z", wall: 0 }
    stamp.wall = DayNumber(Left(text, 4).toInt(), month, dayOfMonth) * 86400
    if not stamp.dateOnly then stamp.wall = stamp.wall + Mid(text, 10, 2).toInt() * 3600 + Mid(text, 12, 2).toInt() * 60 + Mid(text, 14, 2).toInt()
    return stamp
end function

' ---------- 3. Events ----------

function BuildEvents(calendar as object, firstDay as integer, lastDay as integer, habitsFrom as integer) as object
    calendar.displayZone = calendar.zones[calendar.zoneName]
    context = { calendar: calendar, firstDay: firstDay, lastDay: lastDay, output: [] }

    ' An edited occurrence is its own VEVENT with the same UID as the series and
    ' a RECURRENCE-ID naming the slot it replaces. Note those slots first.
    replaced = {}
    replaced.setModeCaseSensitive()
    for each raw in calendar.rawEvents
        slot = ReadWhen(calendar, raw["RECURRENCE-ID"])
        if slot <> invalid then replaced[TextOf(raw.uid) + "|" + SlotKey(slot)] = true
    end for

    for each raw in calendar.rawEvents
        context.firstDay = firstDay
        if IsHabit(TextOf(raw.summary)) then context.firstDay = habitsFrom
        AddRawEvent(context, raw, replaced)
    end for
    return context.output
end function

sub AddRawEvent(context as object, raw as object, replaced as object)
    calendar = context.calendar
    if ClearlyOutside(context, raw) then return
    start = ReadWhen(calendar, raw.dtstart)
    if start = invalid or UCase(TextOf(raw.status)) = "CANCELLED" then return

    title = UnescapeText(TextOf(raw.summary))
    if title = "" then title = "(No title)"
    details = { title: title, location: UnescapeText(TextOf(raw.location)), allDay: start.dateOnly, length: EventLength(calendar, raw, start) }

    if raw["RECURRENCE-ID"] <> invalid or (raw.rrule = invalid and raw.rdates.count() = 0)
        AddOccurrence(context, details, start)
        return
    end if

    skip = {}
    for each prop in raw.exdates
        for each slot in ReadWhenList(calendar, prop)
            skip[SlotKey(slot)] = true
        end for
    end for

    for each slot in SeriesSlots(context, raw, start, details.length)
        key = SlotKey(slot)
        dayKey = "d" + FloorDiv(slot.wall, 86400).toStr()
        if skip[key] = invalid and skip[dayKey] = invalid and replaced[TextOf(raw.uid) + "|" + key] = invalid
            skip[key] = true ' An RDATE can repeat a slot the rule already made.
            AddOccurrence(context, details, slot)
        end if
    end for
end sub

' A quick check that skips years of old one-off events before the slower work.
' Leaves two spare days for zones, and never skips when unsure.
function ClearlyOutside(context as object, raw as object) as boolean
    if raw.dtstart = invalid then return true
    if raw["RECURRENCE-ID"] = invalid and (raw.rrule <> invalid or raw.rdates.count() > 0) then return false
    start = ParseStamp(raw.dtstart.value)
    if start = invalid then return true
    if start.wall > (context.lastDay + 2) * 86400 then return true
    if raw.duration <> invalid then return false
    finish = start
    if raw.dtend <> invalid then finish = ParseStamp(raw.dtend.value)
    if finish = invalid then return false
    return finish.wall < (context.firstDay - 2) * 86400
end function

' Every slot of a repeating event that could show in the range, before EXDATEs.
function SeriesSlots(context as object, raw as object, start as object, length as integer) as object
    slots = []
    startDay = FloorDiv(start.wall, 86400)
    timeOfDay = start.wall - startDay * 86400

    rule = invalid
    if raw.rrule <> invalid then rule = ParseRule(raw.rrule.value)
    if rule = invalid
        slots.push(start) ' No rule, or one we can't read: at least show the first.
    else
        ' Start early enough to catch long events, with a day spare for zones.
        fromDay = context.firstDay - length \ 86400 - 2
        for each d in RecurrenceDays(rule, startDay, fromDay, context.lastDay + 2)
            slot = MakeWhen(d * 86400 + timeOfDay, start.dateOnly, start.zone)
            if BeforeUntil(rule, slot) then slots.push(slot)
        end for
    end if
    for each prop in raw.rdates
        slots.append(ReadWhenList(context.calendar, prop))
    end for
    return slots
end function

function BeforeUntil(rule as object, slot as object) as boolean
    if rule.untilText = "" then return true
    stamp = ParseStamp(rule.untilText)
    if stamp = invalid then return true
    if stamp.dateOnly or slot.dateOnly then return FloorDiv(slot.wall, 86400) <= FloorDiv(stamp.wall, 86400)
    if stamp.isUtc then return slot.utc <= stamp.wall
    return slot.wall <= stamp.wall
end function

sub AddOccurrence(context as object, details as object, slot as object)
    if details.allDay
        startSec = slot.wall
        endSec = slot.wall + details.length
    else
        zone = context.calendar.displayZone
        startSec = UtcToWall(zone, slot.utc)
        endSec = UtcToWall(zone, slot.utc + details.length)
        if endSec < startSec then endSec = startSec ' Clocks went back during it.
    end if
    if startSec >= (context.lastDay + 1) * 86400 then return
    if endSec < context.firstDay * 86400 then return
    context.output.push({ title: details.title, location: details.location, allDay: details.allDay, startSec: startSec, endSec: endSec })
end sub

' Seconds. For all-day events DTEND is the day after the last day.
function EventLength(calendar as object, raw as object, start as object) as integer
    length = 0
    finish = ReadWhen(calendar, raw.dtend)
    if finish <> invalid
        length = finish.utc - start.utc
        if start.dateOnly then length = finish.wall - start.wall
    else if raw.duration <> invalid
        length = ParseDuration(raw.duration.value)
    end if
    if start.dateOnly and length < 86400 then length = 86400
    if length < 0 then length = 0
    return length
end function

' "P1DT2H30M" -> seconds
function ParseDuration(text as string) as integer
    units = { w: 604800, d: 86400, h: 3600, m: 60, s: 1 }
    total = 0
    digits = ""
    for i = 1 to Len(text)
        char = LCase(Mid(text, i, 1))
        if char >= "0" and char <= "9"
            digits = digits + char
        else if units[char] <> invalid
            total = total + digits.toInt() * units[char]
            digits = ""
        end if
    end for
    if Left(text, 1) = "-" then return -total
    return total
end function

' ---------- Dates with zones ----------

' A "when" is { dateOnly, wall, utc, zone }, with wall as a clock in that zone.
function MakeWhen(wall as integer, dateOnly as boolean, zone as object) as object
    utc = wall
    if not dateOnly then utc = WallToUtc(zone, wall)
    return { dateOnly: dateOnly, wall: wall, utc: utc, zone: zone }
end function

function ReadWhen(calendar as object, prop as object) as object
    if prop = invalid then return invalid
    list = ReadWhenList(calendar, prop)
    if list.count() = 0 then return invalid
    return list[0]
end function

' EXDATE and RDATE can hold several dates separated by commas.
function ReadWhenList(calendar as object, prop as object) as object
    result = []
    for each text in prop.value.split(",")
        stamp = ParseStamp(text.split("/")[0])
        if stamp <> invalid
            zone = calendar.displayZone ' For times with no zone, or an unknown one.
            tzid = prop.params.tzid
            if stamp.isUtc
                zone = { observances: [] }
            else if tzid <> invalid
                if calendar.zones[tzid] <> invalid
                    zone = calendar.zones[tzid]
                else if tzid = "UTC" or tzid = "Etc/UTC" or tzid = "GMT"
                    zone = { observances: [] }
                end if
            end if
            result.push(MakeWhen(stamp.wall, stamp.dateOnly, zone))
        end if
    end for
    return result
end function

' Same moment, same key, whichever zone it was written in.
function SlotKey(slot as object) as string
    if slot.dateOnly then return "d" + FloorDiv(slot.wall, 86400).toStr()
    return "t" + slot.utc.toStr()
end function

function TextOf(prop as object) as string
    if prop = invalid then return ""
    return prop.value
end function
