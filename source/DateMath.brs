' Calendar arithmetic on "day numbers": days since January 1, 1970.
' Whole numbers only, and it also works for dates before 1970.

function FloorDiv(a as integer, b as integer) as integer
    q = a \ b
    if a < 0 and q * b <> a then q = q - 1
    return q
end function

function FloorMod(a as integer, b as integer) as integer
    return a - FloorDiv(a, b) * b
end function

' Counting years from March puts leap day last, so no leap-year special case.
function DayNumber(year as integer, month as integer, dayOfMonth as integer) as integer
    y = year
    if month <= 2 then y = y - 1
    era = FloorDiv(y, 400)
    yearOfEra = y - era * 400
    dayOfYear = (153 * FloorMod(month + 9, 12) + 2) \ 5 + dayOfMonth - 1
    dayOfEra = yearOfEra * 365 + yearOfEra \ 4 - yearOfEra \ 100 + dayOfYear
    return era * 146097 + dayOfEra - 719468
end function

' The reverse of DayNumber.
function DateParts(dayNum as integer) as object
    z = dayNum + 719468
    era = FloorDiv(z, 146097)
    dayOfEra = z - era * 146097
    yearOfEra = (dayOfEra - dayOfEra \ 1460 + dayOfEra \ 36524 - dayOfEra \ 146096) \ 365
    dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra \ 4 - yearOfEra \ 100)
    mp = (5 * dayOfYear + 2) \ 153
    month = mp + 3
    if month > 12 then month = month - 12
    year = yearOfEra + era * 400
    if month <= 2 then year = year + 1
    return { year: year, month: month, dayOfMonth: dayOfYear - (153 * mp + 2) \ 5 + 1 }
end function

function DaysInMonth(year as integer, month as integer) as integer
    if month = 12 then return 31
    return DayNumber(year, month + 1, 1) - DayNumber(year, month, 1)
end function

' 0 = Sunday ... 6 = Saturday. January 1, 1970 was a Thursday.
function WeekdayOf(dayNum as integer) as integer
    return FloorMod(dayNum + 4, 7)
end function
