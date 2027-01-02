sub init()
    for each id in ["title", "summary", "months", "lights", "glow"]
        m[id] = m.top.findNode(id)
    end for
    m.columnWidth = 52
    m.rowHeight = 57
    m.colors = Theme()
    m.title.font.size = 48
    m.title.color = m.colors.events[4]
    m.summary.font.size = 33
    m.summary.color = m.colors.muted
    m.drawn = ""
end sub

sub onContentChanged()
    today = m.top.content.today
    habit = m.top.content.habit
    lit = LitDays(habit.days, today)

    ' Hundreds of lights are slow to draw, so skip it when nothing has changed.
    version = today.toStr() + habit.name + FormatJson(lit)
    if version = m.drawn then return
    m.drawn = version

    m.title.text = "Habit"
    if habit.name <> "" then m.title.text = "Habit  |  " + habit.name
    m.summary.text = HabitSummary(lit, today)
    drawMonths(DateParts(today).year)
    drawLights(lit, today)
end sub

' The unlit days. Each month is a single picture, which is far quicker than 365.
sub drawMonths(year as integer)
    m.months.removeChildrenIndex(m.months.getChildCount(), 0)
    names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    for i = 0 to 11
        label = m.months.createChild("Label")
        label.font = "font:SmallBoldSystemFont"
        label.font.size = 33
        label.color = m.colors.muted
        label.height = 42
        label.vertAlign = "center"
        label.translation = [0, i * m.rowHeight]
        label.text = names[i]
        days = DaysInMonth(year, i + 1)
        addPicture(m.months, "days" + days.toStr() + ".png", [110, i * m.rowHeight], [days * m.columnWidth - 10, 42], m.colors.tile)
    end for
end sub

sub drawLights(lit as object, today as integer)
    m.lights.removeChildrenIndex(m.lights.getChildCount(), 0)
    for each d in lit
        parts = DateParts(d)
        color = m.colors.events[(parts.month - 1) mod m.colors.events.count()]
        ' The picture has 20 pixels of glow around the light itself.
        light = addPicture(m.lights, "light.png", dayPosition(parts, 20), [82, 82], color)
        if d = today then light.id = "todayLight"
    end for
    addPicture(m.lights, "today.png", dayPosition(DateParts(today), 6), [54, 54], m.colors.text)
end sub

function dayPosition(parts as object, margin as integer) as object
    return [(parts.dayOfMonth - 1) * m.columnWidth - margin, (parts.month - 1) * m.rowHeight - margin]
end function

function addPicture(parent as object, file as string, position as object, size as object, color as string) as object
    picture = parent.createChild("Poster")
    picture.uri = "pkg:/images/" + file
    picture.width = size[0]
    picture.height = size[1]
    picture.blendColor = color
    picture.translation = position
    return picture
end function

sub onArriving()
    light = m.lights.findNode("todayLight")
    if light = invalid then return
    light.opacity = 0
    m.glow.control = "start"
end sub
