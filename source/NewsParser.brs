' Reads headlines from an RSS feed, the format most news sites publish.
' Returns { source, headlines }, or invalid if there is nothing to show.
function ParseNews(text as string) as object
    xml = CreateObject("roXMLElement")
    if text = "" or not xml.parse(text) then return invalid
    channels = xml.getNamedElements("channel")
    if channels.count() = 0 then return invalid
    channel = channels[0]

    news = { source: FirstText(channel, "title"), headlines: [] }
    for each item in channel.getNamedElements("item")
        headline = FirstText(item, "title")
        if headline <> "" and news.headlines.count() < 12 then news.headlines.push(headline)
    end for
    if news.headlines.count() = 0 then return invalid
    return news
end function

function FirstText(parent as object, name as string) as string
    found = parent.getNamedElements(name)
    if found.count() = 0 then return ""
    return found[0].getText().trim()
end function
