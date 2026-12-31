' Times here are "wall seconds": seconds since 1970 as read off a local clock.
' That makes midnight a multiple of 86400 and keeps formatting simple.

function LocalNow() as integer
    dt = CreateObject("roDateTime")
    dt.toLocalTime()
    return dt.asSeconds()
end function

function StartOfDay(sec as integer) as integer
    return sec - (sec mod 86400)
end function

' 48600 -> "1:30 PM"
function FormatTime(sec as integer) as string
    secOfDay = sec mod 86400
    hour = secOfDay \ 3600
    minute = (secOfDay mod 3600) \ 60

    suffix = "AM"
    if hour >= 12 then suffix = "PM"
    hour = hour mod 12
    if hour = 0 then hour = 12

    minuteText = minute.toStr()
    if minute < 10 then minuteText = "0" + minuteText
    return hour.toStr() + ":" + minuteText + " " + suffix
end function

' -> "Thursday, December 31"
function FormatDate(sec as integer) as string
    dt = CreateObject("roDateTime")
    dt.fromSeconds(sec)
    months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    return dt.getWeekday() + ", " + months[dt.getMonth() - 1] + " " + dt.getDayOfMonth().toStr()
end function

function DayTitle(dayOffset as integer, daySec as integer) as string
    if dayOffset = 0 then return "Today"
    if dayOffset = 1 then return "Tomorrow"
    if dayOffset = -1 then return "Yesterday"
    return FormatDate(daySec)
end function
