# Sample Data

**Package:** BarnCRM Sample Data (optional, both editions)

## 1. What It Does

Sample data fills your org with a realistic demo dataset. Use it to see BarnCRM working
with real-looking names and addresses before you import your own list, to train a
new colleague, or to try a setting change (for example a household naming pattern) against
data that already has the variety your real list has. You can remove every sample record in
one action when you are done with it.

Sample data is never loaded for you. Installing or upgrading BarnCRM does not load it, the
Setup Assistant does not load it unless you choose to, and no scheduled job loads it. It
arrives only when someone with the **Manage BarnCRM Settings** permission selects **Load
sample data** (developers' scratch-org scripts load it too, in their own test orgs).

What loads, exactly:

| Records | How many | What is in them |
|---|---|---|
| Households | 200 | Shared surnames, different surnames, hyphenated names, single-person households, ten three-generation households, five with a deceased member, three with a custom name (each keeps the name it was given and still gets a formal and an informal greeting from its people, whether Households is on or off) |
| People | 440 | Heads, partners, children, a few with preferred names |
| Organizations | 25 | Local businesses, schools and a college, Rotary clubs, two foundations and a church |
| Connections | 60 | Parents, siblings, friends, colleagues and grandparents in different households, a few marked Former; the other side of each one is created by the connection rules, as it would be for a connection you enter |
| Affiliations | 80 | Board members, employees, volunteers and owners, one primary each, a quarter of them Former |
| Saved Find queries | 3 | **Sample: People in Rochester**, **Sample: People Born Before 1960** and **Sample: Organizations Backup**, saved under your name in [Find](find.md); the last is marked as a [Backup Set](backup-sets.md), so Data Manager's Backup Sets panel has one to run. They are private to you, as any saved query is |
| Seasonal addresses | 2 | Winter addresses (1 December to 31 March) for the Patel household in Naples, Florida and the Ortiz household in Tucson, Arizona ([Addresses](addresses.md)) |
| Interaction notes | 3 | Completed meetings logged on Maria Whitfield, Priya Nguyen and Susan Patel, as **Log an Interaction** records them ([Interaction notes](interaction-notes.md)) |

### With Fundraising Installed

With the **Fundraising** package installed, the same action also loads:

| Records | How many | What is in them |
|---|---|---|
| Funds | 8 | General Fund plus seven restricted funds, each with an accounting code. None of them is made your default fund. If your org has chosen its own default fund, the sample General Fund is not created and the gifts meant for it go to your fund, so you never have two general funds. The **Uncategorized** fund a new org starts with is not used this way: the sample General Fund is created beside it, and only sample gifts with no fund go to Uncategorized. Removing sample data deletes only funds, gifts and other records the set created; your own fund stays |
| Appeals | 7 | An Annual Fund with three appeals under it, a gala, an emergency appeal, a legacy circle, each with a goal and a cost |
| Gifts | About 700 | Three years of giving: checks, cards, ACH, cash, stock, grants and about twenty in-kind gifts, weighted the way a real list is (most under 500, a few above 10,000). The in-kind gifts carry no amount, as every in-kind gift does, so they are in the In-kind value total on their donor and in none of the cash totals ([In-kind gifts](in-kind-gifts.md)) |
| Gift allocations | About 750 | One fund for most gifts, two for the gifts a donor designated twice |
| Commitments | 24 | 14 monthly recurring gifts and 10 pledges, with the installments the schedule implies and the gifts that have paid them |
| Asks | 11 | Seven open asks across every default stage of the [Ask Pipeline](ask-pipeline.md) (one past its target date, one for an organization), one declined, one withdrawn, and two won as pledges |
| Soft credits | 30 entered by hand | Solicitors and influencers on the larger gifts, on top of the household member credits the automatic rule writes for every gift |
| Tributes | 24 | In memory of and in honour of, with a message, notified to somebody other than the person being remembered |
| Matching gifts | 3 | Three businesses (Founders Consulting Group, Evergreen Consulting Group and Founders Family Dental) each match one employee's gift, linked both ways with the employee credited as **Matched donor** ([Matching gifts](matching-gifts.md)) |
| Stock and gift sources | About 50 | Every stock gift names a symbol and its shares, and eight larger gifts came through a donor-advised fund or a family foundation ([Stock, planned and DAF gifts](stock-planned-and-daf-gifts.md)) |

The giving history is shaped so the reports have something to say: donors who have given in
each of the last three years, donors who lapsed more than eighteen months ago, donors whose
first gift arrived in the last few months, a few major donors, and about a fifth of
households who have never given. It also holds two refunded gifts and one written-off gift,
each recorded as a refund is recorded here (the original keeps its amount and takes the
reversed status, and a linked negative gift carries the money back out), and one monthly
donor whose last three installments are overdue.

Gift dates are counted back from the day you load the set, not fixed in the file. Load it
today or in two years and there are still gifts this year, last year and the year before.

No sample gift has a receipt number. Receipted gifts cannot be deleted, and everything here
has to stay removable.

### With Volunteers Installed

With the **Volunteers** package installed, the same action also loads, after Fundraising if it is
there:

| Records | How many | What is in them |
|---|---|---|
| Skills | 4 | First aid, Spanish, Forklift and Gardening, with the jobs that ask for them |
| Jobs | 3 | Food pantry sort, Front desk and Community garden, each with a description and a location |
| Shift schedule | 1 | **Saturday sorting**, every Saturday morning for the pantry. Like any schedule, it creates its shifts as far ahead as the **Weeks ahead to create shifts** setting says |
| Shifts | 16, plus the schedule's | A morning shift for each job in each of the last four weeks, marked Completed, and four upcoming shifts on the front desk and in the garden |
| Sign-Ups | 44 | Three people attended each past shift; two are booked on each upcoming shift, one Confirmed and one Signed up |
| Hours | 60 | One entry for each attendance and one garden entry for each of 24 sample people. The newest four wait for approval, the next two are Rejected with a reason, and the rest are Approved |
| Volunteer skills | 24 | One skill or interest on each of the 24 people |
| Requirements | 8 | Six completed background checks and two orientations in progress |
| Volunteer profiles | 24 | The same 24 people get a volunteer profile: 22 **Active** and two **Inactive**, each with a **Volunteer Since** date and the days and times they are free, so **Suggested Volunteers** on a shift and the unfilled shift nudges have people to name |

The hours get their statuses the way a coordinator gives them, so loading needs the **Manage
Volunteers** permission (Volunteers Admin includes it). Without it the hours keep the status
they were saved with: Submitted, or Approved when **Require hours approval** is off.

The set does not generate a letter, because a letter is a file. To see one, open any sample
volunteer with Approved hours and use the **Volunteer Letter** action with the shipped Hours
letter template ([Hour letters and certificates](volunteers.md#hour-letters-and-certificates)). Remove the file yourself afterwards: it is yours, not the
loader's.

### With Programs Installed

With the **Programs** package installed, the same action also loads, after Volunteers if it is
there:

| Records | How many | What is in them |
|---|---|---|
| Programs | 3 | **After-school tutoring** and **Food pantry**, both Active, and **Summer reading**, Completed, each with a target population and dates |
| Services | 5 | Tutoring hour and Homework club session; Grocery bag and Hot meal; Reading circle |
| Enrollments | 18 | Six in tutoring (four Enrolled, one Applied, one Withdrawn), eight Enrolled in the pantry and four Completed in summer reading, among 12 sample people |
| Service deliveries | 40 | A grocery bag a week for the last four weeks to each person in the pantry (one week missed, as an Unexcused Absence), and two tutoring sessions of two hours to each person Enrolled in tutoring |
| Cohorts | 2 | **Fall homework club**, Active, in tutoring, holding the four people Enrolled there, and **Summer reading circle**, Completed, holding the four who completed summer reading |
| Sessions | 3 | Homework club 1 and 2 (Held, in the last two weeks) and Homework club 3 (Scheduled, today), 4:00 PM to 5:30 PM |
| Session schedule | 1 | **Homework club twice a week**, active, for the Fall homework club: Tuesdays and Thursdays, 4:00 PM to 5:30 PM, from tomorrow for 60 days. Its sessions (Scheduled) appear within a minute of the load, up to the **Weeks ahead to create sessions** setting. |
| Attendance | 8 | Each cohort member at each Held session: Present, except one Excused Absence |
| Goals | 6 | "Read one grade level higher", In Progress, for each person Enrolled in tutoring (one with its review overdue, so it shows under **Reviews Due**); "Finish five books from the summer list", Achieved, in summer reading; "Apply for SNAP benefits", In Progress, in the food pantry. Each has a description and is assigned to you. |
| Goal steps | 12 | Two per goal, for example "Take the reading assessment" (Done) and "Read 20 minutes each school day" (In Progress) |

Removal takes the sample people's service deliveries and enrollments in the sample programs
(their goals and steps go with them), then the sample sessions, the session schedule and the
cohorts, then the sample programs and their services. A sample program one of your own people is enrolled
in, or has a service delivery in, stays with those records, and so does a sample program with
a sample enrollment that has a case note (whoever wrote it, even a note you cannot see). One
Warning in the [Error Log](error-log.md) names each kept record by kind, with the reason
Salesforce gave for refusing its delete: "Sample data removal kept some Programs sample
records, each with the reason Salesforce gave for refusing the delete: Programs (Food pantry:
...). Fix what the reason names (most often a record of your own that points at the sample
record), then remove sample data again." The same Warning covers any module whose sample set
ships as a data file (Programs, Logic Models, Grants and Events).

### With Logic Models Installed

With the **Logic Models** package installed, the same action also loads, after Programs, a
logic model for each of the Programs sample programs. It needs those programs: with Programs not
installed, nothing is loaded for Logic Models, so the sample never takes the organization's own
model.

| Records | How many | What is in them |
|---|---|---|
| Logic models | 2 | **After-school tutoring logic model** and **Food pantry logic model**, each for its sample program, with a description |
| Parts | 25 | Tutoring: 4 inputs, 3 activities, 3 outputs, short, intermediate and long term outcomes, and an impact. Pantry: the same columns with 10 parts |
| Arrows | 24 | Every part joined forward, each with its assumption |
| Assumption evidence | 8 | On five tutoring arrows and two pantry arrows, of every strength (Strong, Moderate, Limited and Challenges), some with a source link |
| Indicators | 11 | On outputs and outcomes, with a unit and a baseline; two where lower is better and two whose results are imported |
| Indicator periods | 31 | Three terms (tutoring) or quarters (pantry): targets and results for the two past ones, a target for the current one; one school year target for on-time promotion |

The tutoring model is complete, so **Things to Look At** shows the all-clear; the pantry model
has a long term outcome with no indicator yet, so it lists that one reminder. Removal deletes
the two sample models with their parts, arrows, evidence, indicators and periods; your own
models are never touched.

### With Grants Installed

With the **Grants** package installed, the same action also loads, after Programs if it is
there:

| Records | How many | What is in them |
|---|---|---|
| Grants | 3 | **Capacity Building Grant** (Prospect, deadline in 30 days), **Community Literacy Grant** (Applied) and **Youth Programs Award** (Awarded 35,000, with a one-year award period), to three of the sample organizations, owned by you |
| Grant requirements | 3 | On the Youth Programs Award: **Site visit** (Accepted, 10 days ago), **Quarter 1 financial report** (In Progress, due in 10 days) and **Interim narrative report** (Not Started, due in 75 days). With reminders on, the next morning's run reminds you about the financial report. |
| Grant payments | 2 | On the Youth Programs Award, which is **Restricted**: 17,500 at the award start (Received) and 17,500 six months later (Expected). |
| Restricted fund entries | 2 | On the same award: the first payment's **Received** entry (17,500) and **Spent** 6,000 on tutor stipends, so the **Restricted Balance** is 11,500. |
| Grant budget lines | 2 | On the same award: Tutor stipends (30,000 requested, 28,000 awarded), which the Spent entry is on, and Books and supplies (10,000 requested, 7,000 awarded). |

Removal deletes the sample grants with their requirements, payments and entries; your own grants are never touched. Nothing is loaded for
Grants when the core sample organizations are not there.

### With Event Management Installed

With the **Event Management** package installed, the same action also loads, after Grants if it
is there, for the sample people (and the sample organizations, for sponsors):

| Records | How many | What is in them |
|---|---|---|
| Events | 2 | **Harvest Community Conference** (Open, in progress: it started yesterday and ends tomorrow, capacity 150) and **Neighborhood Garden Night** (Open, in 14 days, capacity 40) |
| Conference setup | 1 set | 3 tracks (Programs, Operations, Technology), 8 sessions over the three days with rooms and one Draft, 3 speakers placed on 6 session slots, 3 ticket types (General, Student, Volunteer) and the promo code **EARLYBIRD** (20 percent off) |
| Registrations | 10 | 6 for the conference (one with a guest, two using EARLYBIRD) with 4 of the 7 attendees checked in (**Attended**), and 4 for the garden night, all **Registered**; amounts owed follow the ticket and code |
| Sponsorship | 3 levels, 3 sponsors, 4 deliverables | Gold, Silver and Supporter levels; three sample organizations as sponsors (Confirmed, Committed, Prospect) with their deliverables in different statuses |
| Speaker application | 1 with 2 reviews | **Small Teams, Big Data** (In Review, Technology track), scored 4 by you and 5 by another reviewer |
| Venue and rooms | 1 venue, 4 rooms | **Riverside Meeting Hall** with Main Hall, Room A, Room B and Dining Room; the conference is held there and every session is in one of its rooms |
| Seating | 2 tables | **Dinner Table 1** (hosted by Harper Garcia for the Gold sponsor) and **Dinner Table 2**, with five conference guests seated |
| Budget | 4 expenses, 2 funding lines | Hall rental, catering, sound and printing in different statuses (sound over budget), the Gold sponsorship received and a foundation grant half received |
| Feedback | 4 session ratings, 2 survey responses | Ratings on the Opening Keynote and Fundraising Without Burnout, and two post-event survey answers from checked-in attendees |
| Appointments and agenda | 2 appointments, 2 agenda picks | An **Ask the speaker** slot with Harper Garcia booked by Maria Whitfield and one still open, and two sessions on Maria's personal agenda |

Removal deletes the sample registrations first, then the sample events with everything under
them, then the sample venue with its rooms; your own events, venues and registrations are never touched. Nothing is loaded for Events when the
core sample people are not there.

## 2. How to Turn It On

Sample data comes with the optional **BarnCRM Sample Data** package, offered in both editions
and needing Core only (see [Installing](installing.md)). Install it in a sandbox, scratch org
or demo org; uninstall it when you no longer need sample records. The sample sets of the
other modules (Fundraising, Volunteers and the rest) ship in those modules and load through
this package.

The package gives the **Sample Data** tab (its **Sample Data** permission set) to everyone
with the **BarnCRM Admin** role, and to no other role. BarnCRM gives permission sets but never
takes one away, so a staff or read-only user who already holds **Sample Data** keeps the tab
until you remove it: in Setup, open the user, then **Permission Set Assignments**, and remove
**Sample Data**.

1. Open the **Sample Data** tab. **BarnCRM Settings**, **General**, **Sample Data** opens it
   too; type "sample" in the settings search box if you do not see it. The tab opens with the
   page header **Sample Data**. Placed on an App Page, the component shows it when you turn on
   its **Page Header** property; on Home and record pages it stays a plain card.
2. Read the warning, then select **Load Sample Data**.
3. Confirm in the dialog. Loading runs in the background; the card shows progress and
   updates automatically until it finishes. With Fundraising installed there are several
   thousand records to write, so allow a few minutes rather than one. The load runs as
   background batch jobs (Setup > Apex Jobs lists them as SampleDataStageBatch), one step
   at a time, so it finishes in any org, Developer Edition, trial and scratch orgs included.
   If a step stops on an error, the load stops there: the card shows what did load, the
   error is in the [Error Log](error-log.md), and **Remove Sample Data** clears it for
   another try.
4. With Fundraising installed: when it says **Loaded**, give the totals a few minutes. Giving
   totals (total giving, this year, largest gift, fund and appeal totals) are shipped in
   **Both** mode, so they are worked out in the background queue as the gifts are saved, and
   a bulk load like this one catches up within minutes. If a total is still empty after that,
   open **BarnCRM Settings > Rollups** and select **Recalculate**; the nightly run would also
   correct it tonight.

If you came here from the Setup Assistant, its **Sample data** step opens this tab when
the package is installed, and otherwise says how to get it. Loading sample data is entirely optional; skipping it does not block any
other step.

You need the **Manage BarnCRM Settings** permission to load or remove sample data.
Without it, the card is read only and tells you who to ask. With it, **Remove Sample Data**
removes the whole sample set, whoever loaded it and whoever owns each record, even when you are
not a System Administrator: it deletes only records marked as sample data (and the module
records that hang off them), never your own.

Sample data loads whichever way your org tracks household membership. In the simple way,
each sample person carries their household on their own record, and each sample household's
**Primary Contact** is its first person. In the flexible way (one
membership record per person, which every org with Person Accounts uses), each sample person
is joined to their household by a household member record, exactly as your own people are,
and the card says so before you load.

One difference to expect in an org that stores people as accounts: the sample people arrive
as contacts. BarnCRM never creates person accounts, so the sample set shows you
households of contacts. Everything else behaves as it will with your own data: the same
household records, names, greetings, member counts, and Members panel.

## 3. A Five-Minute Walkthrough (as Maria)

1. Open the **Sample Data** tab and select **Load Sample Data**.
   Confirm the dialog. Wait for the card to show **Loaded**, with counts for households,
   contacts, organizations, connections, affiliations, and, with Fundraising installed, gifts.
2. Open the **Households** tab. Use the list view search to find "Garcia" and open
   **The Garcia Family**.
3. On the household record, check the formal and informal greeting fields. They read
   naturally, for example "Mr. and Mrs." followed by the names, and a first-names-only
   informal greeting, because they were computed by the naming rules from the sample
   household's members. The load works out every sample household's name, greetings and
   member count as the people are added, even while **Households** is off, so the
   sample set always arrives fully named. Your own households are only kept up to date
   while Households is on.
4. Still on the Garcia household, look at the **Gifts** related list (Fundraising installed).
   The family has given in each of the last three years, which is what a renewing donor
   looks like in the retention report.
5. Still on **Households**, search for "Staff Household". This is the sample data's own
   staff family: Maria, David, Priya, Tom, Jen, and Sam appear here as contacts, so you
   can find a familiar name while you are learning the app.
6. With Fundraising installed, open the **Gifts** tab and sort by amount. Open the largest gift and look at its
   allocations: most gifts sit in one fund, some are split across two. Then filter the list
   view by **Status** equals Refunded to find the refunded gift, and open it: its own amount
   is unchanged and a linked negative gift reverses it, which is how a refund is recorded
   here and why the donor's total reads as zero for that gift rather than twice over.
7. With Fundraising installed, open the **Commitments** tab, sort by **Status**, and open an Active monthly commitment.
   Its installments are generated from the schedule and the ones a gift has paid are marked
   Paid. One monthly donor in the set has three installments marked Overdue: that is the
   lapsed recurring donor a fundraiser would want to call this week.
8. With Fundraising installed, open the **Giving Overview** dashboard. If the numbers are empty, go to **BarnCRM
   Settings > Rollups** and select **Recalculate**: the totals are worked out by the rollup
   run rather than as each gift is saved.
9. Return to the **Sample Data** tab and select **Remove Sample Data**.
   Confirm the dialog. The card shows **Removing** while it deletes the set in steps of
   about a hundred records, the same way it loaded, then returns to **Not loaded**. Every
   record the loader created is gone: households, contacts, organizations, connections, affiliations, the
   addresses BarnCRM kept for the sample people and households, and the
   gifts, allocations, soft credits, tributes, funds, appeals, commitments, installments and asks
   too, along with the household member records that joined people to households if your
   org uses the flexible way. With Volunteers installed, its jobs, skills, schedule, shifts,
  sign-ups, hours, volunteer skills and requirements go first: Approved sample hours are
  reopened, then deleted, because an Approved entry cannot be deleted as it is. Anything you
  entered yourself is untouched; where it hangs off a sample job, shift or skill, that sample
  record stays too, the rest of the set is still removed, and one Warning in the
  [Error Log](error-log.md) names each sample record kept and why (see Common mistakes below).
  While a kept sample record is left, the card shows **Loaded** rather than **Not loaded**, so
  **Remove Sample Data** stays offered for when you have dealt with them.

## 4. Common Mistakes

- **Loading sample data into a production org.** Sample data is meant for scratch orgs,
  sandboxes, and demos, never for the org your organization runs on day to day. The
  warning on the Sample Data card says so before you confirm; if you see real
  records in a report next to "Garcia Family" or "Staff Household," you loaded it by
  mistake. Remove it right away with **Remove Sample Data**, and audit any receipts,
  exports, or emails sent while it was present.
- **Trying to load twice.** Loading again while sample data is already present shows a
  message that it is already loaded. Remove it first if you want a fresh copy. While a
  load or a removal is still running, both **Load Sample Data** and **Remove Sample Data**
  are unavailable: removing halfway through would delete households the loader is still
  attaching people to.
- **Loading without the record type for organizations.** Sample organizations get the record
  type chosen in **Record type for organizations** (BarnCRM Settings, General). When your
  profile and permission sets do not give it to you, **Load Sample Data** refuses with a
  message naming it. Give it to yourself in Setup, or choose another one in that setting.
- **Installing a module after loading sample data.** A load brings in the sample data of the
  modules installed at the time, so a module installed afterwards (Fundraising or Volunteers, for
  example) has none, and **Load Sample Data** refuses with the message that sample data is
  already loaded. Select **Remove Sample Data**, wait for **Not loaded**, then **Load sample
  data** again: the new load includes every module installed now.
- **Assuming removal is instant.** Removal deletes several thousand records with Fundraising
  installed and takes a minute or two; wait for the card to confirm **Not loaded** before
  assuming it is done. If it stops part way, a notification says so and the Error Log says
  why; deal with what it names, then select **Remove Sample Data** again to finish it.
- **Reading an Error Log entry from a load or removal that stopped.** The entry names the step
  that stopped, and its technical detail says what failed (for example, a validation rule or
  a required field your org added that refused a sample record). Fix or relax what it names,
  then finish: after a stopped removal, select **Remove Sample Data** again; after a stopped
  load, remove what loaded, then load again.
- **Expecting the giving totals to appear straight away (with Fundraising).** The gifts are all there the
  moment the load finishes, but the totals on households, people, funds and appeals are
  worked out in the background queue, which catches up within minutes. If they are still
  empty after that, Recalculate from **BarnCRM Settings > Rollups**, or wait for tonight.
- **Reporting on sample gifts as if the dates were fixed (with Fundraising).** Gift dates are counted back
  from the day you loaded the set, so two orgs loaded on different days hold different
  dates. That is deliberate: it keeps "this year" full whenever you load.
- **Expecting sample person accounts in an org that stores people as accounts.** The sample people
  are contacts even where your own people are stored as accounts. That is a limit of the
  sample set, not of households: the households, memberships, names, greetings, and counts
  all work the same way they will with your own records.
- **Recording your own people on sample jobs, shifts or skills (with Volunteers).** Removal
  takes only the hours, sign-ups and volunteer skills of sample people. Hours you recorded for
  a real person on a sample job stay, and so does a sample shift a real person is signed up
  for or has hours on, with that sign-up, and that job. A real person given a sample skill
  keeps it, and so does a job of your own that asks for one, so that skill stays too. Removal
  keeps only those sample records and removes everything else, Core's and Fundraising's sample data
  included. The Error Log then holds one Warning naming each one kept and why, for example
  "Sample data removal kept the sample shift Front desk: 13 Oct 2026 because Rita Real has
  hours and a sign-up on it." Move those hours, sign-ups and skills to a job, shift or skill
  of your own (or delete them), then select **Remove Sample Data** again: the card still shows
  **Loaded** while a kept sample record is left, and the second removal takes what is no longer
  in use. When more than 200 of your own records of one kind (sign-ups, hours, volunteer skills
  or job skills) point at sample data, the Warning may not name every kept record; nothing of
  yours is deleted either way, and running the removal again after you move them logs a new
  Warning naming whatever is still kept.
- **Removing sample data loaded by someone else.** The three sample Find queries belong to the
  person who loaded the set and are private to them, as any saved query is. When another admin
  removes the set, those three stay; the person who loaded it can delete them in **Find**, or
  select **Remove Sample Data** again.
- **Not having the permission.** If the **Load Sample Data** button does not appear, you
  are missing **Manage BarnCRM Settings**. Ask an administrator to grant it from the
  **Access** page, not from Setup. If the **Sample Data** tab itself is missing, you do not
  have the **BarnCRM Admin** role, which is the only role the tab comes with.

## Reference

| What you see | Underlying field or object |
|---|---|
| Sample Data checkbox on households, contacts, and organizations | `Sample_Data__c` on Account and Contact |
| Sample Data checkbox on connections and affiliations | `Sample_Data__c` on `Relationship__c` and `Affiliation__c` |
| Sample Data checkbox on gifts, funds, appeals, commitments and asks (with Fundraising) | `Sample_Data__c` on `Gift__c`, `Fund__c`, `Appeal__c`, `Commitment__c` and `Ask__c` |
| Sample Data checkbox on saved Find queries | `Sample_Data__c` on `Saved_Query__c`; the seasonal addresses are found through their sample household, and the interaction notes go with the sample people they are logged on |
| Sample Data checkbox on event venues (with Event Management) | `Sample_Data__c` on `Event_Venue__c`; its rooms go with it |
| Sample Data checkbox on volunteer jobs and skills (with Volunteers) | `Sample_Data__c` on `Volunteer_Job__c` and `Skill__c`; shifts, schedules, sign-ups and hours are found through their job |
| The key that ties a sample gift to the person who gave it | `Sample_Data_Key__c` on Account and Contact |
| Addresses BarnCRM made for sample people and households | `Address__c`, found through the sample owner (no checkbox of their own) and removed before it; addresses on records you entered stay |
| The join between a sample person and their household, flexible mode only | `Household_Member__c`, removed with the household it belongs to |
| Allocations, soft credits and tributes on a sample gift | Details of the gift, removed with it; they carry no checkbox of their own |
| Installments on a sample commitment | Details of the commitment, removed with it |
| Sample Data settings entry | `Setting_Definition__mdt` record `Sample_Data` |
