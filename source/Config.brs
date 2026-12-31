' Reads the private calendar link from config.json text. Returns "" if there is
' no usable link. Anyone with the link can read the calendar: never print it.
function CalendarLink(configText as string) as string
    config = ReadConfig(configText)
    if GetInterface(config.icalUrl, "ifString") = invalid then return ""
    return HttpsLink(config.icalUrl)
end function

' The news feed: "newsUrl" from config.json, or NPR if that line is missing.
' Setting it to "" turns news off.
function NewsLink(configText as string) as string
    config = ReadConfig(configText)
    if GetInterface(config.newsUrl, "ifString") = invalid then return "https://feeds.npr.org/1001/rss.xml"
    return HttpsLink(config.newsUrl)
end function

function ReadConfig(configText as string) as object
    ' Skip any invisible marker some editors add before the first brace.
    brace = Instr(1, configText, "{")
    if brace = 0 then return {}
    config = ParseJson(Mid(configText, brace))
    if GetInterface(config, "ifAssociativeArray") = invalid then return {}
    return config
end function

function HttpsLink(text as string) as string
    link = text.trim()
    if LCase(Left(link, 9)) = "webcal://" then link = "https://" + Mid(link, 10)
    if LCase(Left(link, 8)) <> "https://" then return ""
    return link
end function
