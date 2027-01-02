' Every color on screen. Neutrals have equal red, green and blue so cheap TVs
' don't tint them. Each event color is readable with black text on top of it.
function Theme() as object
    return {
        background: "0x000000FF",
        tile: "0x282828FF",
        pastTile: "0x1C1C1CFF",
        text: "0xFFFFFFFF",
        muted: "0xD0D0D0FF",
        pastText: "0xA6A6A6FF",
        onColor: "0x000000FF",
        problem: "0xFFB0B0FF",
        events: ["0x86CCFFFF", "0x3FE0E0FF", "0x5FE3A1FF", "0xCFBCFFFF", "0xFFACDCFF"] ' sky, aqua, mint, violet, pink
    }
end function

' The same title always gets the same color, so regular events become familiar.
function EventColor(event as object) as string
    colors = Theme()
    if event.allDay then return colors.muted
    title = LCase(event.title.trim())
    hash = 0
    for i = 1 to Len(title)
        hash = (hash * 37 + Abs(Asc(Mid(title, i, 1)))) mod 9973
    end for
    return colors.events[hash mod colors.events.count()]
end function
