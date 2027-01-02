' Pure functions with no UI code, so they can be tested off the TV.
' An event is { title, location, allDay, startSec, endSec }. endSec is exclusive.

' Events that touch the given day, all-day events first, then by start time.
function EventsForDay(events as object, dayStart as integer) as object
    dayEnd = dayStart + 86400
    result = []
    for each event in events
        overlaps = event.startSec < dayEnd and event.endSec > dayStart
        ' A zero-length event (a reminder) has no span to overlap with.
        isInstant = event.startSec = event.endSec and event.startSec >= dayStart and event.startSec < dayEnd
        if overlaps or isInstant then InsertSorted(result, event)
    end for
    return result
end function

sub InsertSorted(list as object, event as object)
    list.push(event)
    i = list.count() - 1
    while i > 0
        if not ComesBefore(event, list[i - 1]) then exit while
        list[i] = list[i - 1]
        i = i - 1
    end while
    list[i] = event
end sub

function ComesBefore(a as object, b as object) as boolean
    if a.allDay <> b.allDay then return a.allDay
    return a.startSec < b.startSec
end function

' Separates "todo: Buy milk" events from the schedule.
' Returns { events, todos }, where todos holds just the text after the prefix.
function SplitTodos(dayEvents as object) as object
    result = { events: [], todos: [] }
    for each event in dayEvents
        title = event.title.trim()
        if LCase(Left(title, 5)) = "todo:"
            text = Mid(title, 6).trim()
            if text <> "" then result.todos.push(text)
        else
            result.events.push(event)
        end if
    end for
    return result
end function

' Which event should stand out right now? Returns its index, or -1 for none.
' "events" is today's list from EventsForDay, already sorted.
function PickHighlightIndex(events as object, nowSec as integer) as integer
    current = -1
    for i = 0 to events.count() - 1
        event = events[i]
        if not event.allDay
            ' Sorted by start time, so the first future event is the next one.
            if event.startSec > nowSec
                if current = -1 then return i
                return current
            end if
            ' Later matches replace earlier ones: the newest event wins an overlap.
            if event.endSec > nowSec then current = i
        end if
    end for
    return current
end function

' "now", "next", "past" or "". More than one event can be on now.
function EventState(event as object, nowSec as integer, highlighted as boolean) as string
    if event.endSec <= nowSec and event.startSec < nowSec then return "past"
    if event.allDay then return ""
    if event.startSec <= nowSec then return "now"
    if highlighted then return "next"
    return ""
end function

' "1 earlier, 2 later" for the events that don't fit on screen.
function HiddenRowsText(earlier as integer, later as integer) as string
    parts = []
    if earlier > 0 then parts.push(earlier.toStr() + " earlier")
    if later > 0 then parts.push(later.toStr() + " later")
    return parts.join(", ")
end function

' First row to draw when a day has more events than fit on screen.
function FirstVisibleRow(total as integer, highlight as integer, maxRows as integer) as integer
    first = highlight - 1
    if first > total - maxRows then first = total - maxRows
    if first < 0 then first = 0
    return first
end function
