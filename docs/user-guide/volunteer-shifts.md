# Volunteer Jobs, Shifts and Sign-Ups

This page covers the everyday side of scheduling volunteers: the jobs your organization needs
help with, the dated shifts of each job, and who signed up for each shift. Logging and approving
the hours people give, and hour letters, are on [Volunteer hours](volunteer-hours.md).

A volunteer is a person you already have in BarnCRM. There is no separate volunteer record:
sign-ups and hours link to the person.

**Before you start:** open the **BarnCRM Volunteers** app from the App Launcher. You need a
Volunteers permission set, which comes with your BarnCRM role (Team Member, Fundraising Staff, Admin or
Read Only). If the app is missing, ask your admin (see the
[Volunteers admin guide](../admin-guide/volunteers.md#roles-and-permission-sets)). Read Only
users can look at jobs, shifts and sign-ups but change nothing.

## To Find a Job or a Shift

1. Click the **Volunteer Jobs** tab, or the **Volunteer Shifts** tab.
2. Open the list view menu at the top left and pick a list:
   - Jobs: **All Jobs** or **Active Jobs**.
   - Shifts: **All Shifts**, **Shifts Needing Volunteers** (open shifts from today that still
     have places left) or **Past Shifts Still Open** (shifts that ended more than 7 days ago
     and were never closed).
3. Click a name to open the record. Every sign-up, across all shifts, is also listed on the **Volunteer Sign-Ups** tab, list view **All Sign-Ups**.

You should see: a job page with the **Shifts**, **Shift Schedules** and **Job Skills** lists and
its details beside them, or a shift page with the **Sign-Ups** panel in the main column and
**Details** and **Related** tabs beside it.

## To Create a Job

1. On the **Volunteer Jobs** tab, click **New**.
2. Fill in **Job Name**, and if you like **Description**, **Location** and **Coordinator**.
   Leave **Active** ticked.
3. Click **Save**.

You should see: the new job page. Its **Total Hours** and **Last Volunteer Date** stay empty
until someone's hours on it are approved.

To stop offering a job, clear **Active** rather than deleting it.

## To Create a Single Shift

1. Open the job and find the **Shifts** list.
2. Click **New**.
3. Fill in **Shift Name**, **Start Time**, **End Time** and **Volunteers Needed**. **Status**
   starts as **Open**. Leave **Location** empty to use the job's.
4. Click **Save**.

You should see: the shift in the job's **Shifts** list, and **Slots Remaining** equal to
**Volunteers Needed**.

A shift needs both a start and an end time: marking someone **Attended** uses them to work out
the hours.

## To Set Up a Shift That Repeats

Work that happens every week is set up once, as a shift schedule on the job, and BarnCRM creates
the dated shifts for you. Coordinators and Team Members can do this; only an admin deletes a
schedule.

1. Open the job and click **New Shift Schedule**.
2. Fill in **Schedule Name**, **Days of the Week** (pick one or more), **Repeat Every (Weeks)** (1 for
   every week, 2 for every other week), **Start Time**, **End Time**, **Start Date** and
   **Volunteers Needed**. Leave **End Date** empty to keep it running, and **Location** empty to
   use the job's. As you choose, a line under the fields says how many shifts this makes, for
   example "12 shifts will be created through 27 Apr 2026".
3. Leave **Active** ticked and click **Save**.

You should see: within about a minute, the new shifts in the job's **Shifts** list, each showing
the **Shift Schedule** it came from. **Created Through** on the schedule shows the last day it
has created shifts for. BarnCRM keeps adding shifts every night, a set number of weeks ahead
(your admin sets how many).

On the schedule's page, the **Volunteer Shifts** card says what comes next, for example "12
shifts will be created through 27 Apr 2026". To create them now instead of waiting, click
**Create Shifts Now**. You should see: "Shifts created: 12." and the card saying every shift is
created through that day.

**Changing a schedule** changes only its future shifts that nobody is using. Shifts with a
sign-up or hours are kept as they are, and **Shifts Kept** on the schedule says how many. Check
those by hand: they still have the old times.

**To end a schedule**, clear **Active** or set an earlier **End Date**.

## To Take One Day Off a Schedule

1. Open that day's shift.
2. Click **Edit**, set **Status** to **Cancelled**, and click **Save**.

Do not delete the shift: a deleted shift comes back the next time the schedule is changed, a
cancelled one does not.

## To Sign Someone Up for a Shift

1. Open the shift. The **Sign-Ups** panel at the top shows **Volunteers needed**, **Slots
   filled** and **Slots remaining**, and lists who is signed up.
2. Click **Add Sign-Up**.
3. Choose the **Person**. Leave **Status** as **Signed up**, or pick another status.
4. Click **Save**.

You should see: "Sign-up added." under the figures, the person in the list, and **Slots
filled** up by one.

More people than **Volunteers needed** can be signed up: **Slots remaining** then goes below
zero. If your admin turned on **Waitlist sign-ups when a shift is full**, a sign-up on a full shift is saved as
**Waitlisted** instead, and moves up to **Signed up** by itself when someone cancels.

## To Book a Group or a Weekly Regular

1. Sign up the group's leader, or the regular volunteer, as above.
2. Click their name to open the sign-up, then **Edit**.
3. For a group, set **Group Size** to how many are coming, the leader included, and add a
   **Group Name** if you like. For someone who comes to this shift every week, tick **Standing**.
4. Click **Save**.

You should see: **Places** on the sign-up shows the group size, and the shift's **Slots filled**
counts it. A standing sign-up adds the person to every later shift of the same schedule within a
few seconds. To stop a standing booking, cancel their sign-ups from the day they stop.

## To Find Shifts That Are Short of Their Minimum

Open **Volunteer Shifts** and choose the list view **Shifts Below Minimum**. It lists open shifts
still to come with fewer places filled than their **Minimum Volunteers**. Set a shift's minimum on
the shift (Edit, **Minimum Volunteers**); it cannot be more than Volunteers Needed.

## To See Why a Sign-Up Says Consent Needed

**Consent Needed** on a sign-up means the volunteer was under your organization's minor age at
booking and had no current guardian consent. A coordinator opens the person's **Volunteer
Readiness** card, completes their **Guardian consent** step (Guardian, Completed Date, Expires),
and decides whether they come. Nothing stops the sign-up.

## To Sign Up Someone From the Suggestions

Under the Sign-Ups panel, **Suggested Volunteers** lists up to ten active volunteers who are not
yet on the shift, best match first, with why each is suggested (skills the job needs, available
that weekday, hours already given on this job, onboarding up to date).

1. Open the shift and find **Suggested Volunteers**.
2. Read the **Why** column for the person you would like.
3. Click **Sign Up** on their row.

They are added as **Signed up**, the **Sign-Ups** panel updates and the person leaves the list.
Someone you add in the **Sign-Ups** panel leaves the list too, without reloading the page.
Someone who does not list the shift's weekday, or whose onboarding is not current, is listed
lower with that said, but you can still sign them up. If the card says nobody is left, every
active volunteer is already on the shift. Use **Add Sign-Up** for anyone who is not an active
volunteer.

## To Change a Sign-Up's Status

1. On the shift's **Sign-Ups** panel, find the person's row.
2. Before the shift starts, pick the new status in the **Status** column: **Signed up**,
   **Confirmed**, **Attended**, **No show** or **Cancelled**. Once it has started, the status
   shows as a badge: click **Change** beside it to open the same list.

You should see: the change saved at once, and a message naming the person and the new status.
A **Cancelled** sign-up frees its slot.

## To Mark Attendance After a Shift

1. Open the shift.
2. In each person's row, under **Attendance**, click **Attended** or **No Show**.
3. When everyone is marked, click **Close Shift** at the top of the **Sign-Ups** panel. If anyone
   is still **Signed up** or **Confirmed**, choose **Mark No Show and Close** or **Close Without
   Changing Them**, then click **Close Shift**.

You should see: for each person marked **Attended**, the message "An hours entry was recorded
for this attendance." BarnCRM creates their hours for the length of the shift, waiting for
approval like any other entry (if your admin has this turned on). Marking someone **Attended**
a second time records nothing more, and changing the status back deletes nothing. After
**Close Shift**, the message "Shift closed." and the shift's **Status** is **Completed**.

## To Edit a Sign-Up's Notes or Remove a Sign-Up

1. On the shift page, click the **Related** tab and find the **Sign-Ups** related list.
2. Open the row menu and choose **Edit** to change **Notes**, or **Delete** to remove the
   sign-up (Salesforce asks you to confirm).

To free the place but keep a record that the person had signed up, set the status to
**Cancelled** instead of deleting.

## To Know Whether a Volunteer Was Reminded

When your admin has turned on **Send shift reminders**, each person signed up for a shift gets one
reminder email before it, early in the morning, so you do not have to chase them.

1. Open the sign-up (click the person's name in the **Sign-Ups** panel).
2. Look at **Reminder Sent On**. A date and time means the reminder went out; empty means it has
   not yet, or the person is not emailed (no email address, or Email Opt Out is checked). A
   sign-up on a person account is reminded at that account's email.

A sign-up made after that morning's run for a shift that starts before the next morning's run
gets no reminder (for example someone who signs up at noon for a shift that evening). Tell those
volunteers directly.

To send a reminder again, a Coordinator clears **Reminder Sent On**; it goes out the next
morning if the shift is still within the reminder window. To stop a person being reminded,
change their sign-up to **Cancelled**.

## To Know Whether a Short Shift Was Announced

When your admin has turned on **Email past volunteers about open shifts**, a shift that starts in the next few
days and still has open places emails the active volunteers who have helped on that job before
and are not yet signed up, once, early in the morning. Open the shift and look at **Nudge Sent
On**: a date and time means the email went out; empty means it has not yet, or nobody could be
written to. People reply to you directly, so book anyone who says yes in the **Sign-Ups** panel.
To send the nudge again, a Coordinator clears **Nudge Sent On**.

## Common Problems

- Problem: "This person is already signed up for ..." when you add a sign-up. Why and what to
  do: a person can be signed up only once per shift. Change the status of the sign-up that is
  already there.
- Problem: "... is marked Attended, but no hours entry was created. A shift needs a start and an
  end time for its hours to be created automatically; otherwise enter the hours by hand." Why
  and what to do: the shift's times could not be used, or your admin has turned off hours from
  attendance. Enter the hours yourself (see [Volunteer hours](volunteer-hours.md#to-log-hours-by-hand)).
- Problem: "This shift ends before it starts. Check the start and end times." Why and what to
  do: fix **End Time** so it is after **Start Time**.
- Problem: "Check the schedule: pick at least one weekday, repeat every 1 to 52 weeks, ..." when
  saving a shift schedule. Why and what to do: one of the schedule fields is missing or out of
  range. The message lists each rule; fix the field and save.
- Problem: a schedule's shifts stop a few weeks out, or none appeared. Why and what to do: open
  the schedule and click **Create Shifts Now** to fill the missing days now. If it keeps happening, tell your
  admin: the nightly job that creates shifts may not be running.
- Problem: "This job has shifts or volunteer hours, so it cannot be deleted ..." Why and what to
  do: clear **Active** on the job instead.
- Problem: the **Sign-Ups** panel has no **Add Sign-Up** button or attendance buttons. Why and
  what to do: you have read only access. Ask your admin if you need to sign people up.
- Problem: "Showing the first ... sign-ups." Why and what to do: the panel shows a limited
  number of rows. Use the **Sign-Ups** related list on the **Related** tab to see them all.

## Related

- [Volunteer hours](volunteer-hours.md): logging, approving, profiles and letters
- [Reports and dashboards](reports-and-dashboards.md): the Volunteers dashboard
- [Getting around](getting-around.md)
- [People and households](people-and-households.md)
- Admin Guide: [Volunteers](../admin-guide/volunteers.md), including
  [Recurring shifts](../admin-guide/volunteers.md#recurring-shifts) and
  [Signing people up for a shift](../admin-guide/volunteers.md#signing-people-up-for-a-shift)
