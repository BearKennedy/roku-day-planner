# Day Planner for Roku

A native Roku app that shows your Google Calendar on the TV, in text you can read from the couch. It's written in BrightScript and SceneGraph and downloads the calendar directly, so there's no server to run.

- Shows the day's events in time order, with the current or next one highlighted
- Shows events titled `todo: ...` in a separate to-do list
- Slides to a screen of news headlines, then a habit tracker with a light for every day of the year
- Lights up a day for each event titled `habit: ...`
- Gives each event its own color, the same one every time, and opens with a short animation
- Refreshes every 15 minutes, and keeps the last good data on screen if a download fails
- Handles repeating events, edited occurrences, all-day and multi-day events, time zones and daylight saving
- Builds as an app or as a screensaver that starts by itself

The TV app is read-only. Add and edit events in Google Calendar.

## Setup

You need a Roku and a Windows PC on the same network, plus [Node.js](https://nodejs.org) 22 or newer for the `npm` commands. The PC is only for building and installing; the app runs without it.

### 1. Turn on developer mode

1. On the Roku remote, press **Home** 3 times, **Up** 2 times, then **Right, Left, Right, Left, Right**.
2. Follow the prompts and set a password.
3. Write down the address it shows, such as `http://192.168.1.50`. The Roku then restarts.

### 2. Find your private calendar link

1. On a computer, open [Google Calendar](https://calendar.google.com) and go to **Settings** (the gear).
2. Under **Settings for my calendars**, choose your calendar, then **Integrate calendar**.
3. Copy the **Secret address in iCal format**.

> **Treat this link like a password.** Anyone who has it can read your calendar. If it gets out, reset it on the same page.

### 3. Add the link

From the project folder, copy the example file:

```powershell
Copy-Item config/config.example.json config/config.json
```

Open `config/config.json` and replace the placeholder with your link, keeping the quotes. Git ignores this file.

`newsUrl` is optional. It can be any `https://` RSS feed; leave the line out to use NPR, or set it to `""` to turn news off.

### 4. Build

```powershell
npm run build
```

This creates two zips and says whether they use your live calendar or sample data:

| File | Best for |
| --- | --- |
| `out/day-planner-screensaver.zip` | Leaving it on. Starts by itself when the remote is idle; any button closes it. |
| `out/day-planner.zip` | Browsing. Open it from the home screen and change days with the remote. |

They're separate because Roku doesn't allow one package to be both, and it keeps only one sideloaded package at a time. Installing one replaces the other.

**Don't share a live build.** Both zips contain your link. Git ignores them too.

### 5. Install on the Roku

1. In a browser on your PC, open the address from step 1.
2. Sign in as `rokudev` with the password you set.
3. Click **Upload**, choose one of the two zips, then click **Install**.

The app opens on the TV right away; the screensaver needs step 6 first. To update either one, build again and upload the new zip.

### 6. Turn on the screensaver

1. On the Roku, go to **Settings > Theme > Screensavers**. Older versions may have **Screensaver** directly under Settings.
2. Choose the entry named **dev**. Sideloaded screensavers don't show their real name.
3. Set the shortest **wait time**, go back to the home screen, and leave the remote alone.

## Using it

These buttons work in the app build:

| Button | What it does |
| --- | --- |
| Left / Right | Previous / next day (30 days back, 90 ahead) |
| OK | Back to today |

To add a to-do, create a calendar event named `todo: Buy milk`. It shows on its own date and doesn't carry over; delete the event when you're done.

To light up a day on the habit tracker, create an event named `habit: workout` on that day. It lights up at the next refresh. All `habit:` events share one grid, so keep to one habit, and don't make the event repeat, or days will light up without you.

## Problems

| What you see | What to try |
| --- | --- |
| "Sample data" | No usable link was in the build. Check `config/config.json`, then build and install again. |
| "Calendar error 404" | The link is wrong or was reset. Copy it again. |
| "Can't reach calendar" or "Calendar timed out" | Check the Roku's internet connection. The app retries every minute. |
| "Link didn't return a calendar" | Make sure you copied the iCal address, not the web page address. |

## Development

```powershell
npm install
npm test
npm run check
```

`npm test` runs the parser and day logic on the PC in a BrightScript interpreter, using the sample calendars in [`tests/fixtures`](tests/fixtures). `npm run check` looks for code errors.

### How it fits together

```
Google Calendar --HTTPS--> DataTask (background thread) --> PlannerScene (screen)
                              |
                              +-- IcsParser, Recurrence, TimeZones, DateMath
                              +-- saved copy, used at startup and when offline
```

| File | Job |
| --- | --- |
| [`components/DataTask.brs`](components/DataTask.brs) | Downloads, parses and saves the calendar |
| [`components/PlannerScene.brs`](components/PlannerScene.brs) | Draws the screen and handles the remote |
| [`components/BootScreen.brs`](components/BootScreen.brs) | Plays the opening animation |
| [`source/Theme.brs`](source/Theme.brs) | Holds every color, and picks each event's |
| [`source/IcsParser.brs`](source/IcsParser.brs) | Turns iCal text into a list of events |
| [`source/Recurrence.brs`](source/Recurrence.brs) | Works out which days a repeating event lands on |
| [`source/TimeZones.brs`](source/TimeZones.brs) | Converts times using the calendar's own daylight saving rules |
| [`source/NewsParser.brs`](source/NewsParser.brs) | Reads headlines from an RSS feed |
| [`components/HabitPage.brs`](components/HabitPage.brs) | Draws the year of lights |
| [`source/Habits.brs`](source/Habits.brs) | Finds habit days and counts streaks |
| [`source/EventLogic.brs`](source/EventLogic.brs) | Picks a day's events, to-dos and highlight |

### Known limits

- One calendar per build.
- Hourly repeats and week-number rules aren't supported; those events show only their first occurrence.
- A long repeating event that runs through a clock change can show an end time an hour off.
