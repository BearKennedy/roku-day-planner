sub init()
    m.background = m.top.findNode("background")
    m.time = m.top.findNode("time")
    m.title = m.top.findNode("title")
    m.detail = m.top.findNode("detail")
    m.time.font.size = 42
    m.title.font.size = 45
    m.detail.font.size = 33
end sub

sub onRowChanged()
    row = m.top.row
    m.time.text = row.time
    m.title.text = row.title
    m.detail.text = row.detail

    ' Center the title when there is no second line.
    m.title.vertAlign = "center"
    m.title.height = 102
    if row.detail <> "" then m.title.height = 63

    if row.highlighted
        m.background.color = "0xFFC247FF"
        setTextColor("0x0B0F14FF", "0x0B0F14FF")
    else if row.past
        m.background.color = "0x11171EFF"
        setTextColor("0x8793A0FF", "0x8793A0FF")
    else
        m.background.color = "0x1B242EFF"
        setTextColor("0xF5F7F9FF", "0xBAC5D0FF")
    end if
end sub

sub setTextColor(main as string, detail as string)
    m.time.color = main
    m.title.color = main
    m.detail.color = detail
end sub
