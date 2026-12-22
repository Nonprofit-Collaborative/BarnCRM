# Events

## What It Does

The BarnCRM Events module runs your organization's events, from an evening talk or a
monthly class to a gala or a multi-day community conference. Each **event** has its dates, its
format (in person, virtual or hybrid), where it is held, its capacity and its registration
window. A repeating event, such as a class every month, is a **series**: **Repeat Event** adds
the next occurrences in one step, each its own event.

Events works on its own: it needs BarnCRM Core and nothing else, and it uses no
Campaign. BarnCRM never holds money: ticket prices are what you charge, paid outside BarnCRM, or,
with Core's **Payments** and **Take payment online** turned on, paid on your
own Stripe or PayPal checkout page and recorded on the registration (see Paid Registration).

## How to Turn It On

### Before You Install

- Events is offered in both editions (see [Module Manager](module-manager.md)).
- It needs BarnCRM Core and nothing else. Nothing here needs Volunteers, Fundraising, Grants or
  Programs.

### Installing

Install it from **BarnCRM Settings**, **Modules** (see [Module Manager](module-manager.md)). The install:

- gives the installing administrator the **Events Admin** permission set, and
- gives each BarnCRM role its Events set: **Events Admin** to BarnCRM Admin holders,
  **Events Staff** to the Team Member and Fundraising Staff roles, and **Events Read
  Only** to the Read Only role. Someone given a role later gets the set too (see
  [Access](access.md)).

A copy of the module deployed by hand (not installed) is finished from **Org Checkup** or the
**BarnCRM Settings**, **Modules** with **Finish Setup**, which runs the same steps.

### Roles

| Permission set | Can |
|---|---|
| Events Admin | Everything, including deleting an event (which deletes everything on it). |
| Events Staff | Create and change events and everything on them; never delete a whole event. |
| Events Read Only | Look at events and everything on them. |

Nothing is set up in Salesforce Setup.

## A Five-Minute Walkthrough

This walks one path: from an event to a registered, checked-in person. Do it as Maria, with the
sample data loaded.

1. Open the **BarnCRM Events** app. **Events Home** lists the upcoming events and the figures
   **Upcoming Events**, **Open for Registration** and **Registrations This Month**.
2. Click **New Event**. Enter a name, a **Start** and **End**, a **Capacity** of 2, and a
   **Registration Opens** and **Registration Closes** around today, and save. Set **Status** to
   Open.
3. Open the **Tickets** tab and click **New Ticket Type**. Enter `General` as the **Ticket Type
   Name**, a **Price** of 0 and save.
4. Open the **Registrations** tab and click **New Registration**. Type a first and last name for
   a person not in BarnCRM, and an email, then save. The page says `Registered 1, waitlisted 0.`
   and the line above the list reads `1 holding a seat, 0 waitlisted, 0 attended, 1 seats left.`
5. Register two more people the same way. With the capacity of 2 used up, the third is
   **Waitlisted**: the page says `Registered 0, waitlisted 1.`
6. Open the **Check-In** tab. The two people holding a seat are listed. Click **Check In** on
   one. The page says they are checked in and the count reads `1 of 2 checked in, 1 still to
   come.`
7. Click **Add Walk-In** for a person who is not on the list. They are added and checked in at
   once, and are not held to the capacity.
8. Open **Event Calendar** and find the event in the **Month** view.

For a fuller example, open **Harvest Community Conference** from the sample data and look at
its **Agenda**, **Speakers**, **Sponsors** and **Seating** tabs.

## The Events Page

