sub init()
    for each id in ["tile", "bar", "tag", "time", "title", "detail"]
        m[id] = m.top.findNode(id)
    end for
    m.tag.font.size = 30
    m.time.font.size = 42
    m.title.font.size = 45
    m.detail.font.size = 33
end sub

sub onRowChanged()
    row = m.top.row
    m.time.text = row.time
    m.title.text = row.title
    m.detail.text = row.detail
    m.tag.text = ""
    if row.state = "now" or row.state = "next" then m.tag.text = UCase(row.state)

    if row.highlighted
        drawHighlighted(row)
    else
        drawNormal(row)
    end if
end sub

' The one filled row: taller, in the event's own color, with black text.
sub drawHighlighted(row as object)
    colors = Theme()
    m.bar.visible = false
    m.tile.height = 132
    m.tile.blendColor = row.color
    place(m.tag, 16, 36)
    place(m.time, 58, 54)
    place(m.title, 12, 62)
    place(m.detail, 78, 42)
    if row.detail = "" then place(m.title, 0, 132)
    m.title.font.size = 48
    setColors(colors.onColor, colors.onColor, colors.onColor)
end sub

sub drawNormal(row as object)
    colors = Theme()
    m.bar.blendColor = row.color
    m.tile.blendColor = colors.tile
    setColors(colors.text, colors.muted, row.color)
    if row.state = "past"
        m.bar.blendColor = colors.pastText
        m.tile.blendColor = colors.pastTile
        setColors(colors.pastText, colors.pastText, colors.pastText)
    end if
    if row.state = "now" then place(m.time, 10, 50)
    if row.detail = "" then place(m.title, 0, 102)
end sub

sub place(label as object, y as integer, height as integer)
    label.translation = [label.translation[0], y]
    label.height = height
end sub

sub setColors(main as string, detail as string, tag as string)
    m.time.color = main
    m.title.color = main
    m.detail.color = detail
    m.tag.color = tag
end sub
