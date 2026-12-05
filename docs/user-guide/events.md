# Events

The **Events Home**, **Event Calendar** and **Events** tabs are
where you plan your organization's events. They are in the **BarnCRM Events** app (open it from
the App Launcher; it also has **Event Speakers**, **Venues** and **Reports**). You need the Events
Staff or Events Admin permission set to create and change events; with Events Read Only you can
look at them.

## Find an Event

Open the **Events Home** tab. **Upcoming** lists the events still to come, soonest first;
**Past** lists those that ended or were cancelled. Click an event's name to open it. The
**Events** tab has list views of every event. Above the lists, **Upcoming Events**, **Open for
Registration** and **Registrations This Month** are figures you click to open the Events list.
Before your organization's first event, the page opens with **Plan Your First Event** and a
**New Event** button.

## See Events on the Calendar

1. Open the **Event Calendar** tab. Choose **Month**, **Week** or **List**; use the arrows and
   **Today** to move.
2. Narrow it with **Status** and **Format**. Turn on **Show Sessions** to see each event's
   sessions as well.
3. Click an entry to open it.
4. To put an event or session in your own calendar, choose **List** and click its download
   button, then open the `.ics` file that downloads.

## Create an Event

1. On **Events Home**, click **New Event**.
2. Give it a name, a **Start** and an **End**. For a conference over several days, set the End on
   its last day.
3. Choose its **Format** (In Person, Virtual or Hybrid) and fill in the venue or the online link.
4. Leave **Status** at **Draft** while you plan it, and change it to **Open** when you announce it.
5. Save.

## Repeat an Event

For a class or meeting that happens again and again:

1. On **Events Home**, open the event's row menu and choose **Repeat Event**.
2. Choose **Every Week**, **Every Two Weeks** or **Every Month**, and how many occurrences to add.
3. Check the dates under **Preview**, then click **Repeat Event**.

Each new date is a draft copy of the event, with its ticket types and tracks. Change each one on its own;
open the first event to see them all under **Occurrences**.

## Set Up Tickets

1. Open the event and click the **Tickets** tab.
2. Click **New Ticket Type**. Give it a name, such as `General`, and a **Price** (0 for free).
   Set a **Quantity** to limit how many are sold, or leave it empty. Save.
3. For a discount, click **New Promo Code**. Type the code, choose **Percent** or **Amount** and
   the **Discount Value**. To limit it to one ticket, choose the **Ticket Type**. Save.

To change or remove a ticket or code, use its row menu. BarnCRM records prices only; payments
are taken outside BarnCRM.

## Build the Agenda

1. Open the event and click the **Agenda** tab.
2. Click **New Track** for each strand, such as `Admins` and `Developers`. Sessions for everyone,
   such as a keynote, can stay in **No Track**.
3. Click **New Session**. Give it a title, a track, a **Start** and **End** inside the event's
   dates, and a **Room**. Save.
4. To move a session to another track, choose **Move to** in its menu, or drag it by its handle.
   With a keyboard, focus the handle, press Space, use the arrow keys and press Space again.
5. A red note on a session means another session uses the same room, or the same speaker, at
   the same time. Change one of them, or leave it if that is what you meant.

Use **When** to look at one day at a time, or at the sessions with no time yet.

## Read the Event Dashboard

The top of an event's **Details** tab shows how many days are left, how many ticket types, tracks,
sessions and speakers the event has, and which setup steps are still to do. An event with nothing
set up yet also offers **Event Templates**: choose **Community Conference** to preview its tracks,
tickets, sessions and planning dates, then click **Apply Template** to add them as drafts you can
change. Nothing is added until you click it.

## Offer Appointments with Hosts

1. Open the event and click the **Appointments** tab.
2. Under **Add Slots for a Host**, pick the **Host**, the **Day**, the time window (**From** and
   **To**) and the **Minutes per Slot**. The line below says how many slots it will add.
3. Click **Add Slots**. The slots appear under the host, each **Open**.
4. To book someone, open the slot's menu, choose **Book a Person** and pick them. A person cannot
   be booked into two slots that overlap.
5. Afterwards use the menu to mark the slot **Completed** or **No-Show**, **Release the Slot** to
   free it, or **Cancel Slot**.

A red note means two of one host's slots overlap. Change one, or leave it if that is intended.

## Plan Volunteers

If your organization uses Volunteers, the **Details** tab of an event has a **Volunteers**
section. Type a job name, such as `Registration Desk`, and click **Add Job**. Then click **Add
Shift** on the job, set when it starts and ends and how many volunteers you need, and click
**Save**. Each shift shows how many have signed up. Open the job's name to manage sign-ups and
hours in Volunteers. You need the Volunteers permission to add jobs and shifts.

## Add Speakers

1. Open the event and click the **Speakers** tab.
2. In **Add Speaker**, pick the person. They are added at once, as **Invited**, under their own
   name.
