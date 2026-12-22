# Form Builder

## What It Does

The BarnCRM Form Builder module lets you build **forms** in BarnCRM: questions in **steps**, with
**conditions** that show a step or a question only when an earlier answer calls for it. When
someone fills a form in, BarnCRM checks the answers, keeps them as a **form submission**, and
writes them into your records: it **matches** the person (and, if the form asks, their
organization) to someone already in BarnCRM, adds them only when nobody matches, and adds any
**related record** the form writes, such as an affiliation between the two.

Staff fill forms in inside BarnCRM, for example while on the phone with someone or from a paper
sign-up sheet. A form can also be made **public**: anyone with its link fills it in on a
Salesforce Site, with no login (see [Public Forms](#public-forms)). A form can take files, and
a public form can let people save and finish later (see
[Files and Save for Later](#files-and-save-for-later)).

Other BarnCRM modules can attach a form to their own records (for example, an event's
registration form in the Events module). The form is then filled in from that record
and the module receives each submission. A module that does this says so on its own page.

## How to Turn It On

### Before You Install

- Form Builder is offered in **both editions** (see [Module Manager](module-manager.md)).
- It needs BarnCRM Core and nothing else.

### Installing

Install it from **BarnCRM Settings**, **Modules** (see [Module Manager](module-manager.md)). Form Builder ships in the
BarnCRM Forms and Portals package, which also holds Portal Builder ([Portal Builder](portal-builder.md));
each is turned on and off on its own row. When the install finishes, BarnCRM gives you, the person who installed it, the **Form Builder Admin** permission set,
and gives everyone who already has a BarnCRM role their Form Builder permission set (see below).

Form Builder has no app of its own. Its **Forms** and **Form Submissions** tabs are in the **BarnCRM
Console** app, after **Data Manager**, and its **Form Builder Home** and **Forms** tabs are in **BarnCRM
Admin Console**, before **Error Log**. A source install puts them there itself; after a package install, add them once in
App Manager (see [The BarnCRM Apps](barncrm-app.md#a-modules-pages-in-the-barncrm-apps)). The Form Builder
permission sets show BarnCRM Console, and Form Builder Admin also BarnCRM Admin Console. A form or submission opens on its own
record page from any app.

### Form Builder Home

**Form Builder Home** is the app's first tab and follows the Module Home layout (see [Module
Homes](barncrm-app.md#module-homes)). It shows:

- **Published Forms**, **Submissions, Last 30 Days** and **Need Review** (submissions that need
  review or failed to process) as figures; each opens its list.
- **Recently Changed Forms**: the five forms changed last, with status and date.
- **Newest Submissions**: the ten newest, with their form, status and date.
- **New Form** at the top right, for anyone who may create forms.

Before the first form it shows **Build Your First Form** in place of the figures and lists.
Everyone with a Form Builder permission set sees the tab; each person sees counts and rows for the
forms and submissions they may read. It stores nothing and has no settings.

Each form is set up on its own record. BarnCRM Settings has a **Forms** section with
**Open Forms**, which opens the Forms tab, and two org-wide settings for public forms:

| Setting | Default | What it does |
|---|---|---|
| Save-for-later emails per hour | 200 | The most save-for-later links your public forms email in an hour, all forms together (1 to 5,000). See [Files and Save for Later](#files-and-save-for-later). |
| Days a personal form link works | 30 | How long a link that opens a person's own record works (14 to 365). See [Personal Links Expire](#personal-links-expire). |

Form Builder has no nightly job. Public forms add their own checks to **Org Checkup** and a
processing job you schedule from there (see [Public Forms](#public-forms)).

### Roles and Permission Sets

You never assign the Form Builder permission sets by hand. Give people their BarnCRM role on the
[Access](access.md) page, and the module gives each role its set:

| BarnCRM role | Form Builder set they get | What they can do |
|---|---|---|
| Admin (anyone holding BarnCRM Admin) | Form Builder Admin | Everything: build, publish and delete forms (a form with submissions too, through Manage Form Builder), fill them in, work submissions |
| Team Member, Fundraising Staff (Fundraising) | Form Builder Staff | Fill in published forms and work their submissions, including Process Again; never builds or deletes a form |
| Read Only | Form Builder Read Only | Look at forms and submissions |

Filling in a form writes the person, organization and related records **as the person filling
it in**: they need access to those records and fields through their other BarnCRM sets.

## A Five-Minute Walkthrough

Do this as Maria, with the sample data loaded.

1. Open the **Forms** tab in the **BarnCRM Console** app and open **Volunteer Sign-Up**. Select
   its **Fill In** tab.
2. Answer **First Name**, **Last Name** and **Email** with a person who is not in BarnCRM yet,
   and enter **Your age** as 15. The **Parent or Guardian** step appears. Enter a name and
   phone, then answer **Where would you like to help?** and tick **I agree to be contacted about
   volunteer shifts**, and send the form. The page says `Thank you. The answers are saved and written to BarnCRM.`
3. Open the **Form Submissions** tab. The newest submission is **Processed**, with **Source**
   Staff, and its **Person** is the person you just added.
4. Fill the form in again with the same email and an age of 30. The **Parent or Guardian** step
   is skipped. The submission is Processed and its **Person** is the same person: BarnCRM
   matched them, and filled in only the blank fields.
5. Go back to **Forms** and select **New**. Name the form, add a question written to **Last
   Name** and one written to **Email**, and select **Preview**. The form shows as people will
   see it and nothing is sent.
6. Select **Publish**. If it refuses, **Fix Before Publishing** lists what to change.

## Building a Form

1. Open the **Forms** tab and select **New**. Give the form a **Name** and save. The form
   opens on its **Builder** tab (the **Form Builder** panel).
2. The left column lists the **steps** and their **questions**, and below them the **Records to
   Write**. Select a step or a question to change it on the right.
3. Give the first step a **Step Title**. Select **Add Question** to add a question, then set:
   - **Question**: the wording people see.
   - **Key**: a short name for the answer, made for you (`question1`). Change it if you like; a
     condition that tests the question follows the new key.
   - **Type**: Text, Long Text, Email, Phone, Number, Date, Checkbox or Picklist. A picklist
     takes its **Choices**, one per line.
   - **Required**, and **Help Text** shown beside the question.
   - **Write To** and **Field**: the record and field the answer is written to. Choose **Not
     written to a record** for an answer kept only on the submission.
4. Select **Add Step** for the next step. Steps and questions move with **Move Up** and **Move
   Down**, and **Remove** removes one.

### Records to Write

A new form writes one **person** (a contact). **Add Record** adds:

- **Organization**: an account, matched by its name.
- **Related Record**: a record of another object, such as an affiliation. Choose its
  **Object**, then for each of its lookup fields choose what it links to: the person, the
  organization, or **The record the form is filled in from**.

A person needs a question written to **Last Name**, and an organization one written to its
name; the Form Builder says so until they have one. For a person, **Match By** is **Email, then
last name and postal code** (the default) or **Email only**. **When Found** is **Fill in only the
fields that are blank** (the default, so a form never overwrites what you already know) or
**Replace field values with the answers**.

### Conditions

Every step and question has **Show When**: **Always**, **All Are True** or **Any Is True**,
with **Add Condition** for each test. A condition tests an earlier question only: equals, does
not equal, contains, is greater than, is less than, is blank or is not blank. A step whose
questions are all hidden is skipped, and a hidden question's answer is never kept or written.

### Preview, Save Draft and Publish

- **Preview** shows the draft in the Form Runner as people will see it. Nothing is sent.
- **Save Draft** keeps your changes. People still fill in the published version.
- **Publish** makes the draft the version people fill in, from now on. Earlier submissions keep
  the version they were filled in from. **Fix Before Publishing** lists anything that stops it,
  and Publish also refuses a field or object your org does not have.

## Filling In a Form

Staff open the form and select its **Fill In** tab, or add the **Form Runner** component to any
page in Lightning App Builder. On an app or home page, the component's **Form Record Id** sets
the form; left blank, people pick a published form. The runner shows one step at a time, checks
each answer before moving on, and checks every answer again when it is sent. See
[Form Builder](../user-guide/forms.md) in the User Guide.

## How Matching Works

BarnCRM matches with the same rules as **Super Importer**:

1. A person with the email given. With a first name given, only someone with that first name,
   or no first name, is taken, so two people sharing a family email are never mixed up.
2. Then, with **Email, then last name and postal code**, a person with the same last name and
   mailing postal code.
3. Then your org's own active duplicate rules, if any.

An organization is matched by its name among organization accounts, then by your duplicate
rules. When more than one record matches, BarnCRM changes nothing: the submission is kept as
**Needs Review** with a message. Choose the right record in the submission's **Person** or
**Organization** field and select **Process Again**.

Writing is all or nothing: if any record cannot be written, nothing is, and the submission is
kept as **Failed** with the reason. Fix the cause (often a field's access or a validation rule)
and select **Process Again**.

## Public Forms

A public form is filled in by anyone with its link, on a **Salesforce Site**, with no login and
no Salesforce license. BarnCRM keeps the people on your Site away from your data:

- The Site's guest user gets **no access to any record**. It may only open the public form page
  and send answers. The answers are stored as a submission with **Status Received** and
  **Source Public**, and nothing else is read or written.
- The answers are written to your records later, by **public form processing**, which runs every
  15 minutes as the administrator who scheduled it, with the same matching as a staff form.
- The person filling it in is told only that the answers were received. Whether they matched
  someone on file is never shown to them.
- A public form only **fills in blank fields** of a person or organization already on file; it
  never replaces what you know.
- Scripts are kept out with no outside service: a hidden question only scripts fill in, a
  minimum time before sending (**Seconds Before Sending**, default 3), a limit on how many sends
  the form takes an hour (**Sends Per Hour**, default 50), and a signed link that lasts a day.

### Setting Up a Site (Once)

Public forms use the one Site every BarnCRM public page shares. Set it up, with the
**FormsPublic** page, as [Public Site](public-site.md) shows; Org Checkup then checks the Site
and gives its guest user **Form Builder Public Guest** (the public form page, nothing else). Two more steps apply to public forms only:

1. Only if a public form asks for a file: **Setup > Salesforce Files > General Settings**, turn
   on **Allow site guest users to upload files**. Salesforce does not let an app change this.
2. Only if a public form lets people save and finish later: check **Setup > Deliverability**
   allows **All email**, so the link can be emailed.

With a public form published, **Org Checkup** in the Settings console also checks:

| Check | What to do |
|---|---|
| Public Form Answers Are Not Being Processed | Select **Schedule Processing**. It runs every 15 minutes as you, so keep your user active. |
| Public Form Answers Are Waiting | Answers have waited over an hour: check processing is scheduled and its user is active, then the Error Log. |

### Making a Form Public

In the Form Builder, at the bottom, turn on **Public on a Salesforce Site**, set **Seconds
Before Sending**, **Sends Per Hour** and an optional **Thank-You Message**, and **Publish**. A
public form may write people, organizations and custom objects, through fields you can create
that are not lookups or encrypted (lookups are set by the record links you choose), and must
use **Fill in only the fields that are blank**; Publish names anything that breaks this. After
publishing, the Form Builder lists the form's link on each active Site:
`<your Site address>/FormsPublic?form=<form record Id>`. A form attached to a record by another
module adds `&record=<record Id>`; BarnCRM writes the link only when that module says the record
uses this form.

Closing the form (Status **Closed**) stops its public link at once.

### Personal Links Expire

(For when to send a signed link and when to offer a portal, see
[Public Site](public-site.md#site-page-or-portal-one-rule).)

Some links open a person's own record: the post-event survey link in a follow-up email, a
volunteer's personal page in their shift reminder, and an applicant's or award recipient's form
link in Scholarships. Each such link carries a signed code with the time it was made, so the
record's ID alone never opens it, and it works for **Days a personal form link works** (default 30).
After that, the page shows a kind note that the link has expired and asks the person to use the
link in your most recent email or to ask you for a new one; nothing is shown or saved. A link
that is changed by hand opens nothing.

Fresh links go out without any work on your part: every shift reminder and follow-up email
carries a new link, Scholarships' nightly run renews each kept link on a Draft application or an
open requirement once it is a week old, and its report reminders carry a new one. A survey link
copied from an attendee record, or forwarded, stops working after the days set. Links for
everyone, such as an event's page, carry no personal code and do not expire.

### Files and Save for Later

A **File** question (in the question's **Type**) lets the person attach a document or picture:
PDF, JPG, PNG, GIF, HEIC, Word, Excel, CSV, text, RTF or ODT, at most 1 MB for all the form's
files together. Each document or picture must also begin as its kind does, so a web page
renamed `cv.pdf` is refused with the same message as a wrong kind of file (CSV, text and RTF
files are checked by name only). A file question is not written to a field: the file is kept on the submission
as a Salesforce File and, when the answers are processed, added to the person's and the
organization's **Files** too. Staff filling in a form in the Form Runner attach files the same
way.

On a public form, turn on **Let People Save and Finish Later** and set **Days a Saved Link
Works** (1 to 30, default 7). The person sees **Save and Finish Later**, gives an email
address, and gets a link that opens the form with their answers filled in, on the same version
of the form, until it expires or they send it. Files are not saved: they choose them again.
BarnCRM keeps the answers in a **Form Draft** but not the email address or the link itself, so
nobody can open a draft without the email. Saved drafts
count toward **Sends Per Hour**, and public form processing deletes expired ones. So the form
cannot be used to flood an inbox or use up your org's daily email allowance, it sends at most
3 links an hour to one email address and at most 100 links an hour in all (or the form's
**Sends Per Hour**, if lower); past either, the person is told to try again later and no
email goes out. Across all your forms together, at most **Save-for-later emails per hour** links go out
(default 200), and none once your org's daily email limit is used up, so receipts, reminders
and portal sign-in codes keep their share. Past either, the person is told the form is busy and
to try again later, and the Error Log notes it at most once an hour. If your forms are often
that busy, raise the setting in BarnCRM Settings, **Forms**, **Limits**. Save and
Finish Later is not offered on a form opened from a record (such as an event's registration).

### Integrations and Portals

A portal or website off Salesforce can serve the same public form through a signed-in
integration user (which license it needs is on the [Portal Builder](portal-builder.md) page),
at `/services/apexrest/barn/barncrm/forms/v1/<form record Id>` (leave out `barn/` in an org
where BarnCRM was deployed from source; GET loads the form,
POST sends `ticket`, `answers` and `trap`, with optional `files` as `{ key: { name, data } }`
in base64 and `resume` for a resumed form; POST with `saveFor` (an email address) and `step`
saves the answers for later instead, and GET with `?resume=<code>` loads them). Give that user
the **Form Builder Staff** permission set
and access to what the form writes; its answers are processed at once, as that user. The same
checks apply.

The same Site page and API also serve a module's public pages: an event's page with its
registration form (`FormsPublic?record=<event ID>`, `FormsPublic?list=events`, and
`GET .../forms/v1/pages/<event ID>` or `GET .../forms/v1/pages?kind=events`). The module
decides what is published; see [Events](events.md), Public Event Page. Volunteers
publishes shift pages the same way (`FormsPublic?list=volunteers`, `FormsPublic?record=<shift
ID>`, kind `volunteers`) and a volunteer's personal page, which opens only from the signed link
in their shift reminder; see [Volunteers](volunteers.md), Public Sign-Up Page. A page that takes
a payment (a donation page, a paid event) starts its checkout through the API as on the Site
page, and only for the form attached to its record: another form's answers sent with that record
start no payment and are held as Needs Review. A personal link past its days (see
[Personal Links Expire](#personal-links-expire)) gets `{"linkExpired": true}` from
`GET .../pages/<ID>`, and answers sent with it get the status `LinkExpired`.

## Form Submissions

Every sent form is a **Form Submission**: its **Status** (Received, Processed, Needs Review or
Failed), its **Source** (Staff or Public), the
answers, the **Person** and **Organization** it matched or added, and the version of the form it
was filled in from. Its record page shows the answers by question and the records written,
each linked. Reports on Form Submissions work like any other. Each submission also keeps the
**Form Name** and **Version Number** it answered, filled in by BarnCRM when it is saved.

### Closing or Deleting a Form

To stop people filling a form in, set its **Status** to **Closed**. Everything stays, and you can
publish it again later.

A form that has submissions can be deleted only by a Form Builder administrator (the **Manage Form Builder**
custom permission, in Form Builder Admin, which every BarnCRM Admin gets). Anyone else who tries is told
the form has submissions and to close it instead. When a Form Builder administrator deletes it, its
versions and saved drafts go with it, but **every submission is kept**: its **Form** and **Form
Version** are cleared, and its **Form Name** and **Version Number** still say what was answered.
The record page shows the deleted form's name and the answers by their question keys; **Process
Again** is no longer offered, since the questions are gone. Deleting one form version that
submissions answer works the same way. A form or version with no submissions is simply deleted.
On reports, group a deleted form's submissions by **Form Name**.

## Common Mistakes

**Publish refuses, for example `Person ... needs a question written to Last Name, or no new person can be added.`** Fix Before Publishing lists each problem in words. Add a question and choose its **Write To** and **Field** (Last Name for a person, the name for an organization), then publish again. A person matched by email only also needs a question written to Email.

**A submission is Needs Review: `More than one person matches these answers, so nobody was changed.`** Two people match the answers, so BarnCRM changes neither. Choose the right one in the submission's **Person** field (or **Organization**) and select **Process Again**.

**A submission is Failed: `Nothing was written:` and a reason.** Writing is all or nothing. The reason is often access to a field or a validation rule on the record. Fix the cause and select **Process Again**.

**`This person is stored as a person account, which a form doesn't change.`** A form never changes a person account. Update the person by hand from the answers kept on the submission.

**A form with submissions cannot be deleted.** Anyone but a Form Builder administrator is told the form has submissions and to set its **Status** to **Closed** instead. Closing keeps everything and stops people filling it in.

## Sample Data

**Load Sample Data** on BarnCRM Settings adds three example forms so you can see how a form is
built before you build your own. **Volunteer Sign-Up** and **Event Registration** are published;
**Contact Us** is a draft. The sign-up form writes a person, their employer and an affiliation
between them, and shows a **Parent or Guardian** step for anyone under 18. The registration form
shows its meal question only when meals are needed. None of the forms is public. Five submissions
show each state: two Processed (linked to Core's sample people), one Needs Review and two
Received. **Remove Sample Data** deletes the three forms with their versions and submissions; your
own forms stay.

## Limits

A form has at most 20 steps, 100 questions and 10 records to write, and a picklist at most 200
choices. A form writes at most one person and one organization. The files sent with one form
can be at most 1 MB together. A person who is stored as a
person account is never changed by a form: the submission is held as Needs Review so you can
update them by hand.
