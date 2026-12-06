# Repeating Schedules

Core's `Recurrence` class is the one place that works out which days a repeating pattern falls on. Any module that creates records on a repeating pattern calls it rather than walking dates itself. Today Volunteers shift schedules (`ShiftScheduleService`) and Programs session schedules (`SessionScheduleService`) use it.

## What It Does

- Patterns: `Recurrence.daily`, `Recurrence.weekly` (chosen weekdays, every N weeks counted from the Monday of Start Date's week), `Recurrence.monthlyOnDay` (a day of the month; a shorter month uses its last day) and `Recurrence.monthlyOnWeekday` (the 1st to 5th, or `Recurrence.LAST`, weekday of the month). Each takes Start Date, an optional End Date and the interval.
- Ending: End Date, `endAfter(count)` (counted from Start Date), whichever comes first, or never.
- `rule.dates(fromDay, untilDay)` returns the days in a window, both ends included. `rule.datetimes(fromDay, untilDay, localTime, timeZoneId)` returns the same days as moments at a local time in the time zone you pass.
- `Recurrence.weekdays(names)` reads a weekday multi-select value (`Monday;Thursday`). Weekdays are numbered 0 for Monday to 6 for Sunday, whatever the user's locale calls the first day of the week.
- `Recurrence.firstDayToFill(today, startDate, createdThrough)` and `Recurrence.lastDayToFill(horizon, endDate)` give the window a horizon run fills: from today, Start Date or the day after Created Through, whichever is latest, to the horizon or End Date, whichever is sooner.
- `Recurrence.localDatetime(day, localTime, timeZoneId)` and `Recurrence.localDate(moment, timeZoneId)` convert between a local day and time and a moment. 9:00 stays 9:00 local on both sides of a daylight saving change.

## Rules For Callers

- The helper is pure date logic: no queries, no DML, no settings, no clock. The caller decides what "today" is, what each day becomes, which days are already taken, and how Created Through is saved.
- The caller chooses the time zone and passes it in. The helper never reads the org or user time zone.
  - Shift schedules: start and end times are read in the org's default time zone, and "today" is the org's date, so a shift starts at the same local time whoever runs the schedule.
  - Session schedules: a session is a date and a local time with no time zone, so only `dates` is used; "today" is the running user's date.
- Keep each feature's tests that pin a known schedule's output (`aKnownScheduleCreatesExactlyTheseShifts`, `aKnownScheduleCreatesExactlyTheseSessions`) passing when the helper changes. `RecurrenceTest` covers month ends, February 28 and 29, the year end and daylight saving changes.