Events has its own app, **BarnCRM Events** (**Events Home**, **Event Calendar**,
**Events**, **Event Speakers**, **Venues**, **Reports** and **Error Log**), shown to everyone
with an Events permission set (see [The Module Apps](barncrm-app.md#the-module-apps)). Every
org gets it, scratch and Developer Edition orgs included. An event opens on its own record
page from any app.

The **Events Home** tab lists the events still to come,
soonest first, with their dates, status, format and place; **Past** lists those that ended or
were cancelled, latest first. Each event's name opens it. **New Event** opens the new event form.
Above the lists, three figures open the Events list: **Upcoming Events** (not cancelled),
**Open for Registration** and **Registrations This Month** (not cancelled; shown only to someone
who can read registrations). Until the org has an event, the page opens on **Plan Your First
Event** for anyone who may create one, with **New Event**.

### Event Calendar

The **Event Calendar** tab, beside Events Home, shows events as a **Month**, a **Week** or a
**List**. The arrows move a step and **Today** comes back. **Status** and **Format** narrow what
is shown without reloading; **Show Sessions** adds each event's sessions (a session follows its
event's status and format filter) and is off until you turn it on, since a conference has many.
A multi-day event shows on every day it spans; a cancelled one is struck through. Click an entry
to open its record. In the **List** view each row has a download button that saves a calendar
file (`.ics`) for that event or session, to add to your own calendar. The file is made in your
browser: nothing is sent anywhere. Times are shown in your own time zone.

The calendar reads up to 500 events and 1,000 sessions for the days shown and says so when it
stopped; use the filters or the week view to narrow it. Everyone with an Events permission set
sees it, with the records their sets allow. It needs no setup.

### Repeat Event

From an event's row menu, **Repeat Event** asks how it repeats (**Every Week**, **Every Two
Weeks** or **Every Month**) and how many occurrences to add (1 to 52), and lists the new dates
before anything is saved. Each occurrence is a **Draft** copy of the event, as long as the event,
with its registration window moved by the same amount and its ticket types and tracks copied,
and its **Series** field names the first event of the series. A monthly event keeps its day of the month, or the last day of a shorter
month. After that each occurrence is changed on its own; nothing keeps them in step.

## The Event Page

An event's page has the event's highlights in the header, its tabs in the main column and its
related lists in the sidebar. The **Details** tab holds the event's fields:

| Field | What it is |
|---|---|
| Status | Draft while you plan it, Open once announced, Closed when registration ends, then Completed or Cancelled. |
| Format | In Person, Virtual or Hybrid. |
| Start, End | When it starts and ends. A multi-day event ends on a later day. End must be after Start. |
| Venue Name, Venue Address | Where it is held. |
| Online Link | Where to join a virtual or hybrid event. |
| Capacity | The most people it can take; empty for no limit. |
| Registration Opens, Registration Closes | When registration is taken; Closes must be after Opens. |
| Series | On a repeated occurrence, the first event of its series. |
| Appeal ID | Optional: the Fundraising appeal this event raises money for. See [The Event's Appeal](#the-events-appeal). |

### Event Features

Every event shows the **Details**, **Tickets**, **Registrations** and **Check-In** tabs. The
other tabs show only on an event that uses them: tick them in the **Event Features** section of
the event's details. A 20-person workshop leaves them all off; a conference ticks them all.

| Event feature | Shows the tab |
|---|---|
| Agenda | Agenda (tracks and sessions) |
| Speakers | Speakers |
| Call for Speakers | Applications |
| Seating | Seating |
| Badges | Badges |
| Sponsors | Sponsors (sponsors and partners) |

A new event starts with every feature off. Clearing a feature hides its tab only: the event's
sessions, speakers, tables or sponsors stay, and come back when the feature is ticked again.

### Tickets

The **Tickets** tab lists the event's **ticket types** and **promo codes**. **New Ticket Type**
and **New Promo Code** open a short form; each row's menu has **Edit** and **Delete**.

| Ticket type field | What it is |
|---|---|
| Ticket Type Name | What registrants see, such as General, Student or VIP. |
| Price | What you charge; 0 for a free ticket. Never below 0. How it is paid: see [Paid Registration](#paid-registration). |
| Quantity | How many may be sold; empty for no limit. At least 1 when set. |
| Sales Start, Sales End | When it is on sale; End after Start. Empty means the registration window. A registration form takes the ticket only between them (a form that names no ticket takes the first one on sale); staff on the Registrations tab can use it any time. |
| Active | Offered to registrants. Clear it to stop offering a ticket without deleting it. |
| Sort Order | Its place in the list, lowest first. |

When the quantities of the active ticket types add up to more than the event's capacity, the tab
warns you. It refuses nothing, since not every ticket sells.

| Promo code field | What it is |
|---|---|
| Code | What a registrant types. One per event, whatever its case: `EARLY` and `early` are the same code. Spaces around it are trimmed. Another event may use the same code. |
| Discount Type, Discount Value | A percent off (above 0, at most 100) or an amount off (above 0). A discount never takes a price below 0. |
| Ticket Type | The one ticket type it applies to; empty for all of the event's tickets. |
| Maximum Uses | How many registrations may use it; empty for no limit. |
| Valid From, Valid Until | When it works; Until after From. |
| Active | The code can be used. |

Each code shows **Active**, **Inactive**, **Scheduled** (its dates have not started) or
**Expired**. The one-per-event rule is an automation that always runs (**Promo Code: one per
event** on the **Automation Control** tab); it cannot be switched off.

**Repeat Event** copies the event's ticket types to each occurrence, their sales dates moved
with it; promo codes are not copied.

### Agenda

The **Agenda** tab is the **Agenda Builder**: a column for each **track** (in Sort Order), then
**No Track**, each with its sessions by time. **When** shows one day, **Unscheduled** (sessions
with no time yet) or all of them. **New Track** and **New Session** open a short form; a track's
menu has **Edit** and **Delete**, and deleting a track keeps its sessions, with no track.

| Session field | What it is |
|---|---|
| Session Title | What the session is called. |
| Track | Its track, one of this event's; empty for none. |
| Start, End | When it runs: both or neither, End after Start, inside the event's own dates. |
| Room | Where it runs, as text. |
| Session Type | Talk, Workshop, Panel, Keynote, Break or Other. |
| Status | Draft, Confirmed or Cancelled. |
| Capacity | The most people it takes; empty for the room's own limit. |

A session moves to another track three ways, and only its track changes:

- its menu: **Move to** and the track;
- dragging the handle beside its title onto another column (on a touch screen, press and hold
  first);
- the keyboard: focus the handle, press Space, use the arrow keys, press Space to drop or Escape
  to cancel. A screen reader announces each step.

Two sessions in the same room at overlapping times, or with a speaker in common, are flagged in
red on both cards. Nothing is refused, and cancelled sessions are left out. **Repeat Event**
copies tracks but not sessions.

### Speakers

The **Speakers** tab lists the event's **speakers**, each a Core person, with their headline,
status and the sessions they are in. Picking a person in **Add Speaker** adds them at once, named
after the person; their row menu has **Edit**, **Add to Session** and **Remove**. Removing a
speaker takes them out of their sessions first; the person stays in BarnCRM. The **Event
Speakers** tab in the app lists every speaker at every event.

| Speaker field | What it is |
|---|---|
| Speaker Name | The name shown on the agenda; the person's name unless you change it. |
| Person | The Core person who speaks. One speaker per person per event. |
| Headline | A line under their name, such as their job and organization. |
| Status | Invited (the default), Confirmed, Declined or Cancelled. |
| Bio | A longer introduction. |
| Travel Needs, AV Needs | What they need to get there and to present. |

**Add to Session** puts a speaker in one of this event's sessions as a **Speaker**, **Moderator**
or **Panelist**; the same speaker is in a session once. A speaker in two sessions at the same
time is flagged on the **Agenda**, never refused. One speaker per person and one place per
session are automations that always run (**Event Speaker: one per person** and **Session
Speaker: once per session** on the **Automation Control** tab).

### Call for Speakers

The **Applications** tab is the call for speakers. Each **speaker application** is one proposal:
a title, the **Applicant** (a Core person), an abstract and, if the applicant named one, a track.
**Add Application** adds one; applications that come in another way (a form) land in the same list. Proposals are listed with the best average score first.

| Application field | What it is |
|---|---|
| Proposal Title | The name of the proposed talk. |
| Applicant | The Core person who applied. Required when the application is added. |
| Status | Submitted (the default), In Review, Accepted, Declined or Withdrawn. |
| Reviews, Average Score | How many reviewers scored it and their average, worked out by BarnCRM. |
| Notice Sent, Notice Result | When the decision email went out, or why none did. |

A reviewer opens a proposal's menu and chooses **Score**: a score from 1 to 5 and an optional note.
Each reviewer has one score per proposal; scoring again replaces it. The first score moves a
Submitted proposal to In Review. Scores, with the reviewer's name and note, show under the
proposal.

**Accept** and **Decline** are in the menu of a proposal that is still Submitted or In Review.
Accept makes the applicant a speaker at the event (status **Invited**), or links the speaker they
already are; Decline makes none. A decided proposal cannot be scored or decided again from the tab;
change it with **Edit** if you need to.

**Notices.** Accepting or declining emails the applicant. BarnCRM ships two text email templates
in the folder **BarnCRM Events**, **BarnCRM: speaker proposal accepted** (`BarnCRM_Speaker_Accepted`)
and **BarnCRM: speaker proposal declined** (`BarnCRM_Speaker_Declined`), and they are the defaults.
Edit them in Setup, or write your own and open **BarnCRM Settings**, **Events**, and choose it
from the list of active templates. The applicant is the recipient and the application is the record the template
merges, so `{!Contact.FirstName}` and `{!Speaker_Application__c.Name}` work. A blank setting
reads as the shipped template. To send no email for an outcome, make its template inactive.
If a notice cannot go out, because the template is missing or inactive, the applicant has no email
address or the send failed, the decision is still saved and **Notice Result** on the application
says why.

**Presenters.** A session proposal can have up to 5 presenters besides the applicant: open a
proposal's menu and choose **Add Presenter**, pick the person and their role (Speaker, Moderator or
Panelist). The remove button beside a presenter takes them off. Accepting the proposal makes the applicant and every
presenter a speaker at the event.

**Assigning reviewers.** Select proposals with their checkboxes, choose **Assign Reviewers**, pick
a user and click **Assign to Selected**. They get the proposals to score; a reviewer already assigned or who has scored
is not added again. **My Assignments** narrows the list to what you still have to score. An
assignment that is not yet scored does not count in Reviews or the averages.

**Scoring criteria.** **Scoring Criteria** (Events Staff and Events Admin) sets up to 10 criteria
for the event, each with a label and a weight from 1 to 10, for example Relevance (weight 3),
Speaker Experience (weight 1). With criteria, **Score** asks for a score from 1 to 5 on each; the
review's **Weighted Score** is the scores averaged by their weights, and its Score is that rounded.
Without criteria a review is one score from 1 to 5. Proposals are ranked by
**Weighted Average**. Changing the criteria later leaves earlier reviews as they were scored.

**Scoring Matrix and Compare.** **Scoring Matrix** shows every proposal with its average on each
criterion, its weighted average, total and number of reviews. Select two to four proposals and
choose **Compare** to see them side by side: applicant, weighted average, each criterion's average
and the abstract.

**Blind review.** Turn on **Blind Review** on the event (Details tab) to hide applicants',
presenters' and reviewers' names on the Applications tab until a proposal is accepted or declined.
It keeps reviews fair; it is not a security setting, since the records themselves stay readable to
people with Events access.

### Sponsorship

The **Sponsors** tab runs the event's sponsorship. **Add Level** makes a tier, such as Gold, with an
**Amount**, its **Benefits** and a **Deliverables** list: one deliverable per line, the checklist a
new sponsor at that level starts with. A line that starts with Logo, Booth or Passes gets that type;
any other line is type Other.

To add a sponsor, optionally choose a **Level**, then pick the organization in **Add Sponsor**. The
organization is a Core account. The sponsor starts as **Prospect**, of **Type** Sponsorship, with the
level's amount as **Expected** and the level's checklist; an organization can sponsor an event once.
A sponsor's row menu has **Edit** (type, level, status, expected, received, contact, notes and the
linked record), **Add Deliverable** and **Remove** (which removes its checklist). The same record
holds a partner, a grant for the event or an in-kind gift: set its **Type** (Sponsorship, Partner,
Grant, In-Kind, Other). **Received** is what has come in so far; the Budget panel counts it. Each
checklist item has its own status: Pending, Requested, Received or Done; the **Deliverables** column
shows how many are done. The line above the table adds up the Expected amounts of **Committed** and
**Confirmed** sponsors.

| Sponsor status | Meaning |
|---|---|
| Prospect | Being asked; not counted in the total. |
| Committed | Agreed to give; counted. |
| Confirmed | The commitment is in hand; counted. |
| Declined | Said no; not counted. |

Sponsorship takes no payments: Expected is what the sponsor has agreed to give. To tie a sponsorship
to the money, paste the record identifier of the Fundraising gift or commitment, or the Grants award,
into **Linked Record** on the sponsor (**Edit**). When Fundraising or Grants is installed and you can
read that record, its name shows under the sponsor; otherwise nothing shows. Sponsorship needs
neither module. Removing a level leaves its sponsors with no level, keeping their amounts and
checklists.

### Registrations

The **Registrations** tab lists everyone registered for the event, newest booking first, with
their booking number, ticket, price and status, and a line counting who holds a seat, who waits
and who attended (with the seats left when the event has a capacity).

**New Registration** registers someone by hand. Pick them in **Existing Person**, or type their
first and last name, email and postal code: BarnCRM looks for them among your people (by email,
then last name and postal code, each with the first name, then your duplicate rules) and creates
them only when nobody matches, so registering never makes a duplicate. When two or more people
match, nothing is saved and you are asked to pick the person. **Add Guest** adds a row for each
person they bring; a guest is looked for in the registrant's household first and, when new, is
created in that household. Choose each person's ticket and type a promo code if they have one.

| Registration rule | What happens |
|---|---|
| Ticket | Must be one of the event's active ticket types. With none chosen, the first active one is used; an event with no ticket types registers people at no price. |
| Promo code | Must be this event's, active, inside its dates, for one of the chosen tickets and under its Maximum Uses (registrations that are not cancelled count). Its discount sets each attendee's price. |
| Seats | Registered, Attended and No-Show attendees hold a seat. With no seat left on the event's Capacity or the ticket's Quantity, a new attendee is **Waitlisted**. |
| Once per event | A person already registered (not cancelled) is left out and named in a message. |
| Amount Owed | The prices of the attendees holding a seat. Paid outside BarnCRM, or online with Paid Registration. |

Each attendee's menu changes their status: **Mark Attended**, **Mark No-Show**, **Mark
Registered**, **Move Off Waitlist** (only when a seat is free; nothing moves off the waitlist on
its own), **Cancel Attendee** and **Cancel Registration** (everyone on the booking). The
registration's status follows its attendees: Registered while anyone holds a seat, Waitlisted
while everyone waits, otherwise Cancelled.

Registrations hold personal data, so they are private: only people with an Events permission set
see them (Events Read Only reads them; Events Staff and Events Admin change them).

**With BarnCRM Form Builder.** Put a Forms form's record ID in the event's **Registration Form Key**.
Each submission of that form filled from the event registers the person Form Builder matched or created,
with source **Form**; a question with the key `ticketType` (a ticket type's name) and one with the
key `promoCode` choose the ticket and the code. A form registers people only while the event is
**Open**, after **Registration Opens**, before **Registration Closes** and before the event ends.
A submission that cannot be registered (outside those times, a ticket not on sale, a used-up
code, an unknown ticket)
is kept for review in Form Builder. Staff can still register anyone on the tab. Without Form Builder, register
people on the tab.

### Paid Registration

With **Payments** (a Core tool, see [Payments](payments.md)) turned on and set up with your own
Stripe or PayPal keys, an event can take payment for its tickets online. Turn on **Take payment
online** in the Events settings; it ships off.

- **From the public page.** A registration from the event's form that owes more than zero is
  saved as **Pending Payment** with **Payment Status** Unpaid. Its people are Registered, so their
  seats are held. Within a minute or two BarnCRM asks your processor for a secure checkout page,
  saves its address on the registration (**Payment Link**, Payment Status **Link Sent**) and emails
  it to the registrant with the **Payment link email template name** (`BarnCRM_Event_Payment_Link`,
  in the BarnCRM Events folder; keep `{!Event_Registration__c.Payment_Link__c}` in a template of
  your own). Promo codes are already applied to the amount.
- **From the Registrations tab.** **Send Payment Link** in a registration's menu emails a new link
  for any registration that owes money and is not paid. It works only for a registration the
  person can edit (Events Staff and Events Admin can edit every registration). A registration
  made by staff is not held for payment: it stays Registered and only records the payment. While
  any payment stands (**Amount Paid** above 0, as after a partial refund) no link is made, because
  a link always asks for the full amount owed; collect a difference another way.
- **From the portal.** A portal template can offer the action `Events.SendPaymentLink` on a
  person's own registrations; it emails their current link again (it makes no new one).

**More than one link.** A new link does not close the older one: the registrant can still pay any
link sent for the registration, and the payment counts. When they pay an older link, the
registration follows that payment (Payment Status **Paid**, **Payment Link** cleared) and the
**Error Log** has a warning naming the link it replaced. The unpaid newer link is later cancelled
by Payments, which never cancels the paid registration. If the registrant pays a second link after
the registration is paid, the registration stays as it is and the **Error Log** has a warning
naming that second payment: refund it in Stripe or PayPal (the refund changes nothing on the
registration).

If a checkout cannot be started (for example the processor refused the keys), Payment Status
reads **Failed** and the **Error Log** says why; fix the cause and use **Send Payment Link**.

| Payment Status | What happened | The registration |
|---|---|---|
| Paid | The processor confirmed the payment (up to 15 minutes later). **Amount Paid** is set. | Pending Payment becomes Registered. |
| Failed | The card was declined. The payer can try again on the same page. | Still waits. |
| Cancelled | The current link's checkout was abandoned (after two days) or expired. An older link's cancellation changes nothing. | A registration waiting for payment is cancelled and its seats freed. |
| Partly Refunded | Part of the payment was refunded in Stripe or PayPal. | Unchanged; Amount Paid is lowered. No new payment link can be sent. |
| Refunded | All of it was refunded. | Cancelled. |

BarnCRM issues no refunds and stores no card details: refund in your Stripe or PayPal dashboard
and the refund is recorded here. Cancelling a paid registration does not refund it. Payment Status,
Amount Paid, Payment Key and Payment Link are set only by BarnCRM. Org Checkup warns when **Take
payment online** is on and Payments is on but its processor is not connected; until it is ready,
form registrations are confirmed at once. While Payments is turned off, **Take payment online** is
hidden and counts as off: no warning, no payment links, registrations are confirmed at once.

### Public Event Page

An event can have a public page on your Salesforce Site, the same Site public forms use (see
[Form Builder](forms.md), Public Forms). Public pages need **BarnCRM Form Builder**: without it there is no
public page, the rest of Events works without it, and Org Checkup says so.

On the event's **Details** tab, in **Public Page**, choose what is published. Nothing is public
until you turn it on.

| Field | What it shows |
|---|---|
| Public Page | The page exists while the event is **Open** or **Closed** (never Draft, Completed or Cancelled): name, dates, format, venue, description, active tickets whose sales have not ended (price, description) and **Confirmed** sessions. |
| Show Speakers | Confirmed speakers' names, headlines and bios, and who speaks in each session. |
| Show Seats Left | Seats left for each ticket (the fewer of the event's Capacity and the ticket's Quantity), or that it is full and new registrations join the waitlist. |

Never shown: the online link (registrants get it from reminders), capacity itself, promo codes,
registrations, attendees, or speakers' email, travel and audiovisual needs.

**Addresses**, on your Site's address (for example `https://example.my.site.com`):

- one event: `<site address>/FormsPublic?record=<event record ID>`
- a list of Open public events that have not ended, soonest first (up to 50):
  `<site address>/FormsPublic?list=events`

**Registration.** While the event is **Open** and now is between **Registration Opens** and
**Registration Closes**, the page shows the form named in **Registration Form Key** (on the
Registration section of the Details tab). The form must be published and public in Form Builder;
otherwise the page says registration is not taken online. Answers get the public form checks
(hidden question, timing, hourly limit) and are processed by the scheduled public form processing
as for any public form, so people are matched, never duplicated, and seats, codes and the
waitlist apply exactly as on the Registrations tab.

**Paid tickets.** A ticket with a price shows the price and the **Payment note on public event pages**
setting (default "Pay at the door or by arrangement with us."); a free ticket shows Free. The
registration records the amount owed. With **Take payment online** on and Payments ready, the
note says instead that a secure payment link is emailed after registering (see Paid Registration).

**Off-platform sites.** Portal Builder or any other site can show the same pages, and post
registrations with the event's ID as `contextRecordId`, through the Form Builder API as its
integration user (see [Form Builder](forms.md), Integrations and Portals, for the addresses). Give
that user **Events Staff** too, so its registrations are written at once; otherwise they wait for
the scheduled processing.

### Dashboard and Event Templates

The top of the **Details** tab is the **Event Dashboard**: days to go, counts of ticket types,
tracks, sessions and speakers (with how many speakers are confirmed), and the setup steps still to
do (ticket types, sessions, speakers). It reads this event only.

An event with no ticket types, tracks or sessions also shows **Event Templates**, to anyone who
may add those records. A template is a ready-made plan. The **Community Conference** template is the "Dreamin" style event: an Admins,
a Developers and a Nonprofit track, a keynote, talks and workshops on two days, a lunch break each
day, four ticket types (Attendee, Student, Speaker, Sponsor) and a **Planning Timeline** (open the
call for speakers, sponsor outreach, recruiting volunteers, reminders, check-in), each step dated
back from the event's start.

Choosing a template only previews it. Nothing is added until you press **Apply Template**, and no
template is ever applied by itself. Sessions are placed from the event's start (day 1 is its first
day) as drafts; any that would fall outside the event's dates are left out and the preview says
how many. The apply is all or nothing, and an event that already has any ticket type, track or
session refuses it.

### Volunteers

When **BarnCRM Volunteers** is installed, the **Details** tab also shows a **Volunteers** section:
the event's volunteer jobs, each with its shifts and how many volunteers have signed up out of how
many are wanted. **New Job Name** with **Add Job** adds a job for this event; **Add Shift** on a
job opens a small form (**Starts**, **Ends**, **Volunteers Needed**, starting at the event's first
hour) and **Save** adds the shift. A shift outside the event's dates only warns, because setup the
day before and teardown the day after are ordinary.

The jobs and shifts are ordinary Volunteers records, so sign-up, reminders, nudges, hours and
totals work on them as on any other: open the job's name to manage it in Volunteers. The job
keeps the event's record ID in its **Event ID** field (text, not a link), and the section shows
nothing when Volunteers is not installed. Who may add jobs and shifts is decided by the Volunteers
permission sets (Coordinator, Staff, Admin), not the Events ones. Deleting an event leaves its
volunteer jobs in Volunteers, where their hours and history stay.

### Check-In

The **Check-In** tab is for the door. It lists everyone who holds a seat (Registered, Attended or
No-Show) with a count of who is in and who is still to come.

- **Search** by name, email or ticket; every word typed must match. A person with a **Badge
  Name** shows it, with their name beside it.
- **Check In** moves a person to Attended; **Undo Check-In** puts them back to Registered. This is
  the same status the Registrations menu sets, so the Registrations tab and the reports agree.
- **QR code.** The QR button beside a person draws their code in the browser, to show on a phone
  or print. The code holds only the attendee's record ID, and no outside service is called.
- **Scan with Camera** appears where the browser can read QR codes (Chrome and Edge on Android
  and desktop; not Safari or Firefox at the time of writing). It reads a code, checks that person
  in and stops. Everywhere else, type or paste the code into **Ticket code** and click **Check In
  by Code**. A code from another event is refused.
- **Add Walk-In** registers a person who is not on the list (matched to Core people like any
  registration, source Staff) and checks them in at once. A walk-in is not held to the event's
  capacity or waitlist, since the person is already at the door. No promo code or guests.

Checking in needs the Events Staff or Events Admin permission set; Events Read Only can look and
show a QR code.

### Seating

The **Seating** tab lays out a gala or any seated event. It holds **tables** and a **guest list**
of everyone Registered or Attended.

- **Add Table** takes a name, the seats (at least 1), an optional **Host** (a Core person) and an
  optional **Sponsor** (a sponsor of this event from the Sponsors tab, for a table the sponsor
  bought). **Edit** and **Remove** change a table; removing one leaves its guests registered with
  no table.
- **Seating a guest.** Choose a table in the guest's **Table** column. A **party** is the people
  on one registration; they move together while **Keep Party Together** is on. A table may hold
  more people than its seats: the chart turns yellow and a warning shows, but nothing is refused.
- **Suggest Seating** places the guests with no table: whole parties, largest first, at the first
  table with room for the whole party. It never fills a sponsor table and tells you how many guests
  did not fit.
- **Dietary Needs** and **Access Needs** (255 characters each) are saved when you leave the
  field, and show beside the guest's name on the chart.
- **Export Seating Chart** downloads a CSV (table, host, sponsor, seats, guest, organization,
  ticket, dietary and access needs; guests with no table last) made in the browser.

Editing needs the Events Staff or Events Admin permission set; Events Read Only can look and
export. Needs are personal data: they are on the attendee, which only people with an Events
permission set can see.

### Badges and Sign-In Sheets

The **Badges** tab prints what the door needs. Pages open in a new browser window and print from
the browser, so nothing is sent to an outside service and no PDF is made; allow pop-ups for
Salesforce if the browser blocks the window.

- **Print Badges** prints a badge for each person Registered or Attended who matches the
  **Search** and **Ticket Type** filters. Choose **Badge Size**: Large (4 x 3 in), Standard
  (4 x 2 in) or Compact (3.4 x 2.3 in). Switch **Show Organization** (the person's account),
  **Show Ticket Type** and **Show QR Code** on or off. The QR code is the same code the Check-In
  tab reads, so a scanned badge checks the person in.
- **Print Sign-In Sheet** prints a table of name, organization and ticket with a signature
  column and ten blank lines for people who were not registered. Choose **Whole Event** or one
  session; sessions have no attendance of their own, so a session sheet lists everyone
  registered for the event.

**Badge overrides.** An attendee's **Badge Name** (a preferred name), **Badge Title** (a job title
or pronouns) and **Badge Company** print instead of their name and account when set; the title
prints only when set. Set them from the attendee's menu on the Registrations tab (**Edit Badge**),
or on the attendee record. The sign-in sheet and Check-In use the same badge name and company.

In the browser's print dialog choose Letter paper and turn off headers and footers for the
cleanest badges. Events Read Only can print.

### Venues and Rooms

The **Venues** tab keeps each place you hold events once: its **Address**, **Capacity**, a **Map
Link** (a map or floor plan of the venue) and **Notes**. A venue's **Rooms** list holds
its rooms, each with a **Capacity**, a **Setup** (Theater, Classroom, Banquet, Boardroom,
Reception, U-Shape, Other) and **Where** (floor or wing, shown to attendees). The tab has All
Venues and My Venues list views.

Pick a **Venue** on the event (its Details) and, when you save, a blank **Venue Name** and **Venue
Address** are filled from it. Pick a **Room Record** on a session (**Agenda** tab, the session's
**Edit**): saving copies the room's name into the session's **Room**, and its capacity into a
blank **Capacity**, which room clash flags, the public page and badges read. A later change to a venue or room is not pushed to events already saved; edit those, or pick the
room again. Typing a room without a room record still works.

### Session and Speaker Details

Each session (**Agenda** tab, **Edit**) has a **Level** (All Levels, Beginner, Intermediate,
Advanced), a **Slides Link**, a **Recording Link** and **Sponsored By**, a sponsor of the same
event for a sponsored session. The session's format is its **Session Type**, which includes
Lightning Talk and Roundtable.

Each speaker (**Speakers** tab, **Edit**) has a **Headshot Link**, **LinkedIn** and **Website**,
and a checklist: **Agreement Signed**, **Slides Received** and **Dry Run Done**. The Speakers tab
shows how many of the three are done for each speaker.

### Budget and Funding

The **Budget** panel on the event's **Details** tab, under the dashboard, tracks the money:

- **Expenses** are the budget's lines. Each has an **Item**, a **Category** (Venue, Food and
  Beverage, Audio Visual, Speakers, Travel, Marketing, Printing, Staff, Technology, Other), a
  **Budgeted** amount, the **Actual** spent, a **Vendor**, a **Status** (Planned, Committed, Paid)
  and a **Due Date**. **Add Expense** adds one; a line's menu edits or removes it.
