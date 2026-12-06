# Volunteers

## What It Does

The BarnCRM Volunteers module keeps track of the work volunteers do: the **jobs** your
organization needs help with, the dated **shifts** of each job, who **signed up** for a shift,
and the **hours** each person gave. A volunteer is a person you already have in BarnCRM, so
there is no separate volunteer record: the module adds a few volunteer details to people (status,
volunteer since, emergency contact, availability) and links their sign-ups and hours to them.

**Where the volunteer details show.** In the BarnCRM Volunteers app a person opens on the
**Volunteers Contact Record Page** (or **Volunteers Account Record Page**), which has a
**Volunteer Profile** section: status, volunteer since, availability and emergency contact,
which you edit there, and the approved hour totals and first and last volunteer dates, which
BarnCRM calculates and you only read. The section shows once a person has a Volunteer Status
(Prospective, Active or Inactive; a status value you add yourself also needs adding to the
section's visibility rule in the Lightning App Builder, on a clone of the packaged page, because
an upgrade replaces the packaged one) or approved hours. Admins and Coordinators (who hold
Manage Volunteers) always see it, so they can set the status of someone new. A Team Member
(Volunteers Staff) does not see it until the person has a status or approved hours, so a
Coordinator sets a new person's first status. On an account, the person details show only on a person
account; a household or organization shows its hour totals once it has some. Other apps keep
their own person page (see Readiness at a glance, under Onboarding requirements).

Hours are entered by staff. When **Require hours approval** is on, a new entry waits as
**Submitted** until a coordinator approves or rejects it, and only approved hours count in any
total. Marking a sign-up **Attended** creates its hours for you (the **Create hours from attendance**
setting, on by default), so nobody types them twice. While automation is paused, attendance
creates no hours and nothing catches up later: enter those hours by hand. There is no volunteer
portal: volunteers do not log in.

This page covers installing the module, who gets which access, its settings, the volunteer
totals, the coordinator dashboard, the **Sign-Ups** panel on a shift, the **Approve Hours**
screen and recurring shifts.

## Before You Install

- Volunteers is offered in the **Nonprofit Edition** only (see [Module Manager](module-manager.md)).
- It needs the **BarnCRM Rollup Builder** module installed first: the volunteer totals are
  rollups. Install order is BarnCRM Core, BarnCRM Rollup Builder, then BarnCRM Volunteers.
- Fundraising is not needed.

## Installing

Install it from **Module Manager** (see [Module Manager](module-manager.md)). When the install
finishes, BarnCRM does five things on its own:

