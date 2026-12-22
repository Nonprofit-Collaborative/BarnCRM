# Getting Started

Scripts for Getting Started (Turn On BarnCRM and the steps after it), sample data load and removal, and the in-app tips. Setup detail: [Getting Started](../admin-guide/getting-started.md).

Before you start: an org from [Before you test](before-you-test.md), with every module deployed and sample data loaded unless a script says otherwise. T-GS-01 and T-GS-02 need fresh orgs of their own, because Turn On BarnCRM holds the automation only until it is first clicked.

With Fundraising installed Getting Started has six steps; with Core alone it has five and every step after **Households** moves up by one. Step numbers below are the six-step ones.

## T-GS-01: Turn On BarnCRM, Every Feature On

**Purpose:** confirm the automation is held until an admin clicks Turn On BarnCRM, that the test save runs first, and that non-admins are not offered the checklist.
**Prerequisites:** a new Person Accounts org (`scripts/org/create-scratch-org.sh person-accounts <alias>-gs1 --days 7 --no-sample-data`) whose BarnCRM home page has never been opened. A staff user in it with the **BarnCRM_Staff** permission set assigned from the CLI ([Test users](before-you-test.md#test-users)).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open **Contacts** and create `Hold Test`. Open the contact. | No household is made: the automation is held until Turn On BarnCRM. |
| 2 | As staff, open the **BarnCRM Console** app, **BarnCRM Home**. | No **Getting Started** card. Staff sees **Welcome to BarnCRM** and **Quick Links**. |
| 3 | As admin, open the **BarnCRM Console** app, **BarnCRM Home**. | A **Getting Started** card, "0 of 6 steps done", with step 1, **Turn On BarnCRM**, open. "Checking that Salesforce accepts BarnCRM's settings saves." shows for a few seconds, then goes. |
| 4 | Read step 1. | "This step finishes when you click Turn On BarnCRM." A **Show Nonprofit Modules** checkbox, ticked, with a help icon. **What should BarnCRM turn on?** with eight ticked boxes: **Data Manager**, **Duplicate Manager**, **Governance Hub**, **Households**, **Addresses**, **Relationships**, **Affiliations**, **Preferred Email and Phone**, each with a help icon. "You can turn each one on or off later in BarnCRM Settings." There is a **Turn On BarnCRM** button and a **Skip for Now** button, and no **Next**. |
| 5 | Click **Turn On BarnCRM**. | Step 1 shows **Done** and step 2, **Households**, opens. |
| 6 | Open **BarnCRM Settings**, **People and Households**. | **Turn on households**, **Turn on relationships**, **Turn on affiliations** and **Turn on preferred email and phone** are ticked, and so is every other **Turn on** switch. |
| 7 | Wait a few minutes, then open `Hold Test`. | Hold Test now has a household (the catch-up). |
| 8 | Open **BarnCRM Settings**, **Modules**. | The **Nonprofit Modules** section lists BarnCRM Fundraising and the other nonprofit modules, with **Show Nonprofit Modules** ticked. |
| 9 | In Setup, **Scheduled Jobs**. | **BarnCRM Nightly Jobs** is listed. |

**Cleanup:** None. Delete the org when done (`sf org delete scratch --target-org <alias>-gs1`).

## T-GS-02: Turn On BarnCRM, Choosing Features and Hiding the Nonprofit Modules

**Purpose:** confirm unticked features stay off, ready for [T-SET-08](settings-and-module-manager.md#t-set-08-turn-on-a-feature-left-off), and that Show Nonprofit Modules is reversible.
**Prerequisites:** admin user in another new org, as in T-GS-01 (`<alias>-gs2`), never opened.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Console** app, **BarnCRM Home**. Untick **Show Nonprofit Modules**, **Data Manager** and **Duplicate Manager**. Click **Turn On BarnCRM**. | Step 1 shows **Done**. |
| 2 | Open **BarnCRM Settings**, **Data Manager** and **Duplicate Manager**. | **Turn on Data Manager** and **Turn on Duplicate Manager** are unticked; the other six **Turn on** switches are ticked. Only **Turn on Data Manager** shows on **Import**; the section's other rows are hidden. |
| 3 | Open the app's navigation menu, then the **Data Manager** tab. | **Data Manager** is listed (it comes with the BarnCRM Admin role). The page says "Data Manager is turned off. An administrator can turn it on: Turn on Data Manager, in BarnCRM Settings, Data Manager." An **Open BarnCRM Settings** button opens the **Data Manager** section. |
| 4 | Open **BarnCRM Settings**, **Modules**. | Core and the modules every organization can use; the **Nonprofit Modules** section shows only its **Show Nonprofit Modules** checkbox, unticked, and no nonprofit module rows. The Home page **Modules** card lists no nonprofit module either (none is installed in this org). |
| 5 | Tick **Show Nonprofit Modules**. Reload. | The nonprofit modules are listed again, here and on Home. Nothing was installed. **General**, **Recent Changes** lists the change. |

**Cleanup:** keep this org for T-SET-08, then delete it.

## T-GS-03: The Settings Save Check

**Purpose:** confirm step 1 tells the admin when Salesforce refuses BarnCRM's settings saves, and clears once allowed.
**Prerequisites:** a package install of BarnCRM Core in an org where Setup, **Apex Settings**, **Deploy Metadata from Non-Certified Package Versions via Apex** is off, and Turn On BarnCRM not yet clicked. (In an org deployed from source the check always passes; skip this script there.)

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Console** app, **BarnCRM Home**. | After "Checking that Salesforce accepts BarnCRM's settings saves.", step 1 shows **Turn On One Setting in Setup**: "Salesforce did not accept a test save of BarnCRM's settings, so no setting can be saved yet. In Setup, open Apex Settings, turn on Deploy Metadata from Non-Certified Package Versions via Apex, and save. Then come back here and click Check Again." **Open in Setup** and **Check Again** sit under it. **Turn On BarnCRM** is greyed out. |
| 2 | Click **Check Again** without changing anything. | The same message comes back. |
| 3 | Click **Open in Setup**. | Setup, **Apex Settings** opens in a new tab. Turn the setting on and save. |
| 4 | Back on Home, click **Check Again**. | The message goes and **Turn On BarnCRM** is enabled. |

**Cleanup:** None.

## T-GS-04: Households Step and Moving Around

**Purpose:** confirm the step list, the detection sentence, and that clicking a step, Next and Skip for Now move between steps.
**Prerequisites:** admin user, Person Accounts org, Turn On BarnCRM finished. If the home page shows **Getting Started Complete**, click **Reopen Getting Started**, then **Start Over** under the steps, and confirm (see T-GS-07).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Console** app, **BarnCRM Home**. | A **Getting Started** card listing all six steps, each with a progress ring and a **Done**, **Skipped** or **To Do** badge; step 1 has a check mark and **Done**. Only the first step not done (usually step 2) is open. **Getting Started** shows once, as the card title, and the only count is "{n} of 6 steps done". Step names are in Title Case. There is no **Back** button. |
| 2 | Read step 2, **Households**. | "Your org uses Person Accounts, so BarnCRM tracks household membership with one record per person and everything you have keeps working." (On the platform-only shape: "This looks like a fresh org with no other household model and no Person Accounts, so BarnCRM runs on its own." On the NPSP shape: "NPSP is installed in this org, so BarnCRM builds its own households and leaves NPSP's alone.") Under it the household naming panel and its preview, and "This step is marked done as soon as you save an answer." Nothing asks you to confirm a mode. |
| 3 | Open **BarnCRM Settings**, **People and Households**. | **How people belong to a household** reads the flexible way (one record per person), chosen at install because the org has Person Accounts. |
| 4 | Back on Home, click **Next**. | Step 3 (with Fundraising, the default fund and appeal step; with Core alone, **Access**). |
| 5 | Click **Skip for Now**. | The next step opens. The skipped step shows a warning ring and **Skipped**. |
| 6 | Reload the page. | Getting Started opens on the skipped step again (a skipped step is not finished). |
| 7 | In an org where **Turn On BarnCRM** has not been clicked (see T-GS-01), open step 1. | Step 1 has no **Skip for Now** button and no **Next**; only **Turn On BarnCRM** finishes it. |

**Cleanup:** None.

## T-GS-05: Access and Organization Steps

**Purpose:** confirm a role is given from Getting Started, the organizations sentence shows, and the identity answers land in BarnCRM Settings.
**Prerequisites:** admin user, as T-GS-04. The read-only user exists.

| Step | Action | Expected result |
|---|---|---|
| 1 | Go to step 4, **Access**. | **Person** and **Role** pickers, **Give Access**, a **Create a User in Setup** link, a **Set Up Automatic Access** link, and a **Who Can Create Organizations** box. |
| 2 | Read **Who Can Create Organizations**. | With **Record type for organizations** on **Organization**: "New organizations use the Organization record type, which every BarnCRM role gives, so everyone whose role creates organizations can create them. Nothing else to do." On an org that uses its own Account record type, the sentence names it and says BarnCRM roles do not give it, and an **Open in Setup** link opens the permission sets page in a new tab. |
| 3 | Choose **Read Only Tester** in **Person** and **Read Only** in **Role**. Click **Give Access**. | "Access given. Add another person, or continue." Below it, one line says nothing is missing for **Read Only Tester**, or **Standard Access Still Needed** lists what they lack with five steps, **Open in Setup** and **Check Again**. |
| 4 | Open **BarnCRM Settings**, **Access** in another tab. | **Read Only Tester** is on the **Read Only** card. |
| 5 | Back in Getting Started, click **Next**, to step 5, **Organization**. | **Legal name, as registered** and an **Organization Address** block: **Street**, **Street 2**, **City**, **State** and **Zip Code** on one row, **Country**. No address box is marked required while the address is blank. With Fundraising, the receipt fields and upload buttons too, with the note "Uploaded files stay attached to the uploader's user record, so upload from an account that will stay active." |
| 6 | Enter `Riverside Test Trust` as the legal name and `1 Main St` in **Street**. **Street**, **City**, **State** and **Zip Code** become marked required. Click **Save**. | Nothing is saved: the required boxes are marked. |
| 7 | Enter `Springfield` in **City**, `IL` in **State** and `62701` in **Zip Code**, leave **Street 2** and **Country** blank, and click **Save**. | The step finishes and Getting Started moves on. |
| 8 | Open **BarnCRM Settings**, **Organization**. | **Organization legal name** reads Riverside Test Trust; the **Organization Address** block shows 1 Main St, Springfield, IL, 62701. Open **General**: **Recent Changes** lists the name and the four address parts. |

**Cleanup:** None.

## T-GS-06: Bring In Data Step

**Purpose:** confirm the data step offers sample data, import and, with Fundraising, a first gift.
**Prerequisites:** admin user, as T-GS-04. Sample data already loaded.

| Step | Action | Expected result |
|---|---|---|
| 1 | Go to step 6, **Bring In Data**. | **Load the Sample Data** and **Open Super Importer**. With Fundraising, an **Enter Your First Gift** control too. The forward button reads **Finish**. |
| 2 | Click **Load the Sample Data**. | The **Sample Data** tab opens with status **Loaded** and **Load Sample Data** disabled. Go back to **BarnCRM Home**. |
| 3 | Click **Open Super Importer**. | Super Importer opens. Go back to **BarnCRM Home**. |

**Cleanup:** None.

## T-GS-07: Finish, Reopen and Start Over

**Purpose:** confirm the completion screen, the Getting Started Complete tile, Reopen Getting Started and Start Over.
**Prerequisites:** admin user, after T-GS-06, with every step before 6 done: click any step marked **To Do** or **Skipped** and finish it (for the Fundraising step, pick a fund and an appeal and click **Save**).

| Step | Action | Expected result |
|---|---|---|
| 1 | On step 6, click **Finish**. | A check illustration with **You Are Ready** and "Time taken: {n} minutes", each step with a **Done** badge, and **Reopen Getting Started** as the only button. |
| 2 | Reload **BarnCRM Home**. | A **Getting Started Complete** tile shows "6 of 6 steps done" and **Reopen Getting Started**. The welcome reads "Your households, people and organizations are in the tabs above." |
| 3 | Click **Reopen Getting Started**. | Getting Started opens on step 1 with your answers intact, and a **Start Over** link sits under the steps. |
| 4 | Click **Start Over**, then **Cancel**. | A window asked "Clear every step's Done and Skipped mark? Your settings stay as they are."; after **Cancel** nothing changed. |
| 5 | Click **Start Over** and confirm with **Start Over**. | The checklist starts from step 1. Steps whose setting already has a value (for example the Organization step) still show as done. No setting is emptied: **BarnCRM Settings**, **Organization** still shows Riverside Test Trust. |

**Cleanup:** None.

## T-GS-08: Remove Sample Data (the Undo)

**Purpose:** confirm removal deletes every sample record and leaves records you entered.
**Prerequisites:** admin user. Sample data loaded. Create one contact of your own: **First Name** `Rita`, **Last Name** `Real`.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**, **Sample Data**. | The **Sample Data** tab opens: status **Loaded**, a warning "Sample data is for scratch orgs, sandboxes, and demos. Never load it into a production org.", tiles for **Households**, **Contacts**, **Organizations**, **Relationships** and **Affiliations**. **Load Sample Data** is disabled; **Remove Sample Data** is enabled. |
| 2 | Click **Remove Sample Data**. | A dialog "Remove Sample Data?": "This permanently deletes every household, contact, and organization created by the sample data loader. Records you entered yourself are not affected." with **Confirm** and **Cancel**. |
| 3 | Click **Cancel**. | Nothing changes. |
| 4 | Click **Remove Sample Data** and **Confirm**. | Status **Removing**; both buttons are disabled. The card refreshes by itself. |
| 5 | Wait until it changes (a few minutes with Fundraising). | Status **Not loaded**, a "Sample data removed." toast, **Load Sample Data** enabled, **Remove Sample Data** disabled. |
| 6 | Open **Households** and search for `Garcia`, then `Staff Household`. | Neither is found. |
| 7 | Search **Contacts** for `Rita Real`. | Rita Real is still there. |
| 8 | With Fundraising, open the **Gifts** tab, **All** list view. | No sample gifts remain. |
| 9 | Run **Org Checkup** on **Org Checkup** and look for addresses with no owner. | No address is reported without a person, household or organization; no sample address is left behind. An address you gave Rita Real is still there. |

**Cleanup:** run T-GS-09 to load the sample data again.

## T-GS-09: Load Sample Data From the App

**Purpose:** confirm the load runs in the background, reports its counts and sends one notification.
**Prerequisites:** admin user. Sample data not loaded (after T-GS-08). **Notify people when their long jobs end** ticked in **BarnCRM Settings**, **General**.

| Step | Action | Expected result |
|---|---|---|
| 1 | In **Sample Data**, click **Load Sample Data**. | A dialog "Load Sample Data?": "This adds 200 households, 440 contacts, 25 organizations, and the relationships and affiliations between them to this org, plus sample records for each installed module..." with **Confirm**. |
| 2 | Click **Confirm**. | Status **Loading**; both buttons disabled. |
| 3 | Wait for it to finish. | Status **Loaded** and a "Sample data loaded." toast. **Households** 200, **Contacts** 440, **Organizations** 25; **Relationships** and **Affiliations** above zero. |
| 4 | Open the bell. | One notification, **Sample data load finished**: "200 households, 440 people and 25 organizations are ready to explore." |
| 5 | Click the notification. | The **Sample Data** tab opens. |
| 6 | Open **Households**, find **The Garcia Family**. | It exists, with its members. In the simple way of belonging, **Primary Contact** names its first person, and so does every other sample household's (a list view with a Primary Contact column shows none blank). |
| 7 | With Fundraising, open **BarnCRM Settings**, **Rollups**, and select **Recalculate**. | Giving totals fill in (see [Load sample data](before-you-test.md#load-sample-data)). |
| 8 | On an org where **Households** is **Off** (for example one where Turn On BarnCRM left it unticked), load sample data, then open the **Accounts** tab and search for "Garcia". | **The Garcia Family** is named from its people, with both greetings and a member count filled in. No sample household is named just "Household". |
| 9 | Back on **Sample Data**, read the tiles; then open **Record Finder**, **Saved Queries**, and, with Admin and Data Management, **Archive and Backup**, **Backup Sets**. | A **Saved Queries** tile shows 3. Record Finder lists **Sample: People in Rochester**, **Sample: People Born Before 1960** and **Sample: Organizations Backup**, and each runs. Backup Sets lists **Sample: Organizations Backup**. |
| 10 | Open Susan Patel's household, then Susan Patel. | The household's addresses include a **Seasonal** address in Naples, FL from 1 December to 31 March. Susan's activity history holds the completed meeting **Call before the winter move**. |

**Cleanup:** None (leave sample data loaded).

## T-GS-10: Sample Data and Getting Started Without Permission

**Purpose:** confirm only administrators, and people given the Sample Data extra permission, get the Sample Data tab, and a user without Manage BarnCRM Settings cannot load or remove sample data or see Getting Started.
**Prerequisites:** read-only user, then staff user.

| Step | Action | Expected result |
|---|---|---|
| 1 | As read-only, open the App Launcher and search for "Sample Data". | No **Sample Data** tab: of the roles, only BarnCRM Admin gives it. |
| 2 | Open **BarnCRM Home**. | No **Getting Started** card and no **Getting Started Complete** tile. |
| 3 | Repeat steps 1 and 2 as staff. | The same. |
| 4 | As admin, open the **Access** page, choose the staff user, and give **Sample Data** under **Extra Permissions**. As staff, open the **Sample Data** tab. | The extra permission's sentence says it opens the Sample Data tab. The card shows its status and counts, and "You need the Manage BarnCRM Settings permission to load or remove sample data." There is no **Load Sample Data** or **Remove Sample Data**. |

**Cleanup:** On the **Access** page, take **Sample Data** away from the staff user.

## T-GS-11: In-App Tips

**Purpose:** confirm the BarnCRM tips show once per person.
**Prerequisites:** staff user who has never opened BarnCRM Settings or Record Finder, with **BarnCRM Record Finder and Export** given on the Access page. Tips are not shown in the Salesforce mobile app.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open the **BarnCRM Console** app and, under **Quick Links** on **BarnCRM Home**, click **BarnCRM Settings**. | A docked panel at the bottom right headed **BarnCRM tips**, titled **Getting Around BarnCRM Settings**. |
| 2 | Minimize the panel and reload. | It does not come back. |
| 3 | At least 24 hours later, open the **Record Finder** tab. | A floating tip, **Find Exactly the Records You Need**, with **Got it**. |
| 4 | Click **Got it** and reload. | The tip does not come back. |
| 5 | In Setup, **In-App Guidance**, find the prompts. | Four start with "BarnCRM tips": BarnCRM Settings, Import, Record Finder and Bulk Editor. |

**Cleanup:** remove **BarnCRM Record Finder and Export** from the staff user.

## T-GS-12: An Org Deployed From Source

**Purpose:** confirm a source deploy runs Core's install steps on a fresh org, changes nothing on an org already set up, and that Turn On BarnCRM turns the ticked switches on and schedules the nightly run.
**Prerequisites:** a new org with nothing of BarnCRM in it (`<alias>-src`), and the CLI logged in to it as an admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | Run `scripts/org/deploy-packages.sh <alias>-src --core-only`. | The output includes **== Giving the person deploying the BarnCRM Admin permission set ==** and **== Running Core's post-install steps ==** with no error, and ends **== Every stage deployed ==**. The **Error Log** tab has no **You need the Manage BarnCRM Settings permission** entry from this run. |
| 2 | Open the **BarnCRM Console** app as the admin who deployed. | **Getting Started** opens on step 1, **Turn On BarnCRM**, as in T-GS-01. |
| 3 | Keep every feature ticked and click **Turn On BarnCRM**. | Step 1 shows **Done**. In **BarnCRM Settings**, every **Turn on** switch is ticked (**Turn on Data Manager** on **Data Manager**, for example). |
| 4 | Open the app's navigation menu. | **Data Manager** is listed and its page shows its tiles (**Record Finder** opens from it). In Setup, **Scheduled Jobs** lists **BarnCRM Nightly Jobs**. |
| 5 | Open **BarnCRM Settings**, **Automation**. | The automation switches are listed. |
| 6 | Run the deploy script from step 1 again. | Before **Core (Apex)** it prints **== Pausing scheduled jobs whose class this stage deploys: BarnCRM Nightly Jobs ==**, after it **== Scheduling the paused jobs again ==**, and it ends **== Every stage deployed ==**. In BarnCRM Settings every **Turn on** switch is still ticked, step 1 of Getting Started is still **Done**, and **Scheduled Jobs** still lists one **BarnCRM Nightly Jobs**. |

**Cleanup:** None. Delete the org when done.