3. From their row menu choose **Edit** to add a headline, a bio, travel and A/V needs, or to set
   their status to **Confirmed**.
4. Choose **Add to Session**, pick the session and their role (Speaker, Moderator or Panelist),
   and click **Save**. The **x** beside a session takes them out of it.
5. **Remove** takes a speaker off the event and out of their sessions; the person stays in
   BarnCRM.

## Manage Sponsors

1. Open the event and click the **Sponsors** tab. **Add Level** makes a tier (Gold, Silver) with
   its amount, benefits and a deliverables list, one per line.
2. Choose a **Level** in the list above **Add Sponsor**, then pick the sponsoring organization. It
   is added as **Prospect**, with the level's amount and checklist.
3. In the checklist under a sponsor, change each item's status (Pending, Requested, Received,
   Done) as the logo, booth and passes come together. **Add Deliverable** in the sponsor's menu
   adds another item.
4. From the sponsor's menu, **Edit** sets the status to **Committed** or **Confirmed**, the amount
   and the contact. The total above the table adds up Committed and Confirmed amounts.

## Review Speaker Applications

1. Open the event and click the **Applications** tab. **Add Application** adds a proposal: its
   title, the applicant and the abstract.
2. From a proposal's menu choose **Score**, pick 1 to 5, add a note if you like and click **Save**.
   You have one score per proposal; scoring again replaces yours. The list shows the best average
   first.
3. Choose **Accept** to make the applicant a speaker (as **Invited**) or **Decline**, and confirm.
   If your admin chose email templates, the applicant gets the notice. If not, or if they have no
   email address, a message tells you, and the application shows why. Accepting also makes each
   of the proposal's presenters a speaker.

**Presenters, reviewers and criteria.** **Add Presenter** in a proposal's menu adds a co-speaker,
moderator or panelist (up to 5). To share out the reviewing, tick proposals and choose **Assign
Reviewers**; **My Assignments** shows what you still have to score. When the event has **Scoring
Criteria** (set from the same tab), **Score** asks for 1 to 5 on each criterion and works out the
weighted score for you. **Scoring Matrix** shows every proposal's average per criterion, and
**Compare** puts two to four ticked proposals side by side. With **Blind Review** on the event,
names stay hidden on this tab until a proposal is decided.

## Register People

1. Open the event and click the **Registrations** tab, then **New Registration**.
2. Pick the person in **Existing Person**, or type their name, email and postal code. BarnCRM
   finds them among your people before creating anyone; if several people match, pick the right
   one instead.
3. Choose their ticket and type a promo code if they have one.
4. **Add Guest** for each person they bring. A guest already in their household is found there;
   a new guest joins it.
5. Click **Register**. Anyone already registered is left out and named. When the event or the
   ticket is full, people go on the waitlist.

From an attendee's menu, **Mark Attended** or **Mark No-Show** after the event, **Move Off
Waitlist** when a seat frees up, **Cancel Attendee** for one person or **Cancel Registration** for
the whole booking.

When your admin has turned them on, BarnCRM emails each registered person a reminder a few days
before the event and each person you marked **Attended** a follow-up after it, and marks anyone
still **Registered** as **No-Show** once the event is over. An attendee's **Reminder Sent On** and
**Follow-Up Sent On** show when each went; clear one to send it again.

If your organization uses Summit Events, its registrations appear here each morning with source
**Summit Events**; change an imported attendee in BarnCRM.

**Online payment.** When your admin takes payment online, a registration from the event's page
that owes money shows **Pending Payment** until the person pays on the secure Stripe or PayPal page
emailed to them; it then shows **Registered** and its **Payment Status** shows **Paid**. A booking
whose payment is abandoned is cancelled after two days. **Send Payment Link** in a registration's
menu emails a link to anyone who still owes; if the person pays an earlier link instead, that
payment counts and the booking stays **Registered**. Refunds are made in Stripe or PayPal by your
admin and show here on their own.

**Badge details.** **Edit Badge** in an attendee's menu sets the name, title and company printed
on their badge, when they differ from their record.

## Send a Survey After an Event

If your organization uses BarnCRM Forms, the event's **Details** tab has a **Post-Event Survey**
section.

1. Choose the form in **Survey Form** and click **Save**. Ask an admin if no form is listed:
   the form must be published and public.
2. After the event, people marked **Attended** get the survey link in their follow-up email
   (the admin turns on follow-ups). The link is personal and works for 30 days unless your admin
   set another number.
3. Come back to the same section to see how many answered and a summary of each question.

## Publish an Event Page

When your organization uses BarnCRM Forms and a Salesforce Site, an event can have a public page
where people read about it and register.

