# BarnCRM Integration Builder

## What It Does

The optional **BarnCRM Integration Builder** module (Beta) connects BarnCRM to the other apps your
organization uses, without Flow Builder, Apex or a paid integration service. It has four parts,
each a tab of **Integration Builder**:

- **Recipes**: "when this happens, then do these steps" automations that find, create and update
  BarnCRM records through saved maps, call other apps, and load rows through Super Importer on a
  schedule, committing only inside limits you set (see [Recipes](#recipes)).
- **Run History**: every run of every recipe, step by step, with Retry (see
  [Run History](#run-history)).
- **Connections**: a saved, checked sign-in to another app's REST API. Each connection keeps its
  key in Salesforce's own credential store (an External Credential and a Named Credential), never
  in a BarnCRM record, and BarnCRM never shows a key again once it is saved.
- **Templates**: import a template file for an app, or a recipe exported from another org (see
  [Templates and Moving Recipes](#templates-and-moving-recipes)).

Connections are generic: any app with an HTTPS REST API works, with one of four sign-in kinds.
Nothing for a particular app is preloaded into your org: an app's template is a file you import
when you want it, and nothing of it is kept afterwards except the connection and recipes you save.

## Before You Install

- Offered in both editions (see [Module Manager](module-manager.md)). It needs BarnCRM Core only.
- The app you connect must offer an HTTPS API and a key, token, user name and password, or a
  secret webhook address. Create the key in that app first.
- To save a key you need **BarnCRM Integration Builder Admin** and either **Customize Application** or
  **Manage Named Credentials** (a Salesforce system administrator has both).

## Setting It Up

1. Install the module from **BarnCRM Settings**, **Modules** (see [Module Manager](module-manager.md)).
   Holders of BarnCRM Admin get **BarnCRM Integration Builder Admin**.
2. Open **BarnCRM Admin Console** and its **Integration Builder** tab.
3. Select **New Connection** and fill it in (see [Creating a Connection](#creating-a-connection)).
4. Turn on callouts for it in Setup, once (see [The One Setup Step](#the-one-setup-step)), then
   select **Check Again**.
5. Select **Check Connection**.

## A Five-Minute Walkthrough

This walks one path: a working connection to another app. Integration Builder has no sample
data, so you need an app that offers an HTTPS API and a key you have already created there. Do
this as Maria, a system administrator.

1. Open **BarnCRM Admin Console** and its **Integration Builder** tab. Open **Connections**.
2. Select **New Connection**. Enter a **Name**, choose **Bearer Token** as the **Sign-in kind**,
   enter the app's **Base URL** (it must start with `https://`) and paste the token in the key
   box. Save. The connection shows **Callouts Off** with the steps for Setup.
3. In **Setup**, search for **Named Credentials**, select the connection's name, then **Edit**.
   Tick **Enabled for Callouts** and **Save**.
4. Back on **Integration Builder**, select **Check Again**. If the connection shows **Access
   Missing**, follow the steps it shows, then select **Check Again**.
5. Select **Check Connection**. BarnCRM sends one GET request and shows the app's answer:
   **Connected**, with **Connected as ...** when the app names the account. Check that it is
   your organization's account.
6. Select **Replace Key**, enter the same token again and save. Org Checkup now lists the key as
   replaced in the last 7 days.

## Creating a Connection

| Field | What to enter |
|---|---|
| Name | Your name for it, such as "Mailing list service, main account". |
| Sign-in kind | How the app expects its key (below). The app's API documentation says which. |
| Base URL | The address every request starts with, such as `https://api.example.org/v2`. It must start with `https://`. |
| Header name | API Key in a Header only: the header the app reads, such as `X-Api-Key`. |
| User name | Basic only. For AWS Signature Version 4, the **Access Key ID** (not a secret). |
| Key | The key, token or password; for AWS, the **Secret Access Key**. The box never shows a saved value. |

Sign-in kinds:

| Kind | What BarnCRM sends |
|---|---|
| API Key in a Header | The key in the header you name. |
| Bearer Token | `Authorization: Bearer` and the token. |
| Basic | `Authorization: Basic` with the user name and password. |
| Secret URL | Nothing extra: the address itself is the secret, as with a Microsoft Teams Workflows or Slack incoming webhook address. |
| AWS Signature Version 4 | Salesforce signs each request with the access key pair, using the service and region in the Base URL (such as `https://my-bucket.s3.us-east-1.amazonaws.com`: service `s3`, region `us-east-1`). The Base URL must be an Amazon Web Services regional address. |
| OAuth 2.0 (Made in Setup) | Not made here: you create it in Setup and BarnCRM lists and uses it (see [OAuth Connections Made in Setup](#oauth-connections-made-in-setup)). Salesforce holds and refreshes its tokens; it has no Replace Key. |

**Secret URL connections are visible in Setup.** Salesforce cannot encrypt an address, so a
Secret URL is stored as the Named Credential's URL, which every administrator who can view
Setup can read. BarnCRM shows only its host and last four characters. Salesforce's Setup Audit
Trail also writes the address in full when a connection is made or its address replaced. Where the app offers a token instead (Slack offers a bot token), prefer
**Bearer Token**.

**Enter keys only when no debug logging is on for you.** A Salesforce debug log at its finest
level can record what a page sends. If a trace flag was on for you while you entered a key,
replace the key.

The host of a connection never changes once its key is saved. To point at another host, create
a new connection and delete the old one.

## The One Setup Step

Salesforce creates every new Named Credential with callouts turned off, and only Setup can turn
them on. Until you do, the connection shows **Callouts Off** and these steps:

1. In **Setup**, search for **Named Credentials**.
2. Select the connection's name, then **Edit**.
3. Tick **Enabled for Callouts** and **Save**.
4. Back on **Integration Builder**, select **Check Again**.

If the connection shows **Access Missing**, BarnCRM could not add it to the **BarnCRM
Connections** permission set: in **Setup**, **Permission Sets**, **BarnCRM Connections**,
**External Credential Principal Access**, **Edit**, add the connection's principal, **Save**, then
select **Check Again**.

## Using a Connection

- **Check Connection** sends one GET request to the base URL, or to the template's check path
  (such as `/ping`) for a connection made from a template, and shows the app's answer:
  **Connected** (the app accepted the key), **Key Refused** (the app answered 401 or 403: replace
  the key), or the status the app returned. When the app's answer names the account the key
  belongs to, it is shown (**Connected as ...**): check it is your organization's account. A
  Secret URL usually answers a GET with 400 or 405, which still shows the address is reachable.
- **Replace Key** writes a new key over the old one. Each replacement is recorded in the Admin
  Journal (who and when, never the key), and Org Checkup lists keys replaced in the last 7 days,
  so a key swapped to another account is noticed. For a Secret URL, the new address must keep the
  same host.
- **Disconnect** removes the key and keeps the connection, to be given a new key later. A
  Secret URL has no key apart from its address, so it is replaced or deleted instead.
- **Delete** removes the connection and its key from Salesforce. A connection a recipe uses (in
  its published version or its draft) cannot be deleted: take it out of every recipe first.

## Recipes

A recipe is one **When** and a list of **Then** steps. You build it on the **Recipes** tab, test
it on sample data, then publish it. Only holders of **BarnCRM Integration Builder Admin** can create,
change, test, publish, run or delete a recipe; holders of **BarnCRM Integration Builder Viewer** can see
recipes and their runs.

### Before Your First Recipe: Recipe Access

Recipes never run as the person who started them. They run as Salesforce's **Automated Process**
user, which belongs to no person and cannot be deactivated. **Recipe Access** (on the Recipes
tab) chooses the permission sets that user holds, and so what every BarnCRM Automation recipe may
read and write:

1. On **Integration Builder**, open **Recipes**, then **Recipe Access**.
2. Tick the permission sets recipes may use. **BarnCRM Admin** and each installed module's admin
   set are ticked to start. Untick any you do not want recipes to have.
3. Select **Save Access**. BarnCRM assigns the ticked sets and the **BarnCRM Connections** set
   (so recipes can use your connections) and removes the sets you unticked.

Until Recipe Access is saved, Org Checkup warns while an Active recipe runs as BarnCRM
Automation. BarnCRM Integration Builder Admin, BarnCRM Integration Builder Viewer and the setup-only admin app sets
are never offered, nor is any permission set that grants Modify All Data, View All Data, Manage
Users, Assign Permission Sets, Author Apex or Customize Application (BarnCRM Access Manager among
them): recipes never get a system administrator's reach.

**Only a full administrator saves Recipe Access**: someone whose profile or permission sets give
Modify All Data, or Customize Application together with Assign Permission Sets. An Integration Builder admin
who is not one sees the sets read only, with a note saying why. Saving assigns permission sets
without Setup's own Assign Permission Sets check, which is why it asks for the same reach.

### When

| When | What starts a run |
|---|---|
| Run Now or a flow | **Run Now** on the recipe, with data you paste (optional), or the Flow action **Run a BarnCRM Integration Builder Recipe** (see [Flow Actions](#flow-actions)). |
| Schedule | The recipe clock, every 15 minutes, every hour, every day at a time, or every week on a day at a time. Times are in your org's time zone. The steps read the time it was due as `trigger.scheduledAt`. |
| Record Change | Records of an object created, or created or changed, that match a saved Record Finder query (see [Record Finder](find.md)). The clock looks every 15 minutes. **One Run per Record** starts a run for each record (`trigger.recordId`, `trigger.record.LastName`); **One Run for All** starts one run with them all (`trigger.recordIds`, `trigger.records[0].LastName`). **Most Records per Look** is 1 to 200 (200 when blank). |
| Another App Sends Data | Another app posts to the recipe's webhook address (see [Webhooks: Data Sent In](#webhooks-data-sent-in)). The steps read the posted JSON under `trigger`, such as `trigger.amount` or `trigger.donor.email`. |
| An App Has New Items | The recipe clock asks another app for its list through a connection every 15 minutes (see [Watching Apps for New Items](#watching-apps-for-new-items)). **One Run per Item** starts a run for each new or changed item (`trigger.itemId`, `trigger.item.email`); **One Run for All** starts one run with them all (`trigger.itemIds`, `trigger.items`). |

A Record Change recipe starts from the moment you publish it: records changed before then are
not run. It reads the fields the saved query lists, sees imports and bulk updates, and carries on
where it stopped after a pause or an outage; it does not see deleted records. **Ignore Own
Changes** (on by default, in **Run Settings**) skips records last changed by a recipe, so a
recipe that updates the records it watches does not start itself again.

### Watching Apps for New Items

Use **An App Has New Items** for an app that cannot send webhooks, or whose webhooks need a
signing secret BarnCRM does not hold: new event attendees, new unsubscribes, changed contacts.
The app needs a list address that can return the items changed since a time or a number.

1. Open the recipe and, under **When**, choose **An App Has New Items**.
2. **Connection**: the connection to the app (see [Creating a Connection](#creating-a-connection)).
3. **Path**: the list's address after the connection's base URL, such as
   `/lists/{listId}/members`. Fill in each `{name}` below it, as for Call an App.
4. **Query Parameters**: the app's filters, such as `status` = `unsubscribed`. For the app's
   "changed since" parameter, enter the value `trigger.watermark`: BarnCRM puts in the stamp of the
   newest item it has already seen. Before the first look the parameter is left out. Each value is
   fixed or `trigger.watermark`; nothing else is read, since no run exists yet.
5. **Item List**: where the list sits in the app's answer, such as `members` or `data.items`.
   Leave it blank when the answer is the list itself.
6. **Item Id**: where each item keeps its id, such as `id`.
7. **Item Stamp**: where each item keeps the time it last changed, such as `last_changed`, or a
   number that only grows. Stamps are compared as numbers when both are numbers, otherwise as text,
   so the app must write them in one format (such as `2026-11-20T09:15:00+00:00`).
8. **Runs** and **Most Items per Look** (1 to 200, 200 when blank), then Save Draft, Test and
   Publish. Publish checks the connection as for any step that uses one.

How it looks:

- Every 15 minutes the recipe clock queues one look. The runner makes the request (a GET), keeps
  the items whose stamp is after the newest stamp already seen, oldest first, at most **Most Items
  per Look**, plus any more that share the last one's stamp, so none is skipped. It starts their
  runs and keeps the newest stamp as the recipe's watermark. More items wait for the next look.
- **The first look after you publish only notes the newest stamp**: items already in the app are
  not run, as a Record Change recipe does not run records changed before you publish. A recipe
  published with another kind of When, then back, starts again the same way; Pause and Resume
  carry on from the watermark.
- One look is one page of the app's answer. Use the app's "changed since" parameter with
  `trigger.watermark` and, where the app allows, ask for the oldest first and a large page, so a
  busy period is caught up over the next looks instead of missed.
- A look that fails (the app refuses the key, is down, or answers without a list at **Item
  List**) shows in Run History as a failed run started by **App Poll** on the step `trigger`, is
  retried and counted toward **Pause After Failures** like any run, and writes one Error Log
  entry. The watermark does not move, so nothing is missed. A look that finds nothing new leaves
  nothing in Run History.
- Test runs on the sample you paste, not on the app; put one item from the app's answer in the
  sample, under `item`, to see the value paths.
- The request follows Call an App's rules: only the connection's own address, no merge fields,
  each value encoded, no Authorization header. The key never leaves Salesforce's credential
  store.

### Webhooks: Data Sent In

A webhook recipe gives another app (a giving form, an event tool, a survey) an address to post
data to. BarnCRM only stores each post and answers at once; the recipe's steps run moments later,
as the recipe's Run As, never as the visitor or the app.

**Once per org: a Site.** The address is on a Salesforce Site, because an app posting data has
no Salesforce login. It is the one Site every BarnCRM public page shares: set it up as
[Public Site](public-site.md) shows, if your org has none. Once a published recipe receives
webhooks, Org Checkup's **A Site Guest User Is Missing Guest Access** lists each Site whose guest
user does not yet hold **BarnCRM Integration Builder Webhook Guest**; select **Give Guest
Access**. (In Setup you can instead open the Site, **Public Access Settings**, **View Users**,
the guest user, and add that permission set.)

The guest set gives the webhook receiver and nothing else: no object, field, record, connection
or key.

**Per recipe:**

1. Choose **Another App Sends Data** as the recipe's **When** and save the draft.
2. On the **Webhook** card, select **New Webhook Token**. The token appears once, with the
   address and both ways to send it; copy them now. BarnCRM keeps only a fingerprint of the
   token, so nobody, you included, can see it again. **New Webhook Token** again replaces it, and
   the old token stops working at once.
3. In the other app, set the webhook address and, where the app allows custom headers, a header
   named `X-BarnCRM-Token` holding the token. Use the address ending in `?token=` only for an app
   that cannot send headers: an address can be written to the app's logs.
4. Paste an example of the app's post into the recipe's sample data, so value paths such as
   `trigger.amount` are offered, then build the steps, test and publish.

| Setting | Default | What it does |
|---|---|---|
| Event Id | Blank | A value path to the post's own id, such as `trigger.id`. When the app sends the same post again, it is answered as before and not run twice. |
| Reply Status | 202 | 200 or 202, sent to the app at once. |
| Reply Body | `{"received": true, "reference": "{reference}"}` | Fixed JSON, at most 4,000 characters. `{reference}` becomes the run's reference, which Run History shows, so the app and BarnCRM can be matched. It can never hold a record or a result, because nothing has run yet. |
| Challenge Field | Blank | For an app that confirms a new address by sending a value and expecting it back: the name of that field (in the posted JSON or the address). Its value is sent back as plain text. |
| Webhook Hourly Cap | 500 | 1 to 5,000 posts kept in any hour. More are refused with 429, which apps treat as "try again later", and one Error Log warning an hour names the recipe. |

**What the receiver refuses, with an empty answer:** a post with no token, a wrong token or a
recipe never published (404, nothing kept); a body over 131,072 characters (413); a body that is
neither JSON nor form fields (415, or 400 when unreadable); a post past the hourly cap (429). A
Paused recipe still keeps posts, up to its cap, and runs them when you select **Resume**. While
BarnCRM Integration Builder is turned off in BarnCRM Settings, Modules, every post is answered 404 and
nothing is kept; the app's own retries decide whether it is sent again.

**Keep a stolen token from doing harm.** Anyone with the token can post data, so a post is
untrusted: it can only do what the recipe's steps do, and a value holding a Salesforce merge
field fails any step that would send it. When the app has an API, prefer **fetch back**: make
the first step a **Call an App** GET over a connection to that app, using the post's id in the
path (such as `/orders/{id}` with `trigger.id`) or, when the post carries the item's own API
address (such as Eventbrite's `api_url`), **Address From the Data**. The recipe then writes what
the app itself says, not what was posted. Apps that insist on a signed handshake (such as Zoom)
cannot use a webhook recipe; use a Schedule recipe that calls the app instead.

### The Recipe Clock

Schedule, Record Change and App Poll recipes need no person to start them. Each Run As lane (the
Automated Process user, or the integration user) has a heartbeat that starts every 5 minutes
while the lane has work: it starts each recipe that is due and the runs waiting for a retry. It
runs as the lane's identity, so it never stops because someone left. The nightly **Integration
Builder Cleanup** step (see [Nightly Jobs](nightly-jobs.md)) restarts a heartbeat that stopped
and deletes old runs (see [Run History](#run-history)).

**Recipe Clock** (on the Recipes tab) shows each lane, whether it has work and whether its
heartbeat is going, with:

- **Pause All Recipes**: the clock and the runners stop starting runs, org-wide, until you turn
  it off. It takes effect the moment you switch it (there is no Save, and it is not a
  BarnCRM Settings row), and only Integration Builder managers can switch it. The integration user you
  choose on this page is kept the same way. Queued runs wait; Test runs from the editor still run. BarnCRM's own pause in
  [Automation Control](automation-control.md) pauses recipes too.
- **Restart Clock**: starts the heartbeat of each lane with work. Org Checkup sends you here
  when a lane stopped.

### Then: the Steps

Each step has a short name of letters, digits or underscores (such as `findDonor`). A later step
reads an earlier step's result, or the run's own data, by a **value path**:

| Value path | What it reads |
|---|---|
| `trigger.email` | The `email` value of the data the run started with (Run Now JSON, or the flow's Data). |
| `trigger.recordId` | The record Id a flow passed. |
| `steps.findDonor.records[0].Id` | The first record a Record Finder step found. |
| `steps.makeGift.id` | The record a Create or Update step saved. |
| `steps.askApp.body.id` | A value in the JSON an app answered with. |
| `loop.item.email` | Inside a For Each: the `email` value of the item being worked on (`loop.index` is its place, from 0). |
| `steps.reshape.fullName` | A value of the data a Change Data step built. |

| Step | What it does | What you choose |
|---|---|---|
| Find Records | Runs a saved Record Finder query (see [Record Finder](find.md)), up to 200 records. | The saved query; a value path for any of its conditions; whether to stop the run as Skipped when nothing is found. |
| Create a Record | Builds one record through a saved record map (see [Field Mapper](mapper.md)) and inserts it. | The map; the value path it reads (blank is the run's data). |
| Update a Record | Builds the map's fields and updates the record whose Id the value path gives. | The map; the record Id's value path; the value path it reads. |
| Create or Update a Record | Finds the existing record through the map's **Match** (by record Id, a field or an external Id) and updates it, or creates one. | The map; the value path it reads. |
| Call an App | Sends one request over a connection and keeps the app's answer. | The connection; GET, POST, PUT, PATCH or DELETE; the path after the connection's base URL, such as `/contacts/{id}`; a value for each `{slot}`; query parameters; extra headers; a body map (a map that builds JSON) and the value path it reads; the status codes that count as success (blank is any 2xx); whether a 404 is all right. Or, in place of the path, **Address From the Data**: a value path to a full address on the connection's own host, for fetch back. |
| Send to Webhook | Posts JSON to another app's webhook over a connection and keeps the app's answer (see [Sending Data Back](#sending-data-back)). | The connection; a path (blank posts to the connection's own address) or **Address From the Data** for a callback address the app sent; extra headers; the body map and the value path it reads; the status codes that count as success. |
| Load Rows with an Import Template | Hands rows to Super Importer with one of its templates, runs the dry run, and commits only when the dry run is inside the limits you set. See [Scheduled Imports](#scheduled-imports-load-rows-with-an-import-template). | The template; the value path that holds the rows; Most Rows, Most Rejected Rows, Most New Records and Most Updated Records. |
| If | Runs its **Then** steps when its conditions hold, otherwise its **Otherwise** steps. | Up to 10 conditions (value path, operator, value), all or any. An If can hold one more If, no deeper. |
| Stop | Ends the run as Succeeded, Skipped or Failed, with a message. | The outcome and message. |
| For Each | Runs its own steps once for each item of a list, such as the records a Record Finder step found or a list an app sent, up to 1,000 items. | The value path of the list; the steps to run, which read the item as `loop.item`. A For Each cannot hold another For Each, a Wait or a Load Rows step. |
| Wait | Pauses the run, then carries on with the next step. | A number and minutes, hours or days: 5 minutes to 30 days. The recipe clock wakes the run, so a wait can end up to 5 minutes late. |
| Change Data | Builds new data from the run's data through a saved map that builds JSON (see [Field Mapper](mapper.md)), for later steps to read. Writes nothing. | The map; the value path it reads (blank is the run's data). |

A retried For Each carries on at the item and step that failed and never repeats an item that
finished. Run History shows one line for the For Each with the number of
items, and a line for any step inside that failed. The results of the steps inside a For Each can
be read only inside it, for the item being worked on. A waiting run shows **Waiting** on Run
History with the time it carries on, and does not use a retry.

A recipe holds at most 25 steps. Records created by a recipe are owned by the **Owner of New
Records** you choose on the recipe, or by the Automated Process user when blank.

**How Call an App keeps your keys safe.** Every request goes through the connection, to a path
that must start with one `/` and cannot hold `//`, `@`, `\`, `?`, `#`, a `..` folder or spaces, so
a recipe can never reach another host, and a `{slot}` or query value cannot add a path segment or
a parameter. Authorization and the other sign-in headers come from the connection, never from a
step: a header whose name looks like a sign-in header (with key,
token, secret, auth, password, signature or session in it) cannot hold a typed value, only a
value from the trigger or an earlier step, and Save says so. Any value that holds a Salesforce merge field (an opening
brace followed by an exclamation mark), whether typed in the recipe, sent by an app or read from a
record, fails the step and nothing is sent: a recipe can never make Salesforce insert a key.
The same rules hold for Send to Webhook. An **Address From the Data** is used only when it is
`https`, holds no user name, is on the connection's exact host and port and starts with the
connection's own path; only its path and query are sent, through the connection. Any other
address, such as `https://api.example.com.attacker.net` or `https://api.example.com@attacker.net`,
fails the step and nothing is sent.

### Sending Data Back

A recipe sends data back to an app in two ways:

- **At once, to the app that posted:** the webhook's reply (see
  [Webhooks: Data Sent In](#webhooks-data-sent-in)): a fixed status and body with the run's
  reference. Nothing the recipe works out can go in it, because the steps have not run yet.
- **After the steps run, through a connection:** **Send to Webhook** posts JSON built by a body
  map to the app's webhook (a Secret URL connection for an address that is itself the secret,
  such as a Slack incoming webhook or a Microsoft Teams Workflows address; a Generic REST
  connection otherwise). When the post carried a reply address (such as `response_url`), set
  **Address From the Data** to it, with a connection to that app's host. **Call an App** can also
  update the item that started the run through the app's API. These steps run when the runner
  reaches them, normally within a minute of the post, and are retried like any call.

### Scheduled Imports: Load Rows with an Import Template

Use this step for an import that should happen on its own, such as a sign-up list loaded every
morning. Put it in a recipe whose **When** is a Schedule, after the step that fetches the rows
(usually Call an App). The step loads the rows exactly as Super Importer loads an uploaded file:
the template's columns, matching, transforms, lookups and rejections, the journal and Undo are
all the same. The difference is that nobody is watching, so the step commits only when the dry
run looks the way you expect.

**What you choose:**

| Setting | Default | What it does |
|---|---|---|
| Import Template | none | An active Super Importer template (a template that deletes records by file cannot be used). Build and try it on a file in Super Importer first. |
| Rows | `trigger.rows` | The value path that holds the rows, such as `steps.callApp1.body.values`: a list of records keyed by column name, a list of lists whose first list holds the column names (a Google Sheets range), or CSV text with a header row. |
| Most Rows | 1,000 | 1 to 4,000. When more rows arrive, nothing is loaded and the run fails. |
| Most Rejected Rows | 0 | The dry run may reject at most this many rows. |
| Most New Records | 1,000 | The dry run may create at most this many records. |
| Most Updated Records | 1,000 | The dry run may update at most this many records. |

**What happens on each run:**

1. The step reads the rows, creates a Super Importer data job named "Recipe <name>, run <run>",
   stages the rows and starts the dry run. The run shows **Waiting**; the recipe clock looks
   again every 5 minutes. Waiting here uses none of the recipe's Retry Attempts.
2. When the dry run finishes inside every limit, the step starts the commit and waits again.
3. When the commit is complete, the step ends with the counts (rows, created, updated,
   rejected) in Run History, and the records it wrote count in **Records Written**.

**When a limit is crossed,** nothing is committed. The run fails with a message such as "The dry
run of data job IB-000123 would reject 12 rows, more than the limit of 0 set on this step". The
data job stays a finished dry run on Super Importer: open it there, check the rejected rows, and
select **Commit** if it is right, or fix the source and select **Retry** on the run, which loads
the rows again as a new data job. A failed run writes one Error Log entry, so the Error Log digest
tells you.

**Who loads the rows.** The recipe's identity (the Automated Process user, or the integration
user) stages and commits, with Super Importer's own permission checks, so it needs **BarnCRM
Admin** (the Manage BarnCRM Settings permission) in **Recipe Access** whatever Run As says; Publish
refuses the recipe when it cannot create data jobs. The data job shows that identity as who
committed it; you can still correct and retry its rejected rows on screen and undo it from Super
Importer, as with any import.

**Test** reads the rows from the sample data and shows the template, the number of rows and the
limits, without staging anything.

### Run As

| Run As | What the steps may do |
|---|---|
| BarnCRM Automation (the default) | What the Recipe Access sets allow, with field-level security and sharing. Publish checks every record map against those sets and refuses a map whose object or fields they do not grant. |
| System | Everything, without permission or sharing checks. Choosing it asks you to confirm; who chose it and when are shown on the recipe, and Org Checkup lists every System recipe. Use it only when Recipe Access cannot be widened. |
| Integration User | What the user you choose in **Integration User** may do, with field-level security and sharing. Use it when an app or your audit needs records changed by a named user, or when a recipe needs access the Automated Process user cannot hold. Publish checks every record map against that user's access. |

BarnCRM Automation and System run as the Automated Process user; Integration User runs as the
user you choose. Who started a run never matters.

**System needs a full administrator** (Modify All Data, or Customize Application and Assign
Permission Sets). Only such a person can choose System, publish or roll back a System recipe, or
test its draft; anyone can take System away by choosing another Run As. The same rule holds for
changes made through the API (the Automation Control row **Recipe: System only by an
administrator**, which always runs). An Integration Builder admin who is not a
full administrator is not offered System and still builds, publishes and runs BarnCRM Automation
recipes.

### Integration User

Setup cannot choose the user Integration User recipes run as, so BarnCRM writes that choice for
you:

1. Create or pick a user for recipes only, such as "BarnCRM Integration", with a Salesforce
   license that lets it edit what your recipes write. Give it the permission sets your
   Integration User recipes need, and nothing more: a System Administrator, or a user holding
   Modify All Data or View All Data, is refused. Keep it active. Choosing the user needs BarnCRM
   Integration Builder Admin and a full administrator (Modify All Data, or Customize Application and
   Assign Permission Sets), since recipe writes are recorded as that user; for anyone else the
   card is read only.
2. On **Integration Builder**, open **Recipes**, then **Recipe Clock**. Under **Integration User**,
   choose the user and select **Save User**. BarnCRM saves the choice org-wide through the org
   connection (set up as in [Creating a New Field From an Import](import-new-fields.md)), and
   gives the user **BarnCRM Connections**, taking it from the user chosen before unless that user
   is an Integration Builder admin.
3. In Setup, open **Platform Events**, then **Integration Builder Start User**. Under **Subscriptions**,
   select **Suspend** on the trigger's row, then **Resume**. The new user takes effect at once.
4. Back on Recipe Clock, the card shows **Confirmed** once a job has run as the user.

Integration User recipes can be chosen only while a user is chosen and active. When the user is
deactivated, those recipes stop: Org Checkup reports **Integration User Inactive** with the
recipes it stops. Choose another user, then Suspend and Resume again. Saving with no user clears
the choice. The card shows the last write's job status; a refused write is in the
Error Log, and the user's access stays as it was.

### Run Settings, Retries and Pausing

Each saved recipe has **Run Settings**:

| Setting | Default | What it does |
|---|---|---|
| Retry Attempts | 3 | 0 to 4. A run that failed for a reason that may pass (the app could not be reached, or answered 408, 429, 500, 502, 503 or 504) waits and is tried again from its failed step: after 15 minutes, 1 hour, 4 hours and 12 hours. When the app sends `Retry-After`, the run waits that long instead, at most a day. Test runs are never retried. |
| Pause After Failures | 10 | 1 to 100. A recipe whose runs fail this many times in a row is **Paused by Failures**: it neither polls nor runs, and one Error Log entry says so. |
| Keep Runs Days | 30 | 7 to 365. The nightly step deletes the recipe's finished runs older than this, at most 9,000 a night. Waiting and Queued runs are kept. |
| Ignore Own Changes | On | For Record Change: skip records last changed by a recipe identity. |

**Pause** stops an Active recipe; its queued runs wait. **Resume** makes a Paused or Paused by
Failures recipe Active again, counts its failures from 0, gives a schedule its next time and lets
a Record Change carry on from where it stopped. **Retry All Failed** queues every failed run of
the recipe again from its failed step, up to 200 at a time.

### Test, Publish and Run Now

The editor's buttons, in order: **Save Draft**, **Publish**, **Roll Back**, **Discard Draft
Changes**, **Export Recipe** and **Delete**; Test and Run Now have their own sections below.

1. **Save Draft** keeps your changes without affecting the published recipe. A draft is checked
   on every save: step names, value paths, Call an App paths and headers, and merge fields.
2. **Test** runs the draft once on the sample data in **When** (or on a record Id you enter).
   Create and Update steps save nothing: Run History shows the fields each would write. Call an
   App sends only GET requests unless you tick **Send requests for real**: other methods show the
   request they would send.
3. **Publish** checks the draft again, checks each connection has a key and callouts on, each
   map exists and fits its step, and, for BarnCRM Automation, each record map against Recipe
   Access. Then the draft becomes the published version, the version number goes up and the
   recipe is **Active**.
4. **Run Now** queues a run of the published version with the JSON you paste (blank is `{}`).
   Runs start within moments and appear on **Run History**. Run Now and Test on an Integration
   User recipe are refused while no integration user is chosen and active, since the run could
   never start.

Test runs only the first item of a For Each and does not wait at a Wait step.

Delete removes a recipe and its runs.

### Versions: Roll Back and Discard Draft Changes

Each Publish keeps the version it replaces. **Roll Back** puts that version back: it is checked as
Publish checks a draft (connections, maps, access), becomes the published version with the next
version number, and the version it replaced is kept in turn, so selecting Roll Back again returns
to where you were. Your draft is not changed by Roll Back. **Discard Draft Changes** throws away
the draft's unpublished changes and starts the draft again from the published version. Both ask
before they act.

### Export Recipe

**Export Recipe** saves the recipe as a JSON file, to import in another org (a sandbox to
production, for example). It holds the published version (the draft when the recipe was never
published), with the names of the maps, import templates and connections it uses, so the other
org can find its own. It never holds a key, a Run As choice, an owner, runs or the sample data
under **When**.


### Limits

A run pauses when it needs to (before calling an app after writing records, or near Salesforce's
limits) and continues where it stopped; a step that already ran is never run again. A run's
data, kept between steps, is limited to about 130,000 characters, which also
bounds the rows one Load Rows step can take from an earlier step; larger loads belong in Super
Importer. A Find Records, Call an App, Send to Webhook or Change Data step whose results alone
would pass about 125,000 characters fails with a plain message instead: find fewer records, or
ask the app for less. A run waiting for a retry that continues after you publish a new version
runs the new version, and its steps say so.

## Templates and Moving Recipes

The **Templates** tab imports two kinds of JSON file, chosen from your computer or pasted:

- **A template** for an app (from the BarnCRM website or repository, or one you wrote): the
  app's connection settings and ready-made recipes.
- **A recipe file** made by **Export Recipe** in another org.

BarnCRM ships no templates and keeps none: nothing is stored when you import, and the file is not
kept. Only the connection and the recipes you then save stay in your org.

**What import checks.** A file is refused, and nothing is offered, when it:

- holds a Salesforce merge field (an opening brace followed by an exclamation mark) anywhere;
- holds anything that looks like a key, token, password or secret address, or a Bearer or Basic
  sign-in value (a template never carries one: you paste the key yourself);
- tries to set a sign-in header or turn on formulas in a request (only BarnCRM's four built-in
  sign-in kinds are used);
- has a base address that is not `https`, or a recipe with a problem Save would refuse;
- needs a BarnCRM module or object your org does not have (the message names it).

Then the checks Publish makes run on each recipe, and what they find is listed as what to fix
before you publish.

**Importing a template.** Select **Import** and review what the template offers:

1. **Create Connection** opens **New Connection** filled in with the template's name, sign-in
   kind, header name and address. The address's host is locked to the template's: you type only
   the parts it asks for (such as a data center), checked against the template's pattern. Paste
   your key and save as for any connection, then do [The One Setup Step](#the-one-setup-step).
2. **Open as Draft** opens each of the template's recipes in the recipe editor as a new, unsaved
   draft. Each blank you must fill (the connection of each Call an App step, a map or an import
   template this org does not have, a path slot) is highlighted on its step. Fill them, then
   **Save Draft**, **Test** and **Publish**.

**Importing a recipe file.** BarnCRM matches each map, import template and connection the
recipe names by name (a connection by its label) in this org. Anything without a match is left
blank and highlighted. **Open as Draft** opens the recipe as a new draft; it is saved only when
you select **Save Draft**, with **BarnCRM Automation** as its Run As (choose another after
saving). An imported recipe never starts running by itself: it is a draft until you publish it.

**Writing a template.** A template is one JSON object. This one offers a Mailchimp connection whose data center is typed, or read from the end
of the key at saving, and one recipe:

```json
{
  "key": "mailchimp",
  "label": "Mailchimp",
  "version": 1,
  "auth": { "kind": "BasicAuth", "params": [{ "name": "Password", "label": "API key" }] },
  "baseUrl": "https://{dc}.api.mailchimp.com/3.0",
  "urlParams": [
    { "name": "dc", "label": "Data center", "pattern": "^[a-z]{2}[0-9]{1,3}$", "fromParam": "Password", "after": "-" }
  ],
  "check": { "method": "GET", "path": "/ping" },
  "actions": [
    { "key": "upsertMembers", "label": "Add or update subscribers", "method": "POST", "path": "/lists/{listId}" }
  ],
  "recipes": [
    {
      "name": "Add New People",
      "draft": {
        "version": 1,
        "trigger": { "kind": "manual" },
        "steps": [{ "id": "send", "kind": "callApp", "action": "upsertMembers" }]
      }
    }
  ]
}
```

A Call an App step that names an `action` gets the action's method, path and query on import,
with each path slot left to fill. `auth.kind` is one of `ApiKeyHeader` (with `headerName`),
`BearerToken`, `BasicAuth` or `SecretUrl`. A key `requires` lists the objects the recipes need.
`check.path` is kept with the connection you create, for Check Connection. In an App Poll
trigger, the query value `{{watermark}}` becomes `trigger.watermark`, the stamp of the newest
item already seen; any other `{{...}}` value is refused. Template `pollers`, `webhook`, and an
action's `inputs` and `body` are not imported: a template holding them is refused with the part
named, so set that part up on the recipe after import instead. An optional `backup` part
(`method`, `path`, `headers`) makes the connection you create the
[Backup Destination](#backup-destination); a template with one may leave `baseUrl` empty, so you
type your storage's own address.

## Backup Destination

Backup Sets and Archive by Query can send each CSV file they save to storage your organization
owns, outside Salesforce, through one connection: the **Backup Destination**. The key stays in
the connection; BarnCRM keeps only how to send (method, path and extra headers), none of it
secret. See [Backup Sets](backup-sets.md#sending-backups-off-platform) for choosing it on a set.

**What storage works.** Any HTTPS service that accepts a file by PUT or POST through a
connection. Salesforce adds the sign-in to every request; BarnCRM never reads a key. Each service
below has an example template in the repository's `docs/connector-templates/` folder (import it
on the Templates tab; nothing is preloaded):

| Service | Sign-in | Template | Where the file name goes |
|---|---|---|---|
| WebDAV folder (Nextcloud, ownCloud, most NAS boxes) | Basic, with an app password | `webdav-backup-folder.json` | Path: PUT `/{file}` |
| HTTPS endpoint with a key header | API Key in a Header | `https-put-with-key-header.json` | Path |
| Amazon S3 | AWS Signature Version 4 | `amazon-s3-backup.json` | Path: PUT `/barncrm/{file}` |
| Google Drive | OAuth 2.0, made in Setup | `google-drive-backup.json` | Upload Metadata: POST `/upload/drive/v3/files?uploadType=multipart` |
| Microsoft OneDrive or SharePoint | OAuth 2.0, made in Setup | `onedrive-backup.json` | Path: PUT `/v1.0/me/drive/root:/BarnCRM-Backups/{file}:/content` |
| Dropbox | OAuth 2.0, made in Setup | `dropbox-backup.json` | `Dropbox-API-Arg` header: POST `/2/files/upload` |
| Azure Blob Storage | OAuth 2.0 (Microsoft Entra ID), made in Setup | `azure-blob-backup.json` | Path: PUT `/<container>/{file}` |

Not supported: a secret in the address's query (an Azure SAS token, an S3 presigned URL) or an
Azure shared key, since the destination's settings are not kept as a secret: a path may end only
with a fixed `uploadType` query. Use the OAuth route for Azure instead.

`{file}` is the part's title, such as `Contact Backup 2026-11-21 part-1.csv`. In the path it is
URL-encoded; in a header value or the Upload Metadata it is escaped for JSON, as Dropbox requires.

**Step by step.**

1. Create a connection to the storage (see [Creating a Connection](#creating-a-connection)), or
   import a template whose `backup` part fills the next step for you. Use an account or app
   password that may only write to the backup folder.
2. Do [The One Setup Step](#the-one-setup-step) and select **Check Connection**: that also gives
   you the BarnCRM Connections permission set the send needs.
3. Under **Backup Destination** on the Connections tab, select **Set Destination**. Choose the
   connection, the method (PUT for WebDAV), and the path: what follows the connection's address,
   with `{file}` where the file name goes, such as `/barncrm/{file}` (no `..` folders). Add any
   fixed header the service needs, one a line as `Name: value` (at most five; never a key, so a
   value may not start with `Bearer` or `Basic`); a `Content-Type` line replaces `text/csv`.
   **Upload Metadata** is for Google Drive only, and its names may not look like a sign-in (key,
   token, secret and so on). Select **Save Destination**. For S3 and the OAuth services, follow their sections below instead.
4. Assign the **BarnCRM Connections** permission set to the user the nightly jobs run as, so
   scheduled Backup Sets can send. Until a sender holds it, the destination says so.
5. On Data Manager, open **Backup Sets**, select **Edit Schedule** on a set and choose **Files
   and backup destination** under **Save To**; or, on Archive by Query, tick **Send the file to
   your backup destination before deleting**.

Each file is one request: `Content-Type: text/csv`, the CSV as the body, at most 120 seconds. Any
2xx answer counts as sent; anything else is a failure that names the status, written to the
Error Log and the run's log, and the file is sent again by the next nightly run. A refused send
usually means a wrong path or a connection that may not write to that folder: check both. With
Upload Metadata, each request holds the file more than once, so archives and Backup Sets save
smaller parts (about 1.5 million characters instead of 3 million) while it is set. Only one
connection is the destination: saving another replaces it. **Stop Using** leaves none; deleting
the connection does the same. Retention at the storage is the service's own: BarnCRM never deletes
anything there.

Parts are at most 3,000,000 characters (about 3 MB for plain text), within every listed
service's single-request upload limit.

### Amazon S3

1. In AWS, create a bucket whose name has no dots, and an IAM user whose only permission is
   `s3:PutObject` on `arn:aws:s3:::<bucket>/barncrm/*`. Create an access key for it. Use the
   bucket's lifecycle rules for how long backups are kept.
2. On the Templates tab, import `amazon-s3-backup.json` and select **Create Connection**. Type
   the bucket name and region (such as `us-east-1`), the **Access Key ID** and the **Secret Access
   Key**, then create it. Salesforce signs each request with the key pair, and the Backup
   Destination is set to PUT `/barncrm/{file}`.
3. Do [The One Setup Step](#the-one-setup-step). **Check Connection** asks for the bucket's
   address, which a key that may only write answers with 403: that is expected. Run one Backup
   Set to confirm a file arrives.

If your org refuses to create the credential, create it in Setup instead: an External
Credential with Authentication Protocol **AWS Signature Version 4**, Service `s3`, your region
and a named principal called `AwsSigV4` holding the key pair; and a Named Credential of the same
name, which must start with `BarnConn_`, with the bucket's address as its URL and **Generate
Authorization Header** on. BarnCRM then lists it like any other connection.

### OAuth Connections Made in Setup

Google Drive, OneDrive, SharePoint, Dropbox and Azure Blob Storage sign in with OAuth 2.0, which
needs a sign-in page in a browser. Salesforce does that in Setup and then holds and refreshes the
tokens; BarnCRM never sees them. The steps are the same for each service; the table after them
has each one's values.

1. **Register an app with the service** (its developer console) and note its client ID and
   client secret. Leave its redirect address for step 2.
2. In Setup, open **Auth. Providers** and select **New**. Choose the provider type from the
   table, enter the client ID, client secret, the authorize and token endpoints, and the scopes,
   and save. Copy the **Callback URL** Salesforce shows into the service app's redirect
   addresses.
3. In Setup, open **Named Credentials**, then **External Credentials**, and select **New**. Name
   it `BarnConn_` and a short word (such as `BarnConn_dropbox`); Authentication Protocol **OAuth
   2.0**, Authentication Flow Type **Browser Flow**, the Auth Provider from step 2 and the scope.
   Add a principal named exactly `OAuth`, of type Named Principal. Save, then on the principal
   choose **Authenticate** and sign in to the service with the account that owns the backup
   folder.
4. On the **Named Credentials** tab select **New**. Use the same name as the External
   Credential, the service's URL from the table, the External Credential from step 3, and turn on
   **Generate Authorization Header**. Leave formulas in headers and body off. Enable callouts.
5. Back on Integration Builder's Connections tab the connection appears with **OAuth 2.0 (Made in
   Setup)**. Select **Check Connection** once: that adds its principal to the BarnCRM
   Connections permission set.
6. On the Templates tab, import the service's template and select **Create Connection**. Nothing
   is created: the **Backup Destination** form opens with the template's settings. Choose the
   connection, adjust the settings as the table says, and select **Save Destination**.

| Service | Auth Provider | Scope | Named Credential URL | After importing |
|---|---|---|---|---|
| Google Drive | Google | `https://www.googleapis.com/auth/drive.file` | `https://www.googleapis.com` | Replace `FOLDER_ID` in Upload Metadata with the folder's ID (the end of its Drive address). |
| OneDrive or SharePoint | Microsoft Access Control Service, or OpenID Connect with your tenant's endpoints | `Files.ReadWrite offline_access` | `https://graph.microsoft.com` | For a SharePoint library, change `/me/drive` in the path to `/sites/<site ID>/drive`. |
| Dropbox | OpenID Connect, with Dropbox's authorize (`https://www.dropbox.com/oauth2/authorize?token_access_type=offline`) and token (`https://api.dropboxapi.com/oauth2/token`) endpoints | `files.content.write` | `https://content.dropboxapi.com` | Change `/BarnCRM-Backups` inside the `Dropbox-API-Arg` header to another folder if you want. |
| Azure Blob Storage | Microsoft Entra ID (OpenID Connect with your tenant's endpoints); or the External Credential's OAuth 2.0 **Client Credentials** flow, with no Auth Provider | `https://storage.azure.com/user_impersonation offline_access` (browser flow) or `https://storage.azure.com/.default` (client credentials) | `https://<account>.blob.core.windows.net` | Replace `barncrm-backups` in the path with the container. Give the signed-in user or app the **Storage Blob Data Contributor** role on that container only. |

An OAuth connection has no **Replace Key**: to sign in again, open its External Credential in
Setup and choose **Authenticate** on the principal. **Delete** removes the Named and External
Credential you made.

## Run History

**Run History** lists the latest 50 runs, newest first, with the recipe, status (Received,
Queued, Running, Waiting, Succeeded, Skipped, Failed), what started it (Manual, Flow, Test, Schedule,
Record Change, Webhook, App Poll), Run As, version, records written, the failed step and, for a Waiting run,
when it is tried next. A webhook run also shows the reference its app was given. Open a run to see each step: its outcome, how long it took, the
records it wrote, the app's status code and, for a failed Call an App, the first 2,000 characters
of the app's answer. A Test run also shows what each step would have written or sent, and a
retried run how many times it was tried again. No request header and no key is ever kept.
**Running** means the run is picked up for the next job; if that job stops unexpectedly, its
runs are marked Failed with the reason and can be retried.

**Retry** (BarnCRM Integration Builder Admin only) queues a failed run again from its failed step: steps
that already succeeded are not repeated. Each failed run also writes one Error Log entry naming
the recipe, run, step and plain message, never the request. The nightly step deletes finished
runs older than each recipe's **Keep Runs Days**.

### Erasing a Person

A run keeps what it received, what its steps found and its step log, so it can hold a person's
details. When someone erases a person (see [Erase a Person](erase-a-person.md)), every run whose
data names the person's record Id or one of their email addresses (as a whole address, ignoring
capitals) is deleted in the same erasure, whoever erases and whatever their Integration Builder access, and
listed in the preview and on the Erasure record as Deleted Integration Builder Runs. Recipes are kept: they
are your settings. A run's reference goes with it. When 2,000 or more runs may name the person,
the erasure is refused, so none is left behind: lower **Keep Runs Days** on the recipes
that handle the person, let the nightly cleanup run, and erase again. A recipe's own sample data
is not searched: keep real people's details out of samples.

## Flow Actions

Two Flow actions appear under **BarnCRM** in Flow Builder:

| Action | Inputs | Outputs |
|---|---|---|
| Run a BarnCRM Integration Builder Recipe | Recipe Name (an Active recipe), and optionally Record Id, Record Ids and Data (JSON). The steps read them as `trigger.recordId`, `trigger.recordIds` and `trigger.data`. | Queued, Run Id, Message. |
| Apply a Saved Map | Map Name (a record map), and Source Record Id or Data (JSON), and optionally Record Id to Update. | Record Id, Action (created, updated or skipped), Message. |

**Run a BarnCRM Integration Builder Recipe** only queues the run: the recipe runs moments later as its own
Run As, never as the person whose flow started it, so the flow needs no access to the recipe and
the recipe gains none from the flow. **Apply a Saved Map** saves at once as the person running
the flow, with their own access: it updates the record given, or finds the record through the
map's Match, or creates one.

Because the recipe runs with its own identity, the action checks who is asking before it
queues anything, whoever built the flow or agent topic it sits in:

- **A recipe whose Run As is System** is queued only when the person running the flow holds the
  **Manage BarnCRM Integration Builder** permission (in the BarnCRM Integration Builder Admin
  permission set). For anyone else Queued is false and Message says so. To let everyone who runs
  the flow start the recipe, choose BarnCRM Automation or Integration User as its Run As.
- **For any other Run As**, the record Ids given (Record Id and Record Ids) are checked against
  what the person running the flow can see, and the ones they cannot read are left out before
  the run is queued. The run is still queued; Message says how many records were left out. A
  System recipe started by a holder of the permission gets every record given.

## Where Used

**Where Used** (see [Where Used](where-used.md)) lists recipes whose Find steps or Record Change
trigger name the field or object you ask about, and the Field Mapper warns before you change a map a
recipe links.

## Common Mistakes

**The connection shows Callouts Off.** Salesforce turns callouts off for every new Named Credential, and only Setup can turn them on. In **Setup**, **Named Credentials**, edit the connection, tick **Enabled for Callouts**, save, and select **Check Again**. A recipe will not publish until it is done: `The connection ... is not ready: it needs a key and its callouts turned on. Fix it on the Connections tab, then publish.`

**The connection shows Access Missing.** BarnCRM could not add it to the **BarnCRM Connections** permission set. In **Setup**, **Permission Sets**, **BarnCRM Connections**, **External Credential Principal Access**, **Edit**, add the connection's principal, save, and select **Check Again**.

**`Key refused: the app answered with status ... Replace the key.`** The app answered 401 or 403. Create a fresh key in the other app and use **Replace Key**. A run that meets the same refusal says `The app refused the key (status ...). Replace the key on the Connections tab.`

**`A recipe uses this connection. Take it out of every recipe first, then delete it.`** Delete is refused while a published recipe or a draft names the connection. Remove it from each recipe, then delete.

**`The new address must keep the same host. To use another host, create a new connection.`** A saved connection never changes its host. Create a new connection and delete the old one once no recipe uses it.

**A record step is refused: `The recipe is not allowed to do this. Check Recipe Access, or the permission sets it gives.`** Recipes run as the Automated Process user, so they need **Recipe Access**. Open Recipe Access on the Recipes tab, tick the permission sets the recipe needs and select **Save Access**.

## Access

| Permission set | Gives |
|---|---|
| BarnCRM Integration Builder Admin | The Integration Builder tab (in BarnCRM Admin Console), Manage BarnCRM Integration Builder, and every recipe and run. Give it only to system administrators: whoever holds it decides where your data goes. Choosing System, saving Recipe Access and choosing the integration user also need a full administrator (Modify All Data, or Customize Application and Assign Permission Sets). |
| BarnCRM Integration Builder Viewer | The Integration Builder tab (in BarnCRM Admin Console), to see recipes and Run History without changing them. The Connections tab tells a Viewer that Integration Builder admins manage connections. |
| BarnCRM Integration Builder Webhook Guest | For a Site's guest user only: the webhook receiver and nothing else (no object, record, connection or key). Org Checkup's **Give Guest Access** assigns it. |
| BarnCRM Connections | Created by BarnCRM in your org, not part of the package. It holds each connection's principal access and is given only to Integration Builder admins when they create or check a connection, to the Automated Process user when you save Recipe Access, and to the integration user when you choose it. Do not add other permissions to it: Org Checkup warns when it holds anything else. |

## Org Checkup

With the module installed, Org Checkup reports:

- connections whose callouts are still off in Setup;
- connections missing from the BarnCRM Connections permission set;
- keys replaced in the last 7 days, by connection;
- the BarnCRM Connections permission set holding anything other than connection access;
- every recipe that runs as System, with who chose it and when;
- Active BarnCRM Automation recipes while Recipe Access has never been saved;
- a lane with Schedule, Record Change or waiting runs whose heartbeat is not going, with **Open
  Integration Builder** to restart it;
- **Integration User Inactive**: Active Integration User recipes while no user is chosen or the
  user is inactive (an error), or the user lacks BarnCRM Connections (a warning);
- runs Queued for more than 30 minutes, for example after a subscriber change not yet applied
  with Suspend and Resume;
- recipes Paused by Failures, and Active recipes whose Owner of New Records is inactive;
- Pause All Recipes on.

While a published recipe receives webhooks, the Site and its guest access are checked once for
every module, as [Public Site](public-site.md) shows.

## Removing It

Delete each recipe, then each connection, on **Integration Builder** first, so no credential is left
in Setup, then uninstall the module from the [Module Manager](module-manager.md). Delete the
**BarnCRM Connections** permission set in Setup afterwards if you no longer need it, and remove
the Recipe Access sets from the Automated Process user if you want them gone. Before
uninstalling, save **Integration User** with no user, so that choice is removed, and
remove **BarnCRM Integration Builder Webhook Guest** from each Site guest user that holds it.