- **Funding** lists the event's sponsors and partners, the same records as the Sponsors tab, except
  any that **Declined**: each with its **Type** (Sponsorship, Partner, Grant, In-Kind, Other), its
  **Organization**, what is **Expected** and what is **Received**. **Add Funding** adds one (a
  partner's contribution or a grant for the event, say); a line's menu edits or removes it. A
  sponsorship is entered once, on either page, and counted once.
- The panel shows budgeted against actual for each category, funding expected against received,
  and **Net Cost**: actual spend less funding received and the registrations' amount paid (shown
  as **Paid online**: it counts only payments taken through Paid Registration, not money you
  collected outside BarnCRM; record that as a sponsor or partner's Received). Below
  it, **Budgeted Net Cost** uses budgeted spend and expected funding. The event dashboard shows Net
  Cost too.
- **Raised through the appeal**: when the event names a Fundraising appeal, the appeal's name and
  its **Total Raised**, linked to the appeal, so event staff and development staff read the same
  number. See [The Event's Appeal](#the-events-appeal).

Events Read Only see the panel; Events Staff and Admin add and change lines.

### The Event's Appeal

A gala or fundraising event is often an appeal in Fundraising too. To link them, open the appeal,
copy its record ID (the 18 characters after `/Appeal__c/` in the address bar), and paste it into
**Appeal ID** on the event's **Details** (**Edit**). The Budget panel then shows what the appeal has
raised. Gifts are recorded on the appeal in Fundraising; the event only reads the appeal's total.

The link is optional. Events never needs Fundraising: without it, or for someone who cannot read
appeals, or when the ID is not an appeal's, the panel says nothing about an appeal.

## Settings

As an admin, open the **Events** section of **BarnCRM Settings**. Each setting's own description
there explains it, and you choose **Save** to keep your changes (see
[Saving Your Changes](barncrm-settings.md#saving-your-changes)). The defaults, and when a change
takes effect:

| Setting | Default | Takes effect | More |
|---|---|---|---|
| Send event reminders | Off | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Days before an event to remind | 2 | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Reminder email template name | BarnCRM_Event_Reminder | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Email attendees after the event | Off | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Follow-up email template name | BarnCRM_Event_Follow_Up | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Survey follow-up template name | BarnCRM_Event_Survey | At the next 7:30 AM run | [Post-Event Survey](#post-event-survey) |
| Mark no-shows after each event | Off | At the next 7:30 AM run | [Reminders, Follow-Ups and No-Shows](#reminders-follow-ups-and-no-shows) |
| Speaker accepted email template name | BarnCRM_Speaker_Accepted (also when blank) | At the next decision | [Call for Speakers](#call-for-speakers) |
| Speaker declined email template name | BarnCRM_Speaker_Declined (also when blank) | At the next decision | [Call for Speakers](#call-for-speakers) |
| Payment note on public event pages | Pay at the door or by arrangement with us. | At once; shown while payment is not taken online | [Public Event Page](#public-event-page) |
| Take payment online | Off | At the next registration | [Paid Registration](#paid-registration) |
| Payment link email template name | BarnCRM_Event_Payment_Link | At the next link | [Paid Registration](#paid-registration) |

## Reminders, Follow-Ups and No-Shows

A step of [BarnCRM Nightly Jobs](nightly-jobs.md) named **Event reminders, follow-ups and
no-shows** runs each morning at 7:30 AM while Events and at least one of the three
settings are on. It has no switch of its own. All three settings ship off, because turning them
on emails real people. While **Take payment online** is on, the same morning run
also starts checkouts for any registration still Pending Payment and Unpaid, so one whose
checkout did not start at registration is picked up by the next morning.

**Templates.** Two text templates ship in the **BarnCRM Events** email folder:
`BarnCRM_Event_Reminder` and `BarnCRM_Event_Follow_Up`. Copy one in Setup, Classic Email
Templates, change the copy and choose it in the setting, from the list of active templates. The
person is the template's recipient (`{!Contact.FirstName}`) and the attendee its related record
(`{!Event_Attendee__c.Event_Name__c}`). A chosen template that is later deleted or made inactive
sends nothing and writes a Warning in the **Error Log**.

**One email each.** Each attendee is stamped (**Reminder Sent On** or **Follow-Up Sent On**)
before it is emailed and never emailed again for that step; a failed send clears the stamp so
the next morning tries again, and is listed in the **Error Log**. Clear the stamp to send it
again. People with no email or with Email Opt Out are skipped. The org's daily email limit
applies.

**No-Show.** A No-Show keeps its seat and its price on the registration; change it from the
attendee's menu when it is wrong.

## Post-Event Survey

An event can send the people who came a link to a short survey, with the answers kept against
each attendee and summarized on the event. It needs the BarnCRM **Form Builder** module: without Form Builder
the **Survey** section on the event's Details tab is not drawn, and follow-ups are the plain
thank-you.

1. In Form Builder, build the survey form and publish it, and turn on **Public** for it in its
   settings, so a person with no login can fill it in. Public forms need a Salesforce Site set up
   once (see the Form Builder guide). A survey form needs no question that finds or creates a person:
   the answers belong to the attendee whose link was used.
2. On the event's **Details** tab, in **Post-Event Survey**, choose the form in **Survey Form**
   and click **Save**. **No Survey** clears it. Only published public forms are listed.
3. Turn on **Email attendees after the event** in the Events settings.

When the 7:30 AM run sends the follow-up to each person marked **Attended** (within seven days
after the event), the email is the **Survey follow-up template name** (`BarnCRM_Event_Survey`, in the
BarnCRM Events email folder) instead of the plain follow-up, and it carries that person's own
link as `{!Event_Attendee__c.Survey_Link__c}`; keep that merge field in a template of your own.
An event without a survey, or an org whose Site cannot be found, sends the plain follow-up.
The link opens the form on your Site tied to that attendee, so each answer is stored with the
attendee and event. Answering again replaces the earlier answers. The link works for **Days a personal form link works** in the Form Builder settings (default 30), then shows a kind note that it has
expired (see the Form Builder guide, Personal Links Expire).

**Results.** The same section shows how many answered and the response rate (of those sent a
link), then one block per question in the form's order: numbers show the average, lowest and
highest; picklists and checkboxes show counts and percentages; other answers list the newest
twenty with the person's name. Every answer is also a **Survey Response** record you can report
on (attendee, submitted on, answers as JSON).

Answers are kept for as long as the attendee exists. Anyone holding the link can answer for
that attendee, so do not ask for anything sensitive.

## Summit Events

When the Summit Events package is installed, Events imports its registrations each
morning; without Summit nothing about it shows. A step of [BarnCRM Nightly Jobs](nightly-jobs.md)
named **Summit Events import** runs at 7:15 AM, before the reminders, and needs nothing set up.

| Summit | BarnCRM |
|---|---|
| Event instance | An event, named after the instance title (or the Summit event), Open or Completed by its dates, created the first time one of its registrations is imported. Its start and end keep the instance's times in your org's time zone (Setup, Company Information), whoever runs the import. Its **External Key** is `summit:` and the instance's ID. |
| Registration | A registration with source **Summit Events** and one attendee, Registered, Attended or No-Show as in Summit. Its **External Key** is `summit:` and the registration's ID. |
| Registrant | A Core person, found by Summit's contact or by BarnCRM's matching (email, then name and postal code, then your duplicate rules), created only when nobody matches. The person found is written back to the Summit registration's contact when it was blank. |

The first import takes every Summit registration; later ones take those changed in the last two
days. Started and Cancelled registrations are left out. A registration is imported once: later
changes in Summit are not copied, so change the attendee in BarnCRM. Registrations that cannot be
imported (for example two people match) are counted in a Warning in the **Error Log** and tried
again while they stay recently changed. Summit's own handling of people outside its contact field
is left alone.

## Common Mistakes

**`More than one person in BarnCRM matches. Pick the right person from your people instead.`** Two people share the email or name and postal code you typed, so nothing is saved. Choose the person in **Existing Person**.

**Someone you expected to seat is Waitlisted.** No seat is free on the event's **Capacity** or on the ticket's **Quantity**. Registered, Attended and No-Show attendees hold a seat. Free a seat, or raise the capacity, then use **Move Off Waitlist** on the attendee. Nothing moves off the waitlist on its own. `No seat is free on the event or on this ticket. Free a seat first, or leave them on the waitlist.` is the message when you try without a free seat.

**`The code ... cannot be used for this event now.`** or **`That code is not for the chosen tickets.`** or **`The code ... has been used as many times as it allows.`** A promo code must be this event's, active, inside its dates, for one of the chosen tickets and under its **Maximum Uses**. Check the code on the **Tickets** tab, or register without it.

**`Already registered, so left out:`** A person already registered for the event (not cancelled) is not added twice. Look for them on the Registrations tab.

**A registration form refuses the person.** A form registers people only while the event is Open, after **Registration Opens**, before **Registration Closes** and before the event ends. A ticket named by `ticketType` must be an active ticket on sale (`The ticket type ... is not on sale now, so a form cannot register people for it.`). The submission is kept for review in Form Builder; register the person on the **Registrations** tab.

**`No attendee on this event matches that code.`** The ticket code is from another event or is mistyped. Search by name instead.

**Reminders or follow-ups never go out.** All three email settings ship off, and a template name that matches no template sends nothing and writes a Warning in the **Error Log**. Turn on **Send event reminders** or **Email attendees after the event** in BarnCRM Settings, **Events**, and check the template name.

## Events at a Glance

In the **BarnCRM Console** app, a person or organization opens on Core's page. Events adds an
**Events at a Glance** card to that page's glance area. For a person:
**Next Event** and **Next Event Date** (the next event they are registered for) and **Attended
This Year**. For an organization: **Attended This Year by Its People** (attendees whose
**Primary Affiliation** is the organization) and **Events Sponsored This Year** (sponsor records
not declined). It reads the attendee and sponsor records themselves, so a report on them shows
the same. A record with nothing to show gets no card, and nor does anyone who cannot read
attendees. There is nothing to set up.

## Not Offered

Events sends no ticket email with the attendee's QR code: show it from the Check-In tab or print
it on a badge.
