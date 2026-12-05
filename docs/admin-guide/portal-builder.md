# Portal Builder

## What It Does

BarnCRM Portal Builder lets people outside your staff, such as volunteers, speakers or donors,
sign in to a portal and see or update their own records, without a Salesforce license each. The
portal runs off Salesforce, for example on your WordPress site, and reaches Salesforce through
**one integration user**. Inside Salesforce, the Portal Builder module checks every request:

- **Sign-in by emailed code.** A person types their email; Salesforce emails them a six-digit
  code and checks it. Codes are stored only as hashes and are never returned to the website.
- **Optional second factor.** A portal can also ask for a code from an authenticator app
  (Google Authenticator, Microsoft Authenticator, 1Password and the like). No text messages, so
  nothing to pay for. Each authenticator code works once: Second Factor Last Step on the Portal
  Access records the last one used.
- **Person-scoped pages.** Each portal has a template: its pages, the objects and fields on
  each, and what the person may change. Every request names the signed-in person, and Salesforce
  returns or changes only that person's records, only on those pages.
- **Sessions you control from Salesforce.** Sessions end after a time limit, after sitting idle,
  or the moment you suspend the person, set the portal Inactive or turn Portal sign-in off.

BarnCRM ships the portal client as source code (in the `portal-client` folder of the BarnCRM
repository, with a small WordPress plugin). BarnCRM does not host portals and offers no
installation service: you, or a developer you choose, put it on your own website.

## Before You Start: The Integration User and Its License

The website signs in to Salesforce as one user. Which license that user needs depends on your
org:

- **Salesforce Integration user license (no extra cost where you have it).** Salesforce
  includes a small number of these API-only licenses in Enterprise, Unlimited, Performance and
  Developer Editions ("one or more", Salesforce Spring '23 release notes; the BarnCRM test org,
  an Enterprise Edition sandbox, shows 5). Check **Setup, Company Information, User Licenses**
  for **Salesforce Integration**. Professional Edition is not listed.
- **A regular user with API access (the fallback).** If you have no Salesforce Integration
  license free, or the check in step 6 below fails, use a Salesforce Platform or Salesforce user
  with **API Enabled**. That costs one license for the whole portal, not one per person.

