# Nightly Jobs

## What It Does

BarnCRM does its regular overnight work in one nightly run. The run is one scheduled job,
**BarnCRM Nightly Jobs**, that starts at midnight in the time zone of the person who scheduled it (the panel's times are in
that zone, written the way your Salesforce locale writes them) and takes
each job in turn, one at a time, at its usual time or as soon as the job before it has
finished, whichever is later. A job never starts while the one before it is still working, so
the jobs never compete with each other for the platform's limits.

There is one schedule for every job.

The jobs in the run, by time of night:

| Time | Job | Package | Switched on and off |
|---|---|---|---|
| 0:15 | Role Access Check: gives the account tab permission set and each module's matching sets to people given a BarnCRM role in Setup | Core | Always on |
| 0:30 | Seasonal Address Swap | Core | **Turn on seasonal addresses**, Addresses section |
| 1:20 | Record Cleanup | Core | Always on; how long each kind of history is kept is set as below (the staged rows of finished imports follow **When to delete an import's rows**, General, Limits and Retention) |
| 1:45 | Empty Household Tidy-Up | Core | **Delete households left empty by a move**, People and Households section |
| 6:45 | Governance Hub reminders | Core | **Nightly Jobs** panel (on unless switched off) |
| 7:00 | Error Log digest | Core | **Schedule Daily Run** and **Stop Daily Run**, Error Log section |

With modules installed, these join the run (a job with a switch is turned on and off on the
**Nightly Jobs** panel, or with Schedule and Stop on its own page where it has one; a job
without a switch runs whenever its module is on):

| Time | Job | Module | Switched on and off |
|---|---|---|---|
| 1:15, 1:45, 3:00, 3:30 | Installment top up, installments overdue, donor levels, ask reminders | Fundraising | **Nightly Jobs** panel, each on its own (on unless switched off) |
| 1:30 | Opportunity Sync | Fundraising | Opportunity Sync page, while a direction is chosen |
| 1:35 | Gift Transaction Sync | Fundraising | Gift Transaction Sync page, while the sync is on |
| 2:00 (the **Time of the nightly run** setting) | Rollup recalculation | Rollup Builder | Rollups page |
| 2:00 | Scheduled backup sets | Admin and Data Management | **Nightly Jobs** panel (on unless switched off) |
| 2:40 | Integration Builder cleanup: deletes finished recipe runs older than each recipe's Keep Runs Days and restarts a recipe clock that stopped (see [BarnCRM Integration Builder](connector.md#the-recipe-clock)) | Integration Builder | **Nightly Jobs** panel (on unless switched off) |
| 2:45 | Thank-You emails | Fundraising | Thank-Yous and Reminders page (off until switched on) |
| 3:00 | Volunteer schedules | Volunteers | No switch |
| 3:00 | Scheduled archive rules | Admin and Data Management | **Nightly Jobs** panel (on unless switched off) |
| 3:10 | Program session schedules | Programs | No switch |
| 3:15 | Pledge reminders | Fundraising | Pledge Reminders section of the Thank-Yous and Reminders page (off until switched on) |
| 3:40 | Indicator results | Logic Model Builder | No switch |
| 3:50 | Address verification | Address Verification | **Nightly Jobs** panel (on unless switched off; runs only while a provider is connected and the Nightly Limit is above 0) |
| 6:00 | Grant reminders | Grants | No switch |
| 6:40 | Project health | Projects | **Nightly Jobs** panel (on unless switched off) |
| 6:42 | Project revenue | Projects | **Nightly Jobs** panel (on unless switched off; runs only while **Show financials and recognize revenue** is on) |
| 6:50 | Grantmaking reminders | Grantmaking | **Nightly Jobs** panel (on unless switched off) |
| 6:55 | Membership renewals | Memberships | No switch |
| 7:00 | Volunteer shift reminders | Volunteers | No switch |
| 7:15 | Volunteer unfilled shift nudges | Volunteers | No switch (the **Email past volunteers about open shifts** setting decides) |
| 7:15 | Summit Events import | Events | No switch (runs only while the Summit Events connection is set up) |
| 7:30 | Event emails | Events | No switch (runs only while an event has an email to send or online payment is on) |
| 7:30 | Volunteer anniversary thank-you tasks | Volunteers | No switch |

In Setup, **Scheduled Jobs**, every Fundraising job reads "BarnCRM Fundraising" and its name:
Installment Top Up, Installments Overdue, Donor Levels, Ask Reminders, Opportunity Sync, Gift
Transaction Mirror, Thank-Yous and Pledge Reminders.

The rollup recalculation goes over every record once a week (Sunday unless the **Night to recalculate every total** setting says otherwise) and over what changed on the other nights; see
[How the Nightly Run Works](rollups.md#how-the-nightly-run-works).

The donor levels pass writes a donor only when its level or scores changed.

Rollup Builder adds its job while it is on, and modules add their own jobs to the same run when
they are installed (Fundraising, Volunteers, Logic Model Builder, Grants, Integration Builder). The Nightly Jobs panel lists every job your org has.

## Where to Find It

1. Open the **BarnCRM Settings** tab and choose the **General** section.
2. Find the **Nightly Jobs** panel.

The panel shows:

- whether the nightly run is scheduled, and when it last started and how it ended;
- every job in the order the run takes it, with its **Time**, its **Status** (On, Off, or
  Not Scheduled when it is on but the nightly run is not scheduled, so it does not run yet), its
  **Last Run** and its **Result**: Done, Done With Errors, Failed, Skipped (it was off),
  Gave Up Waiting, or Running.

A result other than Done comes with a short reason. Done With Errors means the job finished but
some of its records failed: the [Error Log](error-log.md) has the details. A job that keeps its
own summary of what it did (the Fundraising installment, reminder and thank-you jobs) shows it
under its result, and a job that is on but did not run when the last nightly run did is marked
**Missed Last Run**.

People who can manage BarnCRM Settings also see, on each job's row:

- **Turn On** or **Turn Off**, for a job with a switch of its own. It saves at once, for the
  whole organization, and turning a job on schedules the nightly run when it is not scheduled.
- **Run Now**, for a job that is safe to start by hand at any time (the Fundraising installment top
  up, installments overdue, pledge reminders and ask reminders). It starts the job's work now
  without waiting for tonight; the job still runs tonight as usual. Donor levels and
  thank-you emails have no **Run Now** here: the **Donor Levels and Scores** page has its own
  **Recalculate Now**, and thank-yous are sent from the Thank-Yous and Reminders page.

Every module's jobs, Fundraising's included, are on this one panel.

## How to Turn It On

The nightly run is scheduled for you when:

- BarnCRM is installed new (the install schedules it; a schedule that already exists is kept and
  no job's switch is changed), or you finish Turn On BarnCRM in Getting Started;
- you switch on a job that has its own switch, such as **Turn on seasonal addresses** or the
  Error Log's **Schedule Daily Run**;
- you press **Start Scheduled Jobs** on the panel, or Org Checkup's **Schedule All Nightly
  Jobs** fix.

A scheduled job runs as the person who scheduled it, so press the button as the administrator the
run should belong to. Use a System Administrator, who can see every record: a job skips the
records its scheduler cannot see, such as another person's archive rules. Only people who can
manage BarnCRM Settings see the button.

A job's switch is on its row of the panel, and also on its own page where it has one. Switching
a job off leaves it out of tonight's run; the run itself stays scheduled for the others.

## How Long History Is Kept

The **Record Cleanup** job deletes history BarnCRM keeps for you once it is older than your
organization's choice. Each choice is a number of days in a **Limits and Retention** box on
BarnCRM Settings, shows its default, and applies to the whole organization:

| Setting | Section | Default | Accepted | What is deleted |
|---|---|---|---|---|
| **Days to keep merge history** | General | 365 | 30 to 3650 | Job Run records of Kind Merge; every other kind (migration, household adoption, connection, receipt run and thank-you run) is kept until deleted (undo is offered for 15 days, so this does not shorten it) |
| **Days to keep field history** | General | 730 | 30 to 3650 | The changes [Field History](field-history.md) kept |
| **Days to keep settings changes** | General | 730 | 180 to 3650 | The record of who changed which setting |
| **Days to keep import and bulk job history** | General | 365 | 30 to 3650 | Finished imports and bulk jobs, with their rows and journal, once they can no longer be undone; and imports abandoned in Draft, Parsing or Preview (started and never committed), with their staged rows |
| **Days to keep field usage counts** | Org Optimizer | 730 | 90 to 3650 | Saved Field Usage counts |
| **Days to keep Error Log entries** | General | 180 | 1 to 3650, or 0 to keep every entry | Error Log entries, whatever their status |

A value outside the accepted range is read as the nearest end. An import that is still running,
or that can still be undone, is never deleted. An import is counted from the day it was
started, so a wizard left open and forgotten goes with the rest of the history after the same
number of days. The staged rows of a finished import go sooner or later by the **When to delete an import's rows** choice in the Data Manager section (see [Importing](importing.md)); Record Cleanup applies it
every night.

Modules that keep history of their own clean it up in the same job, while they are installed:

| Module | Setting | Default | Accepted | What is deleted |
|---|---|---|---|---|
| Payments | **Days to keep processor messages** (Payments section) | 365 | 30 to 3650 | Payment events that were processed (Applied, Ignored, Rejected or Failed); an event still Received is never deleted. See [Payments](payments.md) |
| Portal Builder | None: a fixed 30 days | 30 | | Portal sign-in sessions that are over (Ended, past their expiry, or a sign-in left at a code that has expired); an active session is kept. See [Portal Builder](portal-builder.md) |

## How Long a Job May Take

The run waits for everything a job started (batch and background jobs) before it moves on.
Only that work counts: other background work running in the org at the same time, such as an
import someone started, neither holds a job up nor makes it Done With Errors. The run
checks every two minutes. After six hours it gives up waiting on that job, records **Gave Up
Waiting**, and goes on with the next one. If a run is still going when the next night's run
starts, the new run takes over: the job the old run was on is recorded as **Gave Up Waiting**,
and the new run waits for what it started before beginning.

## Common Mistakes

- **Deactivating the person who scheduled the run.** The run stops with them. Org Checkup
  says so; press **Schedule Them Again as Me** on that finding.
- **Deleting the BarnCRM Nightly Jobs job in Setup.** Every nightly job stops. The panel and
  Org Checkup both say it is not scheduled; press **Start Scheduled Jobs** to put it back.
- **Looking in Setup, Scheduled Jobs, for each job.** Only the one run is there, plus
  **BarnCRM Nightly Jobs Continue** while a run is waiting for a job that is due later in the
  night. The panel is where each job's result is.

## A Five-Minute Walkthrough

1. Open **BarnCRM Settings**, choose **General**, and find **Nightly Jobs**.
2. If it says the run is not scheduled, press **Start Scheduled Jobs**. The panel now says it
   is scheduled.
3. Open the **Addresses** section and turn on **Turn on seasonal addresses**. Save.
4. Back on **Nightly Jobs**, the seasonal address swap now reads **On**.
5. The next morning, read the **Last Run** and **Result** of each job.