1. Creates the switch rows for the module's automations on the **Automation** page.
2. Creates the volunteer totals on the **Rollups** page (see [Volunteer totals](#volunteer-totals)).
3. Gives you, the person who installed it, the **Volunteers Admin** permission set.
4. Gives everyone who already has a BarnCRM role the Volunteers permission set for that role
   (next section). This runs in the background and takes a minute or two in a large org.
5. Adds the two shipped letter templates, an hours letter and a certificate (see
   [Hour letters and certificates](#hour-letters-and-certificates)). An upgrade adds only a
   shipped template you do not have, and never changes one you edited.

Open the **BarnCRM Volunteers** app from the App Launcher. It has the tabs **Volunteers Home**,
**Volunteer Jobs**, **Volunteer Shifts**, **Volunteer Hours**, **Skills**, **Dashboards** and
**Reports** for everyone with a Volunteers set, **Approve Hours** and **Volunteer Requirements**
for coordinators and admins, and **Document Templates** for admins only. The module's
settings are in the **Volunteers** section of **BarnCRM Settings**.

**Volunteers Home** is the app's first tab: three figures, each opening its list (approved
**Hours This Month**, hours waiting for approval, which opens **Approve Hours** for a
coordinator, and **Shifts Needing Volunteers**), then the **Approved Hours This Year by Job**
chart. A figure the person cannot read is left out; counts stop at 2,000 and show "2,000+".
When all three figures are 0, a note under them explains that the charts stay empty ("No chart
data.") until hours are approved. To change the chart, edit the page in the Lightning App Builder.

Until the org has a volunteer job, **Volunteers Home** opens on **Set Up Your First Volunteer
Job** instead of empty figures, for anyone who may create jobs. It offers **New
Volunteer Job** and, for someone who may import, **Import a File** (the Import tab, for a file
of volunteers or past hours). It goes away by itself once the first job is saved. From then on,
**New Volunteer Job** is in the page header for anyone who may create jobs.

Each of Jobs, Shifts, Hours, Requirements and Skills opens with ready-made list views:
**All Jobs**, **Active Jobs** and **Inactive Jobs**; **All Shifts**, **Shifts Needing Volunteers** (open shifts
from today with places left) and **Past Shifts Still Open** (shifts that ended more than 7 days ago and
are still Open); **All Hours** and **Awaiting Approval**; **All Requirements** and
**Not Current**; **All Skills**, **Active Skills** and **Inactive Skills**; **All Document
Templates**, **Active Document Templates** and **Inactive Document Templates**; and
**All Sign-Ups** (on the **Volunteer Sign-Ups** tab, after Shifts). Pick one from the list view
menu at the top left.

## Roles and Permission Sets

Give people their BarnCRM role on the [Access](access.md) page as usual, and the module gives
each role its Volunteers set:

| BarnCRM role | Volunteers set they get | What they can do |
|---|---|---|
| Admin (anyone holding BarnCRM Admin) | Volunteers Admin | Everything, including deleting a record entered by accident |
| Team Member, Fundraising Staff (Fundraising) | Volunteers Staff | Set up jobs and shifts, sign people up, enter hours; never deletes |
| Read Only | Volunteers Read Only | Look at jobs, shifts, sign-ups and volunteer details; sees no hours entries (see below) |

Whoever approves hours also needs **Volunteers Coordinator**: everything Staff does, plus see
and correct everyone's hours to approve or reject them, and manage skills, requirements and
onboarding steps. It is not a role: give it on the Access page under **Extra Permissions**, on
top of the person's role (usually Team Member).

When it happens:

- **At install**, for everyone who already has a role.
- **When you give a role on the Access page**, within a minute.
- **When you turn the module back on** in Module Manager, for anyone given a role while it was off.
- **Every night**, with BarnCRM's Role Access Check, for anyone given a role in Setup rather
  than on the Access page.

The module only ever gives a set: it never takes one away. If someone leaves a role, remove
their Volunteers set too, in Setup under **Users**, **Permission Set Assignments**.

**Volunteer Hours are private by default.** A Team Member sees the hours they entered
themselves; a Coordinator or Admin sees everyone's. A Read Only user enters none, so sees no
hours entries at all. The totals on a person count every approved entry whoever entered it, and
everyone who can see the person sees them.

## Skills and Interests

The module keeps your own list of skills and interests, for example "Spanish", "Forklift
licence" or "Working with children". It ships none: you write the list.

**Build the list.** Open the **Skills** tab and create one record per skill, with an optional
description (for example which licence counts). **Active** is on by default. A skill's page
lists the people who hold it (**Volunteer Skills**).

**Give skills to people.** On a person (a Contact, or an Account where your people are person
accounts), add a **Volunteer Skill**: pick the skill and a **Type**. **Skill** means the person
can do it; **Interest** means they would like to. A volunteer skill belongs to one person:
fill in the contact or the account, never both.

**Say which skills a job needs.** On a job, add a **Job Skill** from the **Job Skills** list for
each skill the job needs. Deleting the job deletes its job skills.

**Retire a skill, do not delete it.** A skill that any person holds or any job needs cannot be
deleted. Untick **Active** instead: it stays on the people and jobs that have it, and it cannot
be given to anyone or any job new. Saving a new volunteer skill or job skill with a retired
skill is refused with a message, as is changing an existing one to it. Tick **Active** again
to bring it back. A skill nobody holds or needs can be deleted.

**Repeats do no harm.** Nothing stops the same skill being added to a person twice (an import,
for example), and it changes no answer: matching asks whether a person holds a skill, not how
many times.

Who can do what: Admins and Coordinators manage the list and anyone's skills. Team Members add
skills to people and remove the ones they added, and can read the list. Read Only users read.
Admins, Coordinators and Team Members all add and remove a job's skills.

BarnCRM does not match volunteers to a shift by skill and availability; use these records to
search and filter for the people you need.

## Onboarding Requirements

Each onboarding step a volunteer goes through is one **Volunteer Requirement** on the person (a
Contact, or an Account where your people are person accounts): an **Application**, a
**Background check** or an **Orientation**. You can add more types in Setup (the **Type** field's
picklist values). Fill in the contact or the account, never both.

**One row per step started.** Add a row when a person starts a step. When a step lapses and is
done again, add a new row rather than overwriting the old one, so the history stays.

| Field | What it means |
|---|---|
| Status | Not started, In progress, Completed or Not approved. |
| Completed Date | The day the step was done. Required when the status is Completed, and not in the future. |
| Expires | The day a completed step lapses, for example two years after a background check. Empty means it does not lapse. It cannot be before the completed date. |
| Notes | A short note for the coordinator, such as the reference of a check. Never write what a check found. |
| Is Current | Worked out for you: ticked when the status is Completed and the step has not expired. |

Open the **Volunteer Requirements** tab in the BarnCRM Volunteers app (Admins and Coordinators
only) and choose the **Not Current** list view to see every step that is not completed or has
lapsed, or **All Requirements** for every row.

**Show skills and requirements on the person.** BarnCRM Core's person page layout belongs to
Core, so the module cannot add its lists to it. Add them once, in Setup: **Object Manager**,
**Contact** (or **Account** where your people are person accounts), **Page Layouts**, open the
layout your people use, choose **Related Lists**, and drag **Volunteer Skills** and **Volunteer
Requirements** onto the layout. Save. Team Members and Read Only users never see the
requirements list's rows, whatever the layout shows.

**Readiness at a glance.** In the BarnCRM Volunteers app, a person opens on the **Volunteers
Contact Record Page** (or the **Volunteers Account Record Page** for a person account): BarnCRM
Core's person page plus a **Volunteer Readiness** card. The card lists every requirement type
(Application, Background check, Orientation and any you added) with the person's most recently
added row for it: its status, completed date and expiry, and **Current** or **Not current**. A
type the person has no row for says **Not started**. Click a type to open its row. The card
only reads: it never stops a sign-up or hours. Admins and Coordinators see it; for Team
Members and Read Only users, and on a household or organization, the card shows nothing. After
adding a row, click the card's **Refresh** button to see it.

- **In the BarnCRM app, people open on Core's page, which has neither the readiness card nor
  the Volunteer Profile section (see What it does).** To show them there too, open Setup, then **Lightning App Builder**, edit **Volunteers Contact Record
  Page**, choose **Activation**, then **App, Record Type, and Profile**, and assign it to the
  BarnCRM app on desktop and phone. Do the same for **Volunteers Account Record Page** where
  your people are person accounts.
- **On a record page of your own**, open it in the Lightning App Builder, drag the **Volunteer
  Readiness** component onto it, add a field section with the volunteer fields, and save. To
  have both giving and volunteering on one page, clone
  **Fundraising Contact Record Page** (a packaged page is replaced on upgrade), add the component to
  the copy, and assign the copy.

**Nothing is blocked.** A person whose steps are not current can still be signed up and log
hours. The coordinator decides.

**Who sees them.** Requirements are private. Only Volunteers Admin and Volunteers Coordinator
read and edit them, all of them, whoever created the row. Team Members and Read Only users
cannot see them at all. The result of a background check is kept on the requirement and nowhere
else.

**Erasing a person.** [Erasing a person](erase-a-person.md) deletes their requirements and
empties them from the Recycle Bin. The Erasure record lists them by Id only. The person erasing
must also hold Volunteers Admin or Volunteers Coordinator: otherwise the erasure is refused, so a
background check is never left behind. What else erasing does to volunteer records is in
[Erasing a volunteer](#erasing-a-volunteer).

**Deleting a person.** Deleting a person (or a household or organization, with the people in
it) deletes their requirements and volunteer skills too, whoever deletes them, even someone who
cannot see requirements. Unlike erasing, this leaves them in the Recycle Bin for its usual 15
days. Merging duplicates is not deleting: the person you keep gets the other's requirements and
skills, background checks included. Restoring a person from the Recycle Bin does **not** bring
their requirements and skills back: re-enter them. This cannot be switched off, because a
background check must never outlive its person.

Their hours and sign-ups are **not** deleted. Each keeps its job and shift but no longer names a
person, and an hours entry deleted with its household names no household either. Approved hours
stay Approved and still count in the job's and the shift's totals, though in nobody's. To take
a person out of your records while keeping their hours counted, erase them instead
([Erasing a volunteer](#erasing-a-volunteer)); to take their hours out of the totals too, reopen
and delete those entries (or reject them) before you delete the person.

## Settings

As an admin, open the **Volunteers** section of **BarnCRM Settings**. It shows these
settings, and each saves org-wide as you change it, like the rest of BarnCRM Settings:
**Saving...** for a few seconds, then **Your settings are saved.** (see
[Saving Your Changes](barncrm-settings.md#saving-your-changes)). A setting you never changed uses
the default below.

| Setting | Default | What it does | Takes effect |
|---|---|---|---|
| Require hours approval | On | New hours wait as Submitted for a coordinator. Off means an entry counts as soon as it is saved. | Now |
| Create hours from attendance | On | Marking a sign-up **Attended** writes the hours for that shift, so nobody types them twice. | Now |
| Weeks ahead to create shifts | 8 | How many weeks ahead recurring schedules keep their shifts created, from 1 to 26. Default: 8. | A longer horizon at the next nightly run or schedule save; a shorter one removes no shift already created |
| Send shift reminders | Off | Volunteers signed up for a shift get one reminder email before it. See Shift Reminders below. | At the next 7:00 AM run |
| Days before a shift to remind | 1 | How many days before a shift its reminder goes out, from 1 to 14. Default: 1. | At the next 7:00 AM run |
| Send unfilled shift nudges | Off | Active volunteers who have helped on a job before get one email when one of its upcoming shifts is still short. See Unfilled Shift Nudges below. | At the next 7:15 AM run |
| Days before a shift to nudge | 3 | How many days before an unfilled shift its nudge goes out, from 1 to 14. Default: 3. | At the next 7:15 AM run |
| Value of one volunteer hour | 34.79 | What one hour is worth in your currency. See Value of Volunteer Time below. 0 hides every value. | Now |
| Send thank-you tasks | Off | A thank-you task when a volunteer reaches an hours milestone or an anniversary. See Thank-You Tasks below. | At the next 7:30 AM run |
| Hour milestones | 25, 50, 100, 250, 500, 1000 | The total hours that earn a thank-you task, separated by commas. | At the next 7:30 AM run |
| Waitlist when full | Off | A full shift waitlists new sign-ups and moves them up when a place frees. See Waitlists and Shift Minimums below. | Now |
| Guardian consent required | Off | A young volunteer's sign-up is flagged and gets a guardian consent step. See Young Volunteers below. | Now |
| Minor age | 18 | The age below which a volunteer needs guardian consent, from 1 to 21. | Now |
| Self-service profile form | Empty | The public form volunteers use on their personal page. See Public Sign-Up Page below. While it is empty, volunteers get no personal page: reminders carry no link to one and the public page offers no profile form. | At the next 7:00 AM reminder run |

## Value of Volunteer Time

**Value of one volunteer hour** turns hours into money for reports to funders and boards. The
default, 34.79, is the national value of a volunteer hour Independent Sector published for 2024;
change it to your state's figure or one your auditor gives you. It only displays, and nothing
stores a value:

- **Volunteers Home** shows **Value of Hours This Month**: this month's approved hours times the
  rate, in your org's currency.
- A volunteer's personal page (see Public Sign-Up Page) shows the value of their hours.
- Hour letter and certificate templates can use `{HourValue}` (the rate) and `{HoursValue}` (the
  person's hours in the letter's period times the rate).

Set it to 0 to hide the figure and the personal page's value; the two tokens then merge as empty.

## Thank-You Tasks

With **Send thank-you tasks** on, a morning run at 7:30 AM (your org time zone) creates an open
task due today, named for the volunteer, for each contact who:

- reached one of the **Hour milestones** in their **Volunteer Hours Total** since the last
  thank-you. A person who passes two milestones between runs gets one task, for the higher one.
  The contact's **Last Hour Milestone** (read only) records the milestone thanked, so nobody is
  thanked twice for the same one. Lowering a person's total never takes it back.
- started volunteering on this day one or more years ago (**Volunteer Since**).

The task goes to the contact's owner when that user is active, otherwise to the user the nightly
run belongs to. Org Checkup's fix for unscheduled nightly jobs schedules the run. Contacts only:
where your people are person accounts, add a report of milestones instead.

## Waitlists and Shift Minimums

**Volunteers Needed** is the most people you want on a shift; **Minimum Volunteers** (optional)
is the fewest it needs to go ahead. While fewer places are filled than the minimum, the shift's
**Below Minimum** is ticked, and the **Shifts Below Minimum** list view lists the open shifts still
to come that are short. Nothing is cancelled for you. The minimum cannot be more than Volunteers
Needed.

With **Waitlist when full** off (the default), a full shift still takes sign-ups and **Slots
Remaining** goes below zero, as before. Turn it on and:

- A sign-up made as Signed up or Confirmed on a full shift is saved as **Waitlisted** instead,
  from every screen: the Sign-Ups panel, the volunteer portal, the public sign-up page and
  imports. A waitlisted sign-up takes no place.
- When a place frees (a sign-up Cancelled or deleted, a group made smaller, or Volunteers Needed
  raised) on a shift still to come, waitlisted people move up to **Signed up**, oldest first. A
  group bigger than the places free is passed over for a smaller one behind it.
- Moving up sends no email of its own. With **Send shift reminders** on, the person gets the usual
  reminder before the shift.

**Slots Filled** counts places, not sign-ups, and leaves out Cancelled and Waitlisted sign-ups.
The **Volunteer shift slots filled** rollup in Rollup Builder is the Sum of **Places**, where
**Status** is not Cancelled or Waitlisted.

## Group and Standing Sign-Ups

**Groups.** A sign-up can hold a group: name the leader as the person, set **Group Size** to how
many come (the leader included) and, if you like, a **Group Name** such as the company or class.
**Places** shows how many places the booking takes, and the shift's figures count places.

**Standing sign-ups.** For someone who comes every week, book them on one shift of a recurring
schedule and tick **Standing**. BarnCRM books them on every later shift of that schedule, now and
each time the schedule creates more shifts. Their latest sign-up on the schedule decides whether
it continues: to end it, cancel their sign-ups from the day they stop. A standing booking does not
keep an old shift when you change the schedule's days or times; the person moves to the new
pattern's shifts.

## Young Volunteers and Guardian Consent

With **Guardian consent required** on, a sign-up for a contact younger than **Minor age** on the
day of the shift (from their **Birthdate**), who has no current **Guardian consent** step, is
saved with **Consent Needed** ticked and gets a **Guardian consent** onboarding step, Not
started, unless an unfinished one is already there. Complete that step like any other: set its
**Guardian** (the parent or guardian's contact), **Completed Date** and an **Expires** date, for
example a year later. Nobody is refused: you decide whether they come. People with no Birthdate,
or named by an account, are not checked.

On the public sign-up page, a form that also writes the guardian as a second person, with the
record key `guardian` (see the Form Builder admin guide), fills the step's **Guardian** for you.

## Background Check Details

A **Background check** step can say where the check is kept: **Provider** (the screening
company), **Reference ID** (its reference for the check) and **Entry Source** (**Entered**, the
default, or **Imported** for rows loaded from a provider's export with **Load One Object** in Data
Manager). BarnCRM never contacts a screening provider and never stores what a check found.

## Public Sign-Up Page

Needs **BarnCRM Form Builder** set up on a Salesforce Site ([Form Builder](forms.md)). Volunteers works the
same without it.

1. Build a sign-up form in Form Builder that writes a person (name and email at least), publish it and
   tick **Public**. The shift is passed to the form for you: add no shift question.
2. On each job to offer, tick **Show on Public Page** and paste the form's record ID into
   **Sign-Up Form**. Only Admins and Coordinators can change these two fields.
3. Share `<your site address>/FormsPublic?list=volunteers`. It lists the open shifts of public,
   active jobs that have not started, soonest first (up to 50). Each opens a page with the job's
   description, the shift's day, time and place, how many places are left, and the form.

The page never shows who is booked, the coordinator or notes. A sign-up is matched to an existing
person the way every Forms submission is, so returning volunteers are not duplicated, and booked
through the same rules as on the Sign-Ups panel: the waitlist, groups (a form question with the
key `groupSize` and `groupName`) and the guardian check all apply. A full shift with **Waitlist
when full** off says sign-up is closed.

**Personal page.** This is the simple, no-website way for a volunteer to see their own hours;
volunteers who should sign in to see everything use the Portal instead (see
[Public Site](public-site.md#site-page-or-portal-one-rule)). Build a second public form for profile updates with the questions
`availabilityDays`, `availabilityTimes`, `emergencyContactName` and `emergencyContactPhone`, publish
it, and put its record ID in **Self-service profile form**. Each shift reminder then ends with a
private link to the volunteer's own page: their upcoming shifts, approved hours this year and in
total with their value, their last ten approved entries, and the profile form. The link is signed
for that person and cannot be changed to show anyone else; answers update only that person's
availability and emergency contact. The link works for **Days a personal link works** in the
Form Builder settings (default 30); each reminder carries a fresh one, and an older link shows a kind
note that it has expired (see the Form Builder guide, Personal Links Expire). With no form set, or
Form Builder not on a Site, the line is left out of reminders.

## Shift Reminders

When **Send shift reminders** is on, every volunteer signed up for a shift gets one email
before it. A job named **Volunteer Shift Reminders** runs each morning and emails
everyone **Signed up** or **Confirmed** on an open shift that starts within **Days before a
shift to remind** days. With the default of 1 that is every shift starting today (later than
now) or tomorrow. The email names the job, the day and time, and the place when the shift has
one, and asks the person to tell you if they cannot come.

**Turning it on.** The setting ships off, because turning it on emails real people. Switch it on
in **BarnCRM Settings**, **Volunteers**. The 7:00 AM job is a step of
[BarnCRM Nightly Jobs](nightly-jobs.md), the one nightly run, and has no switch of its own:
it runs whenever Volunteers is on and the setting is on. If Org Checkup shows the nightly
run as not scheduled, use its **Schedule all nightly jobs** fix once. Nothing else needs
setting up.

**One reminder per booking.** Each due booking is stamped first: its **Reminder Sent On** field
holds the time, and only bookings whose stamp saved are emailed. That booking is never emailed
again, however long the lead time or often the job runs. A booking whose stamp could not be
saved is not emailed (so it is never emailed twice) and is listed in the **Error Log** as a
Warning. A booking whose email failed has its stamp cleared, so the next morning's run tries
again. To send a booking's reminder again, clear **Reminder Sent On** on the sign-up (Admin and
Coordinator can edit it).

**Late bookings can miss the reminder.** The morning run reminds bookings whose shift starts
after the run and before the end of the lead time. A booking made after that morning's run, for
a shift that starts before the next morning's run, gets no reminder: for example someone who
books at noon for a shift that evening. Tell such volunteers directly.

**From address.** Reminders are sent from the user who scheduled the morning reminder job (the
person who turned reminders on or saved the schedule), and replies go to that user. BarnCRM has
no separate from address setting for volunteer reminders.

## Unfilled Shift Nudges

When **Send unfilled shift nudges** is on, a job named **Volunteer Unfilled Shift Nudges** runs
each morning at 7:15 AM and writes once, for each open shift that starts within **Days before a
shift to nudge** days and still has open places (**Slots Remaining** above zero). The email goes
to active volunteers (**Volunteer Status** Active) who have approved hours on that shift's job,
are not already signed up for the shift in any status, have an email address and do not have
Email Opt Out checked. It names the job, the day and time and the place, and asks the person to
tell the coordinator if they can come. Nobody can sign up from the email: BarnCRM has no public
sign-up page.

**How many people.** At most three people for each open place, and never more than 25 for one
shift, starting with the people who have given the most hours on that job. A shift that needs
one person writes to three, not to the whole roster.

**Turning it on.** The setting ships off, because turning it on emails real people. Switch it on
in **BarnCRM Settings**, **Volunteers**, and set **Days before a shift to nudge** (default 3,
never blank). The job is a step of [BarnCRM Nightly Jobs](nightly-jobs.md) with no switch of its
own: it runs whenever Volunteers is on and the setting is on. Emails go through your Salesforce
org, so its daily email limit applies, and they come from the user who scheduled the nightly run.

**Once per shift.** Each due shift is stamped first: its **Nudge Sent On** field holds the time.
A stamped shift is never nudged again, even if it is still short the next day. A shift whose
stamp could not be saved is held back and listed in the **Error Log** as a Warning. A shift
none of whose emails went out has its stamp cleared, so the next morning's run tries again. To
nudge a shift again, clear **Nudge Sent On** on the shift (Admin and Coordinator can edit it).
A shift with nobody to write to is stamped and left alone.

**Who is never emailed.** A person with **Email Opt Out** checked on their contact (or person
account), a person with no email address, a sign-up that is Cancelled or marked No show or
Attended, and any shift that is Cancelled or has already started. Where your people are person
accounts, a sign-up that names the person account (as the Sign-Ups panel books one) is reminded
at the person account's own **Email**, greeted by its first name.

**Email limits.** Reminders go out through your Salesforce org's own email, so your org's daily
limit on emails sent by Apex applies, and the same limit is shared with every other BarnCRM email
(for example donor thank-yous). Salesforce says what your edition allows under **Setup**,
**Company Information**. When the limit is reached the rest are not sent: their stamps are
cleared, a Warning in the **Error Log** counts them, and the next morning's run tries them again while
their shift is still ahead. The emails come from the address of the person who scheduled the
job and are plain text, not logged on the person's page. There is no mass email tool, no text
messages and no "still need you" message for unfilled shifts in this version.

## Recurring Shifts

Most volunteer work repeats. Instead of adding each Saturday's shift by hand, add a **shift
schedule** to the job: on the job, click **New Shift Schedule** (or **New** in the **Shift
Schedules** list) and fill in the fields below. In **New Shift Schedule**, a line under the
fields says how many shifts the pattern makes from today through the horizon, for example "12
shifts will be created through 27 Apr 2026", and changes as you pick days, the repeat and the
dates. As **Create Shifts Now** does, it leaves out a shift today whose start time has
already passed. **Edit Schedule** on a schedule's page is the same form for an existing schedule.

| Field | What to enter |
|---|---|
| Schedule Name | What you call it, for example "Saturday sorting". |
| Days of the Week | The days a shift falls on. Pick several for "Tuesdays and Thursdays". |
| Repeat Every (Weeks) | 1 for every week, 2 for every other week, counted from the week of the start date. |
| Start Time, End Time | The times of each shift, in your organization's time zone (Setup, **Company Information**). A 9:00 shift stays at 9:00 when the clocks change. |
| Start Date, End Date | The first and last days a shift may fall on. Leave End Date empty to keep it running. |
| Volunteers Needed | The places on each shift. |
| Location | Copied to each shift. Leave it empty to use the job's location. |
| Active | Untick to end the schedule. |

When you save, BarnCRM creates the schedule's shifts from today up to the **Weeks ahead to create shifts**
setting (8 by default), usually within a minute. Each is an ordinary shift: people sign up,
attend and log hours on it as on any other. It appears in the job's **Shifts** list and shows the
schedule it came from. Every night
at 3:00 AM BarnCRM adds the next days, so the schedule always reaches the horizon. **Created
Through** on the schedule shows the last day it has created shifts for.

**The schedule page.** A schedule's record page shows its details and its shifts as tabs, and
beside them a **Volunteer Shifts** card that says what the next run creates, for example "12
shifts will be created through 27 Apr 2026", or that every shift is already created through a
day. **Create Shifts Now** on that card creates the missing shifts at once, with the same rules
as the nightly job, instead of waiting for it. The card says how many it created. An inactive
schedule, or Volunteers turned off in Module Manager, creates nothing, and the card says why.
The button needs create access to shifts, which the Volunteers Admin, Coordinator and Staff sets
give.

**Changing a schedule changes only future shifts nobody is using.** When you change the days,
Repeat Every (Weeks), times, start date, places or location, BarnCRM removes the schedule's future
shifts that have no sign-ups, no hours and are not cancelled, and creates them again from the
new pattern. Past shifts, shifts with a sign-up or hours, and cancelled shifts are kept as they
are, and no day gets a second shift. **Shifts Kept** on the schedule then says how many future
shifts with a sign-up or hours were kept (cancelled shifts are not counted): check those by hand,
because they still have the old times. The next save that changes none of those fields and not
the end clears the number. Changing only the name changes no existing shift. Any save of an
active schedule also creates the days up to the horizon it is still missing; to fill a
schedule now without changing it, click **Create Shifts Now** on its page. When one save changes many
schedules (an import or a mass edit), the ones beyond what a single save can handle are updated
in the background a few minutes later, or by the nightly job at the latest: until then they keep
their old shifts and show no Shifts Kept. Deleting many schedules at once works the same way:
some of their future shifts may stay for a few minutes before they go.

**Ending a schedule.** Untick **Active**, or set an earlier **End Date**: the future shifts it no
longer covers that have no sign-ups or hours and are not cancelled are removed, and the rest
stay. Tick **Active** again, or set a later **End Date**, and the missing days are created again.
An admin can delete a schedule: its future shifts with no sign-ups or hours go with it, and the
shifts that stay lose their link to it.

**Taking one day off.** Open that day's shift and set its **Status** to Cancelled. Do not delete
it: a deleted shift comes back the next time you change or restart the schedule, a cancelled one
does not.

**Coordinators and Team Members** create and change schedules; only an admin deletes one. The
shifts a change removes are removed for them, although they cannot delete shifts themselves.
Read Only users see schedules and change nothing.

**The nightly run** is a step of [BarnCRM Nightly Jobs](nightly-jobs.md), **Volunteer
Schedules** at 3:00 AM (Setup's **Scheduled Jobs** page lists only the one run, BarnCRM
Nightly Jobs). The step has no switch of its own. If **Org Checkup** says the nightly run is
not scheduled, use its **Schedule All Nightly Jobs** fix. While Volunteers is turned
off, no shifts are created; the first night after you turn it back on catches up.

## Hour Letters and Certificates

A coordinator can give a volunteer a PDF letter stating their hours (for a school service
requirement, court ordered service or an employer's matching program) or a certificate of
service. Each one counts only **Approved** hours with a **Date Worked** in the period chosen, and
only the hours the coordinator can see. It is saved as a file on the person's record (the
**Files** list), and that file is the record that it was given. Fundraising is not needed.

**Who can.** Making a letter needs the **Manage Volunteers** permission, which the Volunteers
Coordinator and Volunteers Admin sets give. Only Volunteers Admin edits templates.

**Templates.** Volunteer letters are document templates, kept with every other BarnCRM letter
template on the **Document Templates** tab. A volunteer template has a **Kind** (Hours letter or
Certificate), a **Body** of HTML and an **Active** box. One template per kind is active: ticking
**Active** on one clears it on the others of its kind. Edit the shipped
templates or write your own. The body can use these tokens, each filled in when the letter is
made:

| Token | Filled with |
|---|---|
| `{OrganizationName}`, `{OrganizationAddress}` | The organization's legal name and address from BarnCRM Settings (the address on one line, its parts separated by commas) |
| `{PersonName}`, `{FirstName}` | The person's name, and their preferred name (or first name) |
| `{Hours}` | Their approved hours in the period |
| `{JobList}` | A list of each job with its hours in the period |
| `{FromDate}`, `{ToDate}`, `{Today}` | The period and the day the letter was made |

A token spelled wrong is printed as typed, so a test letter shows the mistake. Names and job
titles are printed as plain text, so a person or job name can never change the layout. Keep the
HTML simple (paragraphs, headings, lists, inline styles): the PDF service does not run scripts.
Fill in your legal name and address in the Organization section of BarnCRM Settings first;
until you do, those tokens print nothing.

The shipped templates come back at every upgrade if you delete them (inactive when their type
already has an active template). To stop using one, clear its **Active** box rather than
deleting it. BarnCRM recognizes the letters it generated by their template's name, so a letter
made before its template was renamed or deleted is no longer recognized: erasing that person
keeps it, listed as **Kept** with their other files, for you to delete by hand (see Erasing a
volunteer below).

**One person.** The **Volunteer Letter** action is already on the **Volunteers Contact Record
Page** and the **Volunteers Account Record Page** (the pages the BarnCRM Volunteers app uses), in
the actions at the top of the record. On a record page of your own, or in another app, add it
yourself. If the page lists its own actions, open it in the Lightning App Builder, select the
highlights panel and add **Volunteer Letter** to its actions. Otherwise, in Setup go to **Object
Manager**, **Contact**, **Page Layouts**, open each layout your people use, choose **Mobile &
Lightning Actions** in the palette, and drag **Volunteer Letter** into the **Salesforce Mobile
and Lightning Experience Actions** section (click **override the predefined actions** first if
that section says its actions are predefined). If your people are held as person accounts, do
the same under **Object Manager**, **Person Account**, **Page Layouts**.

On a person, click **Volunteer Letter**, choose the template and the **Period**: **This Year**
(1 January to today, the default), **Last Year** (the whole year before) or **Custom**, which
shows **From** and **To** dates to type. Click **Preview** to read it, then **Generate**. The action offers the active template of each type, so make a
new template active to try it. A person with no approved hours in the period gets no letter,
and the action says so. On a household or organization account the action says that letters
are for people.

**Many people at once, without Flow Builder.** On the **Approve Hours** tab, **Volunteer
Letters** (top right, for anyone with Manage Volunteers) opens a dialog: choose the **Template**,
the **Period** (This Year, Last Year or Custom, as on the single letter) and **Letters For**:
**Everyone with approved hours in the period** (up to 2,000 people; for more, choose a shorter
period) or **People I choose**, picked one at a time. **Make Letters** starts the same background
job as the flow action below, says how many people it covers, and ends with the same
notification. Nobody with approved hours in the period starts nothing, and the dialog says so.

**A list of people from a flow.** In Flow Builder, the **Generate volunteer letters** action takes a list of
person Ids, a letter **Type** and the period, and makes the letters in the background, ten people
at a time; each appears in that person's **Files** within a few minutes. The Type is the picklist
value as written on the template, **Hours letter** or **Certificate**, and the action uses that
type's active template. If the type has no active template, or the period is missing or
reversed, the action stops before anything starts and its fault path carries a message saying
why. Several requests in one transaction (for example a record-triggered flow on 200 records)
run as one job.

**When it ends.** The person who started the job gets one notification (the bell, and the mobile
app) with how many letters were made, how many people were skipped and why (for example no
approved hours in the period), and how many failed; for failures it says to try again and to
ask a BarnCRM admin to check the [Error Log](error-log.md) if it happens again. It is the BarnCRM job notification, so the **Send long job notifications**
option in BarnCRM Settings turns it off.

## Jobs Made for an Event

When BarnCRM Events is installed, its event page can add volunteer jobs and shifts here
for an event. Such a job carries the event's record ID in **Event ID** (text, not a link) and is
otherwise an ordinary job: sign-up, reminders, nudges, hours and totals work on its shifts as on
any other. Leave **Event ID** as it is; clearing it makes the job disappear from the event page.
Events needs nothing from you beyond the Volunteers permission sets, and Volunteers does
not need Events.

## Signing People Up for a Shift

Open a shift (from **Volunteer Shifts**, or from its job). The shift page puts the **Sign-Ups**
panel and **Suggested Volunteers** in the main column, and the shift's details and related lists
as two tabs beside them. The **Sign-Ups** panel shows how many **volunteers are needed**, how many **slots are filled** and how many
**remain** as three figures, with a bar for the share of places filled, and lists who is signed
up. A cancelled sign-up frees its slot; slots remaining goes below zero when more people are
booked than were asked for, which is allowed. With nobody booked yet, the panel says so and
offers **Add Sign-Up**.

- **Add Sign-Up** opens a short form: choose the **Person** (in an org where people are person
  accounts, only person accounts are offered), pick a **Status** if it is not **Signed up**, and
  click **Save**. Signing the same person up twice for one shift is refused, with a message
  naming the shift: change the sign-up that is there instead.
- Each row shows one control for the moment you are in. Before the shift starts, change a
  sign-up's **Status** in its row: Signed up, Confirmed, Attended, No show or Cancelled. The
  change saves at once.
- Once the shift has started, each row leads with **Attended** and **No Show**, which mark
  attendance in one click, and shows the status as a badge with a **Change** link that opens the
  same status picker. When **Attendance creates hours** is on, marking someone Attended records
  their hours for the length of the shift, waiting for approval like any other entry, and the
  panel says so. Marking attendance a second time records nothing more, and changing it back
  deletes nothing.
- **Close Shift**, once the shift has started and while it is still Open, sets its **Status** to
  **Completed**. When people are still Signed up or Confirmed, it asks whether to **Mark No Show
  and Close** (the default) or **Close Without Changing Them**. It needs edit access to shifts,
  which the Volunteers Admin, Coordinator and Staff sets give.
- Click a person's name to open their sign-up record. The shift page also has a **Sign-Ups**
  related list on its **Related** tab: use it to edit a sign-up's **Notes** (row menu, **Edit**) or to
  remove one (row menu, **Delete**, which asks you to confirm). To keep the record but free the
  slot, set its **Status** to Cancelled instead of deleting it.

A message under the figures, also shown as a toast, says what changed. Read Only users see the
panel without the buttons, pickers or attendance buttons.

## Suggested Volunteers

Below the Sign-Ups panel, the **Suggested Volunteers** card lists up to ten active volunteers
who could fill the shift, best match first, each with the reasons ("Has 1 of the 2 skills this
job needs", "Available on Saturdays", "12 approved hours on this job"). **Sign Up** on a row books
the person through the same save as **Add Sign-Up**, so the same rules apply (one sign-up per
person per shift, the same permissions), and the Sign-Ups panel updates at once; a change in
the Sign-Ups panel updates the card at once too. The card
changes nothing else and shows nothing to Read Only users or on a shift that is Cancelled or
Completed. There is nothing to switch on.

**Who is offered.** People whose **Volunteer Status** is **Active** and who have no sign-up on
that shift (a cancelled one counts: change it instead of adding another). Of an org with more
than 500 active volunteers, the 500 with the most hours are ranked, and the card says so.
Where your people are person accounts, they are offered too, and **Sign Up** books the person
account, as **Add Sign-Up** does; one already booked on the shift by the account is not offered.

**How they are ranked.** Each person scores points for what the data already says. Nothing
here is a setting: the weights are fixed and listed so you can predict the order.

| Signal | Points |
|---|---|
| Skills the job needs (**Job Skills** on the job) that the person holds as a **Skill** | Up to 30, in proportion to how many of them they hold |
| Needed skills the person holds only as an **Interest** | Up to 10, in the same proportion |
| The shift's weekday is one of the person's **Availability Days** | +25 |
| The person lists availability days and the shift's weekday is not one | minus 25 |
| No availability days recorded | 0 (the card says so) |
| Approved hours on this job | Up to 20, reaching it at 40 hours |
| Approved hours in total | Up to 5, reaching it at 200 hours |
| Onboarding: the latest step of every type is **Completed** and not expired | +10 |
| Onboarding: some step is not completed, or has expired | minus 15 |

People with equal scores are listed by name. The onboarding signal needs the person using the
card to be able to see onboarding steps (Admin and Coordinator); for Team Members it is left
out. A person is never hidden for a low score: unavailable and not-cleared people sort lower and
say why, and the coordinator decides.

## Logging Hours

Hours can be entered with **New** on the **Volunteer Hours** tab, as always, or with the **Log
Hours** action at the top of a person (contact or person account), a shift or a job in the
BarnCRM Volunteers app. Log Hours opens a short form with one **Person** picker (person accounts
only, in an org that has them) and the record's values filled in: a person fills the person
(and, when they are signed up for a shift today that is not cancelled, waitlisted or a no
show, that shift as below), a job fills the job, and a shift fills the job, the shift, the
date and the shift's length. On a
household or organization, pick the person. It saves like **New**, so every hours rule applies
and the entry waits as Submitted when approval is required. Anyone who can create hours
entries can use it; others see a note saying their role cannot enter hours. The job page also
lists the job's shifts, schedules and skills in its main column, with the details beside them.

To add Log Hours to a record page of your own, add the **Log Hours** action of that object
(Contact, Account, Volunteer Shift or Volunteer Job) to the page's highlights panel.

The same form is also the **Log Hours** tab (in the App Launcher; Volunteers Staff,
Coordinator and Admin see it). Opened with `c__personId` in the address it starts on that
person, with today's shift as above, and returns to their page after **Save** or **Cancel**;
opened on its own it starts empty and clears itself after each save.

### Volunteering at a Glance

In the **BarnCRM Console** app a person opens on Core's page, which shows no volunteering. Volunteers
adds a **Volunteering at a Glance** card to that page's glance area (the record glance seam):
**Volunteer Hours This Year** and **Last Volunteer Date** (the rollups already on
the person), with **Log Hours** (the tab above, on that person) for someone who may create
hours. An organization's page gets the card when its people (contacts whose **Primary
Affiliation** is the organization) have approved hours this year: **Approved Hours This Year by
Its People**, **Volunteers This Year** and **Last Volunteer Date**, counted from the hours
entries themselves, so a volunteer hours report shows the same. Households get no card, and nor
does anyone who cannot read volunteer hours. There is nothing to set up: the card shows while
Volunteers is installed.

## Approving Hours

Coordinators and admins (anyone holding **Manage Volunteers**) approve hours on the **Approve
Hours** tab of the BarnCRM Volunteers app. It lists hours entries oldest first, 50 to a page,
with the person, job, shift, date worked, hours and **Notes** of each (a long note is cut short;
point at it to read it all). Click a person's name to open the hours entry itself, to check an
odd one before deciding. With nothing waiting, the tab says so.

- **Show** picks which entries are listed: **Submitted** (the default, the ones waiting for
  you), **Approved** or **Rejected**. **Job**, **From** and **To** narrow the list to one job and
  a range of dates worked. The list changes as you change a filter. A **From** date later than
  the **To** date is refused with a message on the field, and the list stays as it was.
- Tick the entries to act on, or tick the box in the heading row to select the whole page.
- **Approve** approves the selected entries: they count in totals from now on, and record you
  and the time in the entry's **Reviewed By** and **Reviewed Date** fields.
- **Reject** asks for a reason, which is required, then rejects the selected entries with it. The
  person who entered them sees the reason on the entry.
- **Reopen**, on the Approved and Rejected lists, moves the selected entries back to Submitted, so
  they can be corrected, deleted or decided again. An approved entry cannot be edited or deleted
  until it is reopened.

A message under the buttons, also shown as a toast, says how many entries moved. An entry that
could not be moved (one you can see but not edit, for example) is named there with the reason,
and the others still move. **Previous** and **Next** move between pages; when one of them has
nowhere left to go, keyboard focus moves to the other, or to the page number.

Someone without Manage Volunteers who opens the screen sees a note saying approving needs that
permission, and the list without the buttons. Read Only users see no hours at all.

Approving here is the only way an entry's status changes: editing the Status field on the record
is refused, for everyone.

## Volunteer Totals

The module adds totals of approved hours to people, households, jobs and shifts. They are
ordinary rollups on the **Rollups** page (see [Rollups](rollups.md)), created at install, each
of which you can edit or switch off there. Only **Approved** hours count: a Submitted or Rejected
entry adds nothing, and reopening an approved entry takes it back out of every total until it is
approved again.

| Where | Total | What it shows |
|---|---|---|
| Person and household | Volunteer Hours Total | Every approved hour this person or household has given. |
| Person and household | Volunteer Hours This Year | Approved hours in the current fiscal year, by Date Worked. |
| Person and household | Volunteer Hours Last Year | Approved hours in the previous fiscal year. |
| Person and household | First Volunteer Date | The first day they gave time, which a service award counts from. |
| Person and household | Last Volunteer Date | The most recent day they gave time, which a lapsed volunteer report counts from. |
| Volunteer job | Total Hours, Last Volunteer Date | Approved hours on the job, and the most recent day anybody worked it. |
| Volunteer shift | Total Hours | Approved hours on the shift. |
| Volunteer shift | Slots Filled | Sign-ups that are not Cancelled. Slots Remaining is Volunteers Needed less this. |

The fiscal year is your org's fiscal year in Setup (shown read only in **BarnCRM Settings**,
**General**). A total moves when
the hours or sign-up is saved, by anyone who saves it (a total is read only for every role, so
nobody types one), and the nightly run checks every total again.

**No "last calculated" line on people without Fundraising.** The line that says when a person's or a
household's totals were last worked out comes from the Fundraising module. In an org without Fundraising,
volunteer totals on people are still right, but no such line shows. Jobs and shifts always have
their own **Totals Last Updated**.

**While the module is off.** While Volunteers is off (next section), saving hours or sign-ups
does not move any total at once. The nightly run still brings every volunteer total up to date,
on or off, so they catch up by the next morning. To bring them up to date at once, open the
**Rollups** page and click **Recalculate All**.

## The Volunteers Dashboard and Reports

The module ships one dashboard, **Volunteers**, and four reports it reads, in folders named
**BarnCRM Volunteers**. Nothing has to be built: open the **BarnCRM Volunteers** app, choose
**Dashboards**, open the **BarnCRM Volunteers** folder and open **Volunteers**.

| Chart | What it shows |
|---|---|
| Approved hours this year, by job | One bar per job: the approved hours with a Date Worked this calendar year (1 January to 31 December). Submitted and Rejected hours are not counted. The totals on a person or household, **Volunteer Hours This Year**, follow the fiscal year start month in BarnCRM Settings, so the two can differ when your fiscal year does not start in January. |
| Hours awaiting approval | Every entry still **Submitted**, oldest first, with the date it was entered and the **Days Waiting** since. Ten rows show; click the title for the whole list. |
| Unfilled shifts, next 14 days | **Open** shifts starting in the next 14 days with **Slots Remaining** above zero, soonest first. Cancelled and completed shifts are left out. |
| Lapsing volunteers | People whose **Last Volunteer Date** (last approved hours) was between six and twelve months ago, longest gap first. It reads the Last Volunteer Date total on the person, so it follows approved hours only. |

The reports are ordinary Salesforce reports in the same folder, built on four report types the
module ships (**Volunteer Hours with Job and Shift**, **Volunteer Shifts with Job**, **Volunteer
Sign-Ups** and **Volunteers**). Anyone can open one, change a filter and save a copy of their own
without changing what everyone else sees. The Volunteers report type reads people on Contact, so
the **Lapsing volunteers** report can show no rows in an org whose people are person accounts;
that org builds its own lapsing report on an account-based report type.

**Who sees what.** The dashboard runs as one specified user, the admin who installed or deployed
the package, so everyone who opens it sees the hours and sign-ups that user can see, not their own
view. Hours are private, so share the folder only with people who are allowed to see all volunteer
hours, such as Coordinators. The folders ship public read only, and all four
Volunteers permission sets can run and view the reports and dashboards. No Volunteers set
creates or customizes reports and dashboards: those rights come from the person's profile, as for
any other Salesforce report, so your organization decides who builds them. No Volunteers set edits
or deletes everything in public folders: to let someone change the shipped folders themselves,
share those folders with them as Manager in
Salesforce.

**How to change the running user.** The running user is the admin who installed or deployed the
package. To change it, open the dashboard, choose **Edit**, open the dashboard's properties, and in
**View dashboard as** choose a person who can see all volunteer hours, for example a coordinator.
Everyone then sees that person's view, so choose carefully. Save. BarnCRM has no dashboard that reads as each
viewer.

**How to add it to the home page.** Open the Home page, choose the gear and **Edit Page**, drag a
**Dashboard** component on, choose **Volunteers** in the BarnCRM Volunteers folder, and save and
activate the page for the BarnCRM Volunteers app.

**Subscribing.** With the dashboard open, choose **Subscribe** to have it emailed to you on a
schedule you pick.

## Org Checkup Findings

With Volunteers installed, [Org Checkup](health-check.md) also asks five questions about it.
They are asked only of someone who may manage BarnCRM Settings, and not at all while Volunteers
is turned off. Counts stop at 1,000, and each finding about records links the first five.

| Finding | Why it matters | How to fix it |
|---|---|---|
| **Volunteer hours entries have waited more than 14 days for approval** (amber) | Hours count in no total and no letter until a coordinator approves them, so the volunteer looks as if they gave less time than they did. | **Open Approve Hours**, choose Submitted, and approve each entry, or reject it with a reason when it is wrong. |
| **Past shifts are still Open** (blue) | Nothing closes a shift by itself. A shift that ended more than 7 days ago and is still Open usually means attendance was never marked, so the people who came have no hours. | **Open the shift list** opens the **Past Shifts Still Open** list view, which shows the same shifts the finding counts. Open each shift, mark who came on its Sign-Ups panel, then click **Close Shift** there (or set Status to Cancelled if it did not happen). |
| **Shift schedules have not created shifts far enough ahead** (amber) | A schedule should keep shifts created as many weeks ahead as **Weeks ahead to create shifts** says. One more than two days short (or short of its End Date) means nobody can be signed up for the days missing. | Usually the nightly Volunteer Schedules job is not running: if Org Checkup also lists nightly jobs that are not scheduled, use that fix. To fill one schedule now, open it from the finding and click **Create Shifts Now**. |
| **Shipped volunteer totals are turned off** (blue) | The fields those totals fill stop updating, and the reports, list views and dashboard that use them go stale. | If you turned them off on purpose, nothing is wrong. Otherwise **Open Rollup Builder**, set each one Active, then choose **Recalculate**. A shipped total that is missing altogether is the Rollup Builder's own **Shipped totals are missing** finding, which can restore it. |

## Erasing a Volunteer

When someone asks to be forgotten, [Erasing a person](erase-a-person.md) anonymizes their record.
With Volunteers installed it also does this, all in the same step and all undone together if
anything is refused:

| Record | What happens | Why |
|---|---|---|
| Volunteer hours | Kept, with their date, hours and status, still credited to the anonymous record. The **Notes** on each are emptied. | The hours your organization received stay in every total, job and shift. Approved hours are erased like any other: nothing that approval locks is changed. |
| Shift sign-ups | Kept, with their **Notes** emptied. A booking that is Signed up or Confirmed on a shift that has not started is set to **Cancelled**. | Shift counts stay right, the place is freed, and nobody expects the person. |
| Volunteer skills and interests | Deleted, and emptied from the Recycle Bin. | A skill or interest is a fact about the person. |
| Onboarding requirements | Deleted, and emptied from the Recycle Bin. | A background check result lives nowhere else. |
| Volunteer totals on the person | Kept. | They say nothing about who the person was, and they still match the hours kept. |
| Hour letters and certificates | The ones BarnCRM generated for the person are deleted, and emptied from the Recycle Bin. The preview lists them as **Deleted**. Any other file on the person's record, including a letter you saved or uploaded yourself or one whose template has since been renamed or deleted, is kept and counted with the person's other files, as **Kept** (the generated letters listed as Deleted are not counted there): delete those by hand. | A generated letter prints the person's name, and BarnCRM knows exactly which files it made; the hours it reported are kept. A file someone else saved can hold anything, so BarnCRM lists it rather than erasing it ([Erasing a person](erase-a-person.md)). |
| Rejection Reason on hours | Emptied, on every entry that has one (the entry stays Rejected). The preview lists it as **Cleared**. | A reason a coordinator typed can name the person or what they did, so it goes like the Notes. |

The preview lists each of these before you confirm. The person erasing must hold **Volunteers
Admin** or **Volunteers Coordinator** when the person has any volunteer records: otherwise
nothing is erased, and the message says "To erase a volunteer you also need Volunteers Admin or
Volunteers Coordinator." A person with no volunteer records can be erased without them.

## Households and Volunteer Hours

Hours are credited to the household the person was in when the hours were saved, and stay there
when the person moves (as gifts do). So a household that hours point at is never deleted by the
empty household tidy-up: if the last person moves out of a household with volunteer hours, the
household is kept, quietly, with no Error Log entry, so its history still adds up. The same holds
for the nightly tidy-up of households emptied by deleting people and for undoing an import.
A household with no hours (and nothing else pointing at it) is tidied away as usual.

Merging two households moves every hours entry of the household merged away to the household you
keep, approved ones included. That household's volunteer totals catch up at the next nightly
run, or at once with **Recalculate All** on the Rollups page.

## Turning It Off

Turning Volunteers off in Module Manager stops its automations; the records stay. Hours and
sign-ups saved while it is off are counted in the totals at the next nightly run, or when you
click **Recalculate All** on the Rollups page. No Volunteers set is given while it is off.

## A Five-Minute Walkthrough

Do this as Maria, who holds the Admin role, with a second user, Priya, who has none yet.

1. On the [Access](access.md) page, give Priya the **Team Member** role, then, under **Extra
   Permissions**, give her **Volunteers Coordinator**.
2. In Setup, open Priya's user record and look at **Permission Set Assignments**. Within a
   minute she holds **Volunteers Staff** as well as **Volunteers Coordinator**.
3. Open the **BarnCRM Volunteers** app. On **Volunteer Jobs**, create a job called "Food
   pantry" with yourself as **Coordinator**.
4. On the job, add a shift for next Saturday from 9:00 to 12:00 with **Volunteers Needed** 3.
   **Shift Name** is required, so type one, for example "Saturday sort".
5. Open the shift. In the **Sign-Ups** panel click **Add Sign-Up**, choose any person in your
   sample data and click **Save**. **Slots filled** is 1 and **Slots remaining** is 2.
6. Click **Attended** on that sign-up's row. The panel says an hours entry was recorded. On
   **Volunteer Hours**, a 3-hour entry for that person on that shift now exists. It is
   **Submitted** and appears in the **Awaiting Approval** list view (or **Approved** if
   Hours require approval is off). You can also enter hours by hand there.
7. Choose **Dashboards**, open the **BarnCRM Volunteers** folder and open **Volunteers**. The
   hours from step 6 show under **Hours awaiting approval** with their days waiting, and the
   shift from step 4 shows under **Unfilled shifts, next 14 days** until it has three sign-ups.
8. Open **Approve Hours**. The entry is listed under **Submitted**. Tick it and click
   **Approve**: the message says one entry was approved, and the list is empty.
9. Change **Show** to **Approved**, tick the entry and click **Reopen**. It is back under
   **Submitted**. Tick it, click **Reject**, type "Wrong date" as the reason and confirm.
10. Open **BarnCRM Settings**, **Volunteers**, and read the three settings. Leave them as they are.

## Importing Volunteer Hours

To bring in hours kept in a spreadsheet, use the **Volunteer Hours** template on the **Super Importer** tab.
It is added when Volunteers is installed and appears only where Volunteers is. It loads one
Volunteer Hours record per row, using the Core import's **One Kind of Record** (see
[Importing](importing.md), section 9), so the preview, results, rejected rows download and undo
all work as they do for any import.

### The Columns

Use these headings in the first row of a CSV or Excel file. Order does not matter.

| Column | Required | What it does |
|---|---|---|
| Email | Yes | Finds the volunteer by email address (the Contact's **Email**, or **Email** on a person account). |
| Job | Yes | Finds the Volunteer Job by its exact name (capitals and surrounding spaces are ignored). |
| Date | Yes | The **Date Worked**, for example `2026-03-14`. |
| Hours | Yes | **Hours**, greater than zero, to two decimal places. |
| Notes | No | What the person did. |

There is no Status column, and a file cannot approve its own hours. While **Hours require
approval** is on in the Volunteers section of BarnCRM Settings (the default), every row starts **Submitted** and waits in
the **Awaiting Approval** list view for a coordinator; a template changed to name any other
status has those rows rejected. When it is off, rows are **Approved** at once, by the person who
runs the import, as for hours entered by hand. There is no Shift column, because shift names
repeat; the hours still count toward the job.

### Walkthrough

1. Make a file with the columns above, for example `volunteer@example.org, Food pantry,
   2026-03-14, 3, Sorted donations`. Every job named must already exist under **Volunteer
   Jobs**, and every email must belong to someone already in BarnCRM.
2. Open the **Import** tab, select **Volunteer Hours**, then **Next**, and upload the file.
3. Check that each column is matched to its field, then select **Preview**. Nothing is written.
4. Read the counts. A row whose email matches nobody, or whose job matches no job, is
   **rejected** and named in the table with the reason; select **Download Rejected Rows**, correct
   those rows in your spreadsheet and import them again. An email shared by several people is
   handled by the **Several matches** choice (**Reject the row** unless you change it).
5. Select **Import**. Open **Volunteer Hours** to see the new entries.

Approved hours are locked: the import only adds new entries and never changes an existing one,
so it cannot alter hours a coordinator has approved. Importing a file twice adds the hours
twice. To take back a wrong import, use **Undo** on its results (see [Importing](importing.md),
section 5). Undo removes only entries that are still **Submitted**, and only when the person
undoing holds the Volunteers Coordinator or Admin role; approved hours are never deleted, so
they are kept and listed in the import's journal. With **Require hours approval** off every
imported entry is Approved at once, so check the file before you import: taking one back means
a coordinator reopens it (back to Submitted) and then deletes it.

To import, a person needs the BarnCRM Admin role (for the **Super Importer** tab) and a Volunteers role
that enters hours (Team Member, Coordinator or Admin), since the load runs with that person's
own permissions.

## Moving From V4S

When Volunteers for Salesforce (V4S) is installed in the same org, the
[Migration Assistant](migration-assistant.md) offers the **V4S Jobs, Shifts and Hours** kit:
open the **Migration Assistant** tab, find **V4S Jobs, Shifts and Hours** and select **Start**.
It reads V4S in your org and never changes it. Your volunteers stay the same
Contact records, so nothing about the people is copied.

Run the four steps in order. Each one previews, loads, can be checked against the V4S count and
undone, like any import.

| Step | Reads from V4S | Makes in BarnCRM |
|---|---|---|
| Volunteer Jobs | Every Volunteer Job | A Volunteer Job with the same name and description; Location is the V4S street and city; Active is the opposite of V4S Inactive. |
| Volunteer Shifts | Every Volunteer Shift | A shift on the job the first step made. Start is the V4S start; End is the start plus the V4S Duration (one hour when blank); Volunteers Needed is the V4S Desired Number (1 when blank). A shift already started is Completed, any other is Open. |
| Sign-Ups | V4S hours that are not Completed and are on a shift | A sign-up of the same contact on the shift the second step made. Confirmed stays Confirmed; Web Sign Up and Prospect become Signed up; No-Show becomes No show; Canceled becomes Cancelled. Comments become Notes. |
| Completed Hours | V4S hours that are Completed | Hours of the same contact on the job and shift the kit made, with Date Worked from the V4S start date, Hours from Hours Worked and Notes from Comments. |

**Hours and approval.** A load cannot approve hours while **Hours require approval** is on (the
default), so completed V4S hours arrive **Submitted** and wait in **Approve Hours**. To bring
them in already approved, turn the setting off in the Volunteers section of BarnCRM Settings for
the Completed Hours step, then turn it back on.

**What can be rejected.** A V4S entry with no contact, completed hours of zero, or a second
sign-up of the same person on the same shift is rejected and listed with the reason, so you can
fix it in V4S and load the step again. Completed V4S hours do not also become Attended sign-ups,
so nothing is counted twice.

**Not moved.** V4S recurring schedules (Job Recurrence Schedules and Volunteer Recurrence
Schedules), the V4S site pages, and V4S settings. Set up [Recurring Shifts](#recurring-shifts)
and the [Public Sign-Up Page](#public-sign-up-page) in BarnCRM instead; the kit's checklist lists
what to switch off in V4S.

## Common Mistakes

**Importing hours twice.** Each row becomes a new entry whether or not an identical one exists.
Check **Volunteer Hours** before re-running a file, or undo the first import.

**Assigning the Volunteers sets by hand instead of a role.** It works, but the person keeps the
set when their role changes. Give the role and let the module give the set.

**Looking for someone else's hours as a Team Member.** Hours are private; a Coordinator sees them
all.

**A letter shows fewer hours than expected.** A letter counts only Approved hours in the period.
Approve the Submitted entries first, and check the From and To dates.
