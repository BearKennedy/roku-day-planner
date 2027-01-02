' Stand-in data when there is no calendar link in the build.
function GetSampleData(today as integer) as object
    sample = {
        events: [
            SampleAllDay("Mom's birthday", today, 1),
            SampleAllDay("Cousins in town", today + 86400, 3),
            SampleEvent("Morning workout", "Garage", today, 7.0, 7.75),
            SampleEvent("Team standup", "Google Meet", today, 9.0, 9.5),
            SampleEvent("Project block", "", today, 10.0, 12.0),
            SampleEvent("Dentist", "Main Street Dental", today, 11.0, 12.0),
            SampleEvent("Lunch with Sam", "Corner Cafe", today, 12.5, 13.5),
            SampleEvent("Grocery run", "", today, 17.5, 18.25),
            SampleEvent("Movie night", "Living room", today, 20.0, 22.5),
            SampleEvent("Oil change", "Quick Lube", today + 86400, 8.5, 9.5),
            SampleEvent("Dinner with family", "Home", today + 86400, 18.0, 20.0),
            SampleEvent("Band practice", "Alex's place", today - 86400, 19.0, 21.0),
            SampleAllDay("todo: Take out the trash", today, 1),
            SampleAllDay("todo: Pay the electric bill", today, 1),
            SampleAllDay("Todo: Update resume", today, 2),
            SampleEvent("TODO:Call the vet", "", today, 15.0, 15.5),
            SampleAllDay("todo: Water the plants", today + 86400, 1)
        ],
        news: { source: "Sample feed", headlines: [
            "Sample headline: city opens new downtown park this weekend",
            "Sample headline: local team wins in overtime after a late comeback",
            "Sample headline: scientists share new images from a distant galaxy",
            "Sample headline: cooler weather expected through the end of the week"
        ] },
        status: "Sample data",
        firstDay: today \ 86400 - 30,
        lastDay: today \ 86400 + 90
    }
    ' A believable year: most days done, a few missed.
    todayNumber = today \ 86400
    for d = DayNumber(DateParts(todayNumber).year, 1, 1) to todayNumber
        if d mod 7 <> 3 and d mod 11 <> 5 then sample.events.push(SampleAllDay("habit: Workout", d * 86400, 1))
    end for
    return sample
end function

function SampleEvent(title as string, location as string, day as integer, startHour as float, endHour as float) as object
    return { title: title, location: location, allDay: false, startSec: day + Int(startHour * 3600), endSec: day + Int(endHour * 3600) }
end function

function SampleAllDay(title as string, day as integer, days as integer) as object
    return { title: title, location: "", allDay: true, startSec: day, endSec: day + days * 86400 }
end function