1. Open the event and, on **Details**, edit the **Public Page** section.
2. Tick **Public Page**. Tick **Show Speakers** to name confirmed speakers with their headline and
   bio, and **Show Seats Left** to show how many seats each ticket has left.
3. To take registrations on the page, enter your public registration form's record ID in
   **Registration Form Key** and set the event to **Open**.
4. Share the page's address from your admin: your Site address followed by
   `/FormsPublic?record=` and the event's record ID.

The page shows only confirmed sessions and speakers and active tickets; tickets with a price show
the price and a note on how to pay (or, when your admin takes payment online, that a payment link
is emailed). People who register through the page appear on **Registrations** with source
**Form**, usually within 15 minutes.

## Collect Session Ratings

If your organization uses BarnCRM Forms, people can rate each session from 1 to 5 by scanning a
QR code.

1. Open the event and click the **Agenda** tab, then **Session Ratings**. Choose the rating form
   your admin set up and click **Save**.
2. Click **Print Rating Codes** and put each session's code by its door (one code per half
   page).
3. Each session card shows its average rating and how many rated it. The **Speakers** tab shows
   each speaker's average.

## Check People In

1. Open the event and click the **Check-In** tab. The line at the top shows how many are in.
2. Find the person: type part of their name, email or ticket in **Search**, then click **Check
   In**. **Undo Check-In** takes it back.
3. With a ticket's QR code: click **Scan with Camera** and hold the code to the camera (if you
   do not see the button, your browser cannot scan, as with iPhone Safari and Firefox; type the code into **Ticket code** and click
   **Check In by Code** instead). Pressing Enter in **Ticket code** checks the person in too, so
   a handheld barcode scanner that types the code and Enter works without clicking.
4. To give someone their QR code, click the QR button beside their name and show or print it.
5. Someone arrives who is not on the list: **Add Walk-In**, type their name (and email if you
   have it), choose a ticket and click **Add and Check In**. Walk-ins can take the event past its
   capacity.

## Seat Guests at Tables

1. Open the event and click the **Seating** tab.
2. Click **Add Table**, name it, give its seats, and choose a host or a sponsor if it has one.
3. In the guest list, choose a **Table** for each guest. People who registered together move
   together; clear **Keep Party Together** to seat one person alone. **Suggest Seating** seats
   everyone who has no table.
4. If a table holds more people than its seats, it turns yellow and a message says so. You can
   keep it or move someone.
5. Type any dietary or access needs in the guest's row.
6. Click **Export Seating Chart** to download a file for the caterer or venue.

## Print Badges and Sign-In Sheets

1. Open the event and click the **Badges** tab.
2. For badges: narrow the list with **Search** or **Ticket Type** if you only need some, choose a
   **Badge Size**, and choose whether to show the organization, the ticket type and a QR code.
   A person's badge name, title and company (set with **Edit Badge** on the Registrations tab)
   print instead of their own name and organization.
3. Click **Print Badges**. A new window opens with the print dialog; print on Letter paper.
   (If nothing opens, allow pop-ups for this site.)
4. For a sign-in sheet: choose **Whole Event** or a session under **Sheet For** and click **Print
   Sign-In Sheet**. People sign in the last column; the blank lines at the bottom are for people
   who were not registered.

## Keep Venues and Rooms

1. Open the **Venues** tab and click **New**: name, address, capacity, a map link and notes.
2. On the venue, add its rooms in the **Rooms** list, each with capacity, setup and where it is.
3. On an event, pick the **Venue**: a blank venue name and address fill in when you save.
4. On the **Agenda** tab, a session's **Edit** has **Room Record**: pick a room and save. The
   session's room and, if blank, its capacity come from the room.

## Add Session and Speaker Details

- A session's **Edit** on the **Agenda** tab also has **Level**, **Slides Link**, **Recording
  Link** and **Sponsored By**.
- A speaker's **Edit** on the **Speakers** tab has **Headshot Link**, **LinkedIn**, **Website**
  and the checklist **Agreement Signed**, **Slides Received** and **Dry Run Done**. The speaker's
  row shows how many of the three are done.

## Track the Budget

1. Open the event. On the **Details** tab, the **Budget** panel is under the dashboard.
2. **Add Expense** for each line: item, category, budgeted amount, vendor, status and due date.
   Fill in **Actual** as bills come in.
3. **Add Funding** for money from sponsors and partners: source, type, expected and received.
   Record a sponsor's payment here (type Sponsorship) when it arrives.
4. The panel compares budgeted and actual by category and shows **Net Cost**: actual spend less
   funding received and registration payments. The dashboard shows it too.

## Post Announcements

On the event, in the **Announcements** list, click **New**: a title, the message and when to
publish it. The attendee app shows it from then on.

## Download Sponsor Leads

On the **Sponsors** tab, a sponsor's menu has **Download Leads**: a CSV of the attendees the
sponsor's staff scanned who chose to share their details.