**Confirm the terms with Salesforce.** Offer the Integration license first where you have one,
and use the regular API-enabled user below if you do not or Salesforce says no; BarnCRM works with
either. Salesforce's Spring '23 release notes
([link](https://help.salesforce.com/s/articleView?id=release-notes.rn_api_integration_license.htm&release=242&type=5))
say the license "may not be used for human users to access Salesforce data or features through
any user interface", and describe it as for system-to-system integrations. A portal shows people their own records through
your website. Whether that use is allowed under your contract is a question for your Salesforce
account executive, not something BarnCRM can answer. Ask before you go live.

**A small board?** If only a handful of people need access, donated or spare internal Salesforce
licenses (where your organization has them) may be simpler than a portal.

## How to Set It Up

1. **Install the module.** Install BarnCRM Portal Builder and turn it on in the Module Manager.
   You get the Portal Builder Admin permission set; every BarnCRM Admin holder gets it within the
   hour.
2. **Create the integration user.** In Setup, Users, create a user such as "Portal Integration",
   with the **Salesforce Integration** license and the **Minimum Access - API Only Integrations**
   profile (or, for the fallback, a Platform or Salesforce license with API Enabled). Give it an
   email address you read.
3. **Assign the Portal Builder Integration permission set to that user, and nothing else from
   BarnCRM.** It lets the user call the portal API and nothing more: it grants no object access,
   so the integration user cannot read your contacts through Salesforce's own API. Assign it in
   Setup, Users, the user, Permission Set Assignments. On a Salesforce Integration user, also
   assign the permission set license **Salesforce API Integration** if Salesforce asks for it.
4. **Create the External Client App (or connected app).** In Setup, External Client App Manager
   (or App Manager, New Connected App in older orgs):
   - Name it "BarnCRM Portal", enable OAuth, and give any callback address (for example
     `https://localhost/callback`; the client credentials flow does not use it).
   - Select the OAuth scope **Manage user data via APIs (api)**.
   - Turn on **Enable Client Credentials Flow**.
   - Save, then in the app's policies set **Run As** (the client credentials user) to the
     integration user from step 2, and limit **Permitted Users** to admin-approved users with
     that user approved.
   - Copy the **Consumer Key** and **Consumer Secret**. Keep them only in the website's server
     settings (step 7), never in an email or a page.
5. **Choose the sender address.** Sign-in codes come from Salesforce. In Setup,
   Organization-Wide Addresses, add and verify an address such as `portal@yourorg.org`. In Setup,
   Deliverability, Access level must be **All email**.
6. **Check that the integration user can call the portal API.** From the website server, or any
   computer with `curl`, get a token and call the API (replace the parts in angle brackets):

   ```
   curl -s https://<your-domain>.my.salesforce.com/services/oauth2/token \
     -d grant_type=client_credentials -d client_id=<key> -d client_secret=<secret>
   curl -s -X POST https://<your-domain>.my.salesforce.com/services/apexrest/barn/barncrm/portal/v1/login/start \
     -H "Authorization: Bearer <access_token>" -H "Content-Type: application/json" \
     -d '{"portal":"none","email":"test@example.org"}'
   ```

   In an org where BarnCRM was deployed from source, leave `barn/` out of the address (and clear
   the plugin's Package Namespace setting in step 7).

   The second call should answer `{"ok":false,"error":"portal_unavailable"}` (no portal yet, or
   Portal sign-in off). That answer means the user, the permission set and the app work. An
   answer about a missing class or insufficient access means Salesforce would not give this
   license what the API needs: use the fallback user in step 2.
7. **Install the portal client on your website.** For WordPress, run
   `bash portal-client/build-wordpress.sh` from the BarnCRM repository, upload the
   `barncrm-portal.zip` it makes in Plugins, Add New, Upload Plugin, activate **BarnCRM
   Portal**, and in Settings, BarnCRM Portal enter your Salesforce domain, the Package Namespace
   (keep `barn`; leave it blank when BarnCRM was deployed from source), the Consumer Key and
   Consumer Secret (kept on the server, never sent to visitors). Put the shortcode
   `[barncrm_portal key="volunteers"]` on a page. The website must use HTTPS. Leave that page
   out of any full-page cache (a caching plugin or your host's cache): a cached copy stops
   working within a day. The plugin's small stylesheet puts one field per line and fits a
   phone, in your theme's own fonts and colors. For any other website, the
   `portal-client/README.md` explains the small server piece you need.
8. **Add a portal.** In **BarnCRM Admin Console**, where Portal Builder's **Portal Builder Home**, **Portals**
   and **Portal Accesses** tabs sit before **Error Log**,
   **New Portal** on Portal Builder Home (or Portals, New): a name
   people see, a
   **Key** matching the shortcode, **Access Mode**, **Second Factor**, **Session Hours**,
   **Sender Address**, and the **Template** (below). Set **Status** to Active. With brands on
   ([Brands and Legal Entities](brands.md)), also pick the portal's **Brand**: the portal shows
   the brand's colors and a footer with its name, address, phone and website, and with no
   Sender Address its codes come from the brand's Sender Email.
9. **Let people in.** For an Invited portal, add a Portal Access for each person (Portal
   Accesses, New, or the Portal Accesses list on the portal). For Any Matching Person, anyone
   whose email matches exactly one person in BarnCRM can sign in.
10. **Turn Portal sign-in on** in BarnCRM Settings, Portals.

## Portal Builder Home

**Portal Builder Home** is in BarnCRM Admin Console, before Portals, and follows the Module
Home layout (see [Module Homes](barncrm-app.md#module-homes)). Like the rest of Portal Builder it
is for holders of Portal Builder Admin. It shows:

- **Active Portals**, **People With Access** (active Portal Access records across every portal),
  **Suspended Access** and **Signed In, Last 30 Days** as figures; each opens its list.
- **Portals**: every portal with its status and access mode.
- **Latest Sign-Ins**: the ten most recent sign-ins in the last 30 days, with the person and
  portal.
- **New Portal** at the top right.

Before the first portal it shows **Set Up Your First Portal** in place of the figures and lists.
It reads no sign-in code, token or authenticator secret, stores nothing and has no settings.

## Templates

A template is JSON in the portal's Template field. The sample in
`portal-client/templates/sample.json` is a good start:

```json
{
  "schemaVersion": 1,
  "key": "sample",
  "title": "My Account",
  "pages": [
    {
      "key": "profile",
      "title": "My Details",
      "kind": "person",
      "fields": [
        { "field": "FirstName" },
        { "field": "LastName" },
        { "field": "MobilePhone", "label": "Mobile", "edit": true },
        { "field": "Description", "edit": true }
      ],
      "actions": ["update"]
    }
  ]
}
```

- **kind** `person` shows the signed-in person's own record. `related` lists records of a custom
  object whose `personField` (a lookup to the person) is them; `catalog` lists records anyone
  signed in may see (such as open shifts), read only, narrowed by `where` tests.
- **fields** name API fields; `label` changes the label; `edit: true` lets the person change it;
  `required: true` keeps it filled. A field of a parent record can be shown, never edited, as
  `Parent__r.Name`. Lookups, formulas and system fields are never editable.
- **Think twice before `edit: true` on `Email` of a person page.** The email is how a person
  signs in. Someone who changes theirs to another person's address makes two people share it,
  and then neither of them gets a code until staff fix one record. Prefer to let staff change
  emails, or watch for changed emails if you allow it.
- **where** tests are `{ "field": ..., "op": ..., "value": ... }` with `equals`, `notEquals`,
  `greaterOrEqual`, `lessOrEqual`, `isBlank`, `isNotBlank`; `TODAY` and `NOW` are allowed values.
  A value is checked against the field's type when the portal's template is read: a date field
  takes `2026-01-31`, `TODAY` or `NOW`; a date and time field `2026-01-31T09:00:00Z`, `TODAY`
  (midnight) or `NOW`; a number field a number; a checkbox `true` or `false`. A value that does
  not fit makes the template fail with a message naming the page and field.
- **actions**: `update`, `create` (related pages: the person field is set for them), or a module's
  action such as `{ "extension": "Volunteers.SignUp", "label": "Sign Up" }` where that module offers
  it.
- **search**: `true` shows a search box above the page's records that hides those not matching
  every word typed. It filters only the records already shown (up to the page's `limit`), so it
  never reads anything the page would not.
- **requiresModules** lists module keys the portal needs; while one is not installed and on, the
  portal is unavailable.

- A `related` page's `personField` may be `Parent__r.Contact__c`, a parent that itself looks up
  to the person (such as a speaker's session assignments). A page like that is read only: it
  shows records, never edits or adds them.
- **personScope** narrows a `catalog` page to records tied to the person through another object:
  `{ "field": "Event__c", "object": "Event_Attendee__c", "personField": "Contact__c",
  "valueField": "Event_Registration__r.Event__c", "where": [ ...tests on that object... ] }` shows
  only records whose Event is one of the events the person has an attendee row for (and that row
  passes the tests). `field` is a lookup or `Id`; `valueField` a lookup on the scope object; either
  may go through one parent (`Event_Registration__r.Event__c`); the scope object a custom
  object with `personField` a lookup to the person. Actions on the page see only those records.
- **calendar** `{ "title": ..., "start": ..., "end": ..., "location": ... }`, each a field already
  on the page, adds **Add to Calendar**: an .ics file of the page's records, made in the browser.
- **download**: `true` adds **Download CSV** of the page's records as shown, made in the browser.
- A text field marked `"edit": true, "scan": true` gets a **Scan** button on the add form, which
  reads a QR code with the phone's camera where the browser can, and is typed otherwise. Camera
  scanning needs the browser's barcode reader: Chrome and Edge have it; iPhone Safari and Firefox
  do not, so those people type the code.

### Installable App

Add `app="yes"` to the shortcode, and optionally a `name`, to let people save the portal to their
phone's home screen as an app (a progressive web app): `[barncrm_portal key="attendees" app="yes"
name="Spring Summit"]`. The plugin then serves the app's manifest and a small service worker from
your site. The home screen icon is the site's **Site Icon** (Appearance, Customize, Site Identity;
use a square image of at least 512 pixels), else a plain BarnCRM icon. The worker keeps only the
plugin's own files for offline use, never a person's data. No app store and nothing to pay. Use
it on one page per site: the worker's scope is the site's own address (a site in a subfolder
stays inside it). If another service worker, for example from a PWA plugin, already controls the
site, the portal leaves it alone and does not register its own, so the page then works online
only.

### Ready-Made Templates

These templates ship in `portal-client/templates/`. Paste one into a portal's Template field. Each
needs its module: while the module is turned off the portal is unavailable, and where the module
is not installed its pages fail and the Error Log says which field is missing, so install and turn
on the module first. Every page shows only the signed-in person's own records, and only the fields
marked `edit` can be changed. The portal's API user needs no access to any of these objects.

| Template | File and module | Pages |
|---|---|---|
| Volunteer Portal | `volunteer.json`, Volunteers | Open Shifts (Sign Up), My Shifts (Cancel Sign-Up), My Hours (view and log), My Profile |
| Speaker Portal | `speaker.json`, Event Management | Events Open for Proposals (Propose a Talk), Open Proposals (edit, Withdraw), All My Proposals, My Sessions, My Speaker Details, My Details |
| Donor Portal | `donor.json`, Fundraising | My Fundraising, Gift History, Pledges and Recurring Gifts, Receipts, My Contact Details |
| Board Portal | `board.json`, Corporate Hub | My Meetings (I Have Read the Packet), Minutes (Approve Minutes), My Votes (Vote For, Vote Against, Abstain), Disclosures and Policies (edit, I Have Read and Acknowledge), Board Self-Assessment (edit), Meeting Availability (edit), My Board Seats, My Details |
| Applicant Portal | `applicant.json`, Scholarships | Open Cycles (Apply), My Applications (Withdraw), My Awards (Accept Award), My Reports and Conditions, My Details |
| Member Portal | `member.json`, Memberships | My Membership (Pay Dues), My Directory Listing (edit: show me to other members, where I am, about me), Member Directory (searchable) |
| Attendee App | `attendee.json`, Event Management | My Events (networking choices), Agenda (Add to My Agenda), My Agenda (Add to Calendar, rate, Remove), Attendees (searchable, Connect), Connections (Accept, Decline, Send Message), Messages (Reply), Sent, Announcements, Sponsors, Event Info, My Details |
| Sponsor Portal | `sponsor.json`, Event Management | My Sponsorships, My Leads (Scan to add, notes and interest, Download CSV), My Details |
| Service Portal | `service.json`, Programs | My Programs, My Services, Upcoming Sessions, My Goals, My Referrals, My Details |
| Requests | `requests.json`, Project Management | My Requests (send a request, reply, satisfaction), Updates (comments your staff shared). See [Requests and Issues](projects-requests.md) |
| Partner Portal | `partner.json`, Programs; `partner-funders.json`, Programs and Grants | Shared Referrals, My Organizations, My Details; with Grants also My Grants and Grant Reports |

**Attendee and Sponsor.** See [Event Management, Attendee App](events.md#attendee-app): the
attendee list, connections, messages and agenda, and how sponsor lead scanning works. Every page
beyond the person's own rows shows only events they are registered for (a `personScope` through
their attendee rows, not Cancelled).

**Service.** For people your programs serve. My Programs lists their enrollments that are not
Withdrawn, My Services the services delivered to them, Upcoming Sessions the sessions of the
cohorts they are enrolled in from today on, My Goals their goals (read only) and My Referrals
their referrals without notes. Case notes are never shown. Read only except phone and mailing
address. See [Programs](programs.md).

**Partner.** For staff of partner organizations. A person sees the referrals whose **Partner
Organization** is an organization they have a Current affiliation with, and only those with
**Shared With Partner** on (off by default), without notes. My Organizations lists their current
affiliations. `partner-funders.json` adds, where Grants is installed, My Grants (grants whose
Funder Contact is the person) and Grant Reports (those grants' report, application and other
document requirements once submitted). Use `partner.json` where Grants is not installed: a
template naming a missing module's object fails whole.

**Member.** Pay Dues emails the member a payment link for the membership's dues, once Payments
is ready (see [Memberships](memberships.md)). The Member Directory lists current members who
chose to be shown, with only their name, level, location and bio, and has a search box. A member
is never listed until they turn on Show Me to Other Members on My Directory Listing. The
directory reads at most 200 members, and the search box searches only those; a larger
membership needs a narrower template (add a where test, for example one level).

**Volunteer.** Sign Up adds the person to an open shift that has room and has not started, once
per shift (a cancelled sign-up is reopened). Cancel Sign-Up works until the shift starts. A new
hours entry takes a date, hours and notes; it starts Submitted, or Approved when Volunteers'
**Hours Require Approval** setting is off, as any entry does, and the person cannot edit it
afterwards. Coordinators approve hours as usual.

**Speaker.** Propose a Talk starts a Submitted proposal named for the event, one per event at a
time; the person then writes its title and abstract on Open Proposals, and can withdraw it until
it is Accepted or Declined. Reviewers see it on the event's Applications tab like any other. An
event is listed while its Status is Open and it has not ended. There is no call-for-speakers
deadline in BarnCRM, so the portal shows event and session dates only. A speaker is shown each
session staff assign them to, including its time and room, so assign a speaker only once the
session's time can be public.

**Donor.** Read only, except phone and mailing address on My Contact Details. Email is shown but
not editable, because it is the person's sign-in. Receipts shows the list of issued receipts
(number, date, amount); it does not send the document. Cancelled gifts, pledges and recurring
gifts are hidden.

**Pay Online (donor template).** On Pledges and Recurring Gifts, **Pay Online** emails the
donor a secure link to pay the next payment due (the earliest unpaid scheduled payment, or the
pledge balance) on your own Stripe or PayPal checkout page. BarnCRM holds no money and never sees
a card. It needs the **Payments** module with your keys entered; without them the donor is told
paying online isn't available. When the processor reports the payment, a **Received** gift
appears on the pledge, dated the day it was paid, and is linked to the payment it covers. A
refund at the processor sets it to **Refunded**.

**Automatic payments and Update Card (donor template).** With **Automatic Recurring
Payments** on in the Payments settings, **Pay Online** on a recurring gift sets up automatic
payments for the gift's amount and frequency instead of one payment: the processor saves the
card and charges it each period, and each charge becomes a **Received** gift (see
[Payments](payments.md#automatic-recurring-payments)). Pay Online is then refused on that gift.
**Update Card**, on the same list, emails the donor a link to your processor's own page to change
the card (Stripe) or the PayPal funding source; it works only on an Active recurring gift with a
Processor Subscription Id, and for Stripe a Processor Customer Id. With the setting off, Pay
Online works as above and Update Card is refused. Paste the new `donor.json` to add the button.

**Board.** For board and committee members (Corporate Hub board governance). My Meetings lists
the meetings the person is invited to, with the agenda and the meeting's Packet Link shown as
text to open; the portal does not serve files. Minutes lists meetings whose minutes are
Submitted for Approval or Approved; Approve Minutes records the person's approval while they are
submitted. My Votes lists the person's vote on each motion put to them; a vote is cast only while
the motion's voting is open and cannot be changed after it closes. Disclosures and Policies lists
open requests made to the person (for example the yearly conflict-of-interest disclosure): they
write any interests, say whether they have a conflict, then acknowledge. Board Self-Assessment
and Meeting Availability appear while an assessment or a poll is open. Staff run everything from
the board and meeting pages; see [Corporate Hub](corporate-hub.md#board-governance).

**Applicant.** Open Cycles lists cycles whose Status is Open. Apply starts one Draft application
per person per cycle (a withdrawn one does not count) while the cycle is open and its close date
has not passed. The person fills in the application through its form link on My Applications,
which opens the cycle's application form; if the link cannot be made at once, the nightly
Scholarships run adds it. Withdraw works until the application is decided. Accept Award accepts
an Offered award. My Reports and Conditions lists the open requirements on the person's awards,
with a report form link where one is set. Read only otherwise; payments are not shown. See
[Scholarships and Grants](scholarships.md).

If your org has state and country picklists turned on, a changed State or Country must be a value
in those lists.

Salesforce checks the template on every request. If anything is wrong, the portal shows people
"unavailable" and the reason is in the Error Log (for example "Page roles: Contact__c cannot be
edited in a portal").

## Settings

BarnCRM Settings, Portals (every change saves for the whole org, showing **Saving...** for a
few seconds, then **Your settings are saved.**; see
[Saving Your Changes](barncrm-settings.md#saving-your-changes)):

| Setting | Default | What it does |
|---|---|---|
| Portal sign-in | Off | Whether any portal accepts sign-ins and requests |
| Minutes a code works | 10 | How long an emailed code works |
| Code requests per person per hour | 5 | Codes one person may ask for per hour |
| Code emails per portal per hour | 200 | Codes one portal sends per hour |
| Wrong tries per code | 5 | Wrong tries before a code stops working |
| Wrong codes before lockout | 10 | Wrong codes in a row before a lockout |
| Lockout minutes | 30 | How long a lockout lasts |
| Idle minutes before signing in again | 30 | How long a session may sit unused |

A limit reached when someone asks for a code sends nothing and looks the same to them, so the
portal never reveals who is in your database. A wrong code always gets the same answer, whether
the address is on file, the code has expired or the person is locked out; only someone who enters
the right code is told it expired or that they are locked out. The WordPress plugin also limits sign-in requests
per visitor address (20 in ten minutes). Behind a proxy or CDN, the website must see each
visitor's own address (most hosts set this up); otherwise every visitor shares one limit.

### Lockouts Someone Else Can Cause

Wrong codes count against the person, not only against the code. That is what stops someone
guessing by asking for code after code, but it also means that anyone who knows a person's email
address and can reach your portal's sign-in can enter wrong codes until that person is locked
out, and do it again when the lockout ends. They learn nothing and get no access: it only keeps
that person from signing in for a while.

The limits that apply (defaults from the table above):

- A code is 6 random digits and works for 10 minutes; after 5 wrong tries it stops working.
- A person can be sent at most 5 codes an hour, so a targeted person gets at most 5 code emails
  an hour.
- After 10 wrong codes the person is locked for 30 minutes. While locked, no code is emailed to
  them and even the right code is refused. The count starts again after a lockout and after
  every successful sign-in.

If someone tells you they keep getting codes they did not ask for, or keep being locked out:

1. Clear **Locked Until** on their Portal Access to let them in at once (see the next section).
2. To make lockouts rarer, raise **Wrong codes before lockout** (up to 50) or lower **Lockout
   minutes** (down to 5). Both make guessing a code a little easier, so change them back when it
   stops.
3. To make guessing harder instead, lower **Wrong codes before lockout** (down to 3) or raise
   **Lockout minutes** (up to 1,440, one day). Lockouts then last longer.

## Ending Sessions and Unlocking People

- **Sign one session out:** open the person's Portal Access, then the session, and set Stage to
  Ended.
- **Stop a person:** set their Portal Access Status to Suspended.
- **Unlock a person:** clear Locked Until on their Portal Access.
- **Reset their authenticator:** clear Second Factor Enrolled; they enrol again next time.
- **Stop a portal or all portals:** set the portal Inactive, or turn Portal sign-in off.
- **Stop the website entirely:** revoke the External Client App's tokens or deactivate the
  integration user.

Sessions are not kept for ever. The nightly **Record Cleanup** job (see
[Nightly Jobs](nightly-jobs.md)) deletes a session more than 30 days old once it is over: Ended,
past its expiry, or a sign-in left at a code that has expired. An active session is kept, and
the per-hour sign-in limits above are unchanged, since they count only the last hour.

## Sample Data

**Load Sample Data** on BarnCRM Settings adds one example portal, **Sample Supporter Portal**,
so you can see how a portal is set up. It uses the **My Account** template (a My Details page and
a My Roles page), invites people only, has the second factor off, and is left **Inactive**, so
nothing is open to anyone and no one can sign in. Three of Core's sample people have a Portal
Access, one of them Suspended. Nothing public is created. **Remove Sample Data** deletes the
portal and its accesses; your own portals stay.

## Common Mistakes

**Nobody gets a code.** Check Deliverability is All email, the Sender Address is a verified
organization-wide address, the person has an active Portal Access (Invited portals), their email
matches exactly one person, and they are not locked. Email limits of your org apply.

**The portal says it is unavailable.** Portal sign-in is off, the portal is Inactive, the module
is turned off, a required module is missing, or the template has a mistake (see the Error Log).

**The test call in step 6 is refused.** The integration user lacks the Portal Builder
Integration permission set, or this license cannot hold it: use the fallback user.
