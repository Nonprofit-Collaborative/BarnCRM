# Settings and Module Manager

Scripts for the BarnCRM Settings console, Access, the Module Manager, Automation, Features, Show Nonprofit Modules, Lists You Can Add To, the Error Log tile and the BarnCRM home page. Setup detail: [BarnCRM Settings](../admin-guide/barncrm-settings.md).

Before you start: an org from [Before you test](before-you-test.md), with every module deployed, **Show Nonprofit Modules** ticked, every feature turned on in Turn On BarnCRM, and sample data loaded unless a script says otherwise. Create the staff and read-only users from [Test users](before-you-test.md#test-users) first. In a [Core-only real-org sandbox](before-you-test.md#core-only-real-org-sandbox) there is no sample data and no module: skip the scripts that need a module or a staff user, and put back any setting you change.

The BarnCRM Admin role card on the Access page is headed **BarnCRM Admin**, the role's label in Salesforce (its API name stays `BarnCRM_Admin_Group`).

## T-SET-01: Open the Settings Console

**Purpose:** confirm the console opens with its sections, descriptions, Learn More links and Recent Changes.
**Prerequisites:** admin user (see [Test users](before-you-test.md#test-users)).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | From the App Launcher, open the **BarnCRM Admin Console** app and click the **BarnCRM Settings** tab. | The page name **BarnCRM Settings** shows once, in the page header, with the line "Choose how BarnCRM works for your whole organization." under it. A **Search settings** box and the section list are on the left; the first section shows on the right. No read-only notice is shown. |
| 2 | Read the section list. | Sections sit under group headings, each with an icon: **Organization** (**General**, **Organization**, **Governance Hub**, and **Payments** with Fundraising, Events, Memberships or Projects installed), **People** (**People and Households**, **Addresses**, **Forms** with Form Builder installed, **Portals** with Portal Builder installed, **Memberships** with Memberships installed), **Data** (**Import**, **Duplicate Manager**, **Field History**, **Rollups**, **Org Optimizer** with Org Optimizer installed, **Advanced Reporting** with Advanced Reporting installed), **Fundraising** (**Fundraising**, **Receipts**, **Grants** and **Grantmaking** with BarnCRM Nonprofit installed), **Programs** (**Programs**, **Logic Model Builder** and **Volunteers** with BarnCRM Nonprofit installed), **Activities** (**Events** with Events installed, **Projects** with Projects installed) and **System** (**Modules**, **Access**, **Automation**, **Integrations** with Admin and Data Management or Integration Builder installed, **Org Checkup**, **Error Log**). **Error Log** is the last item. A Core-only org has no Fundraising, Programs or Activities group. |
| 3 | Click **General**. | **Sample Data**, **Lists You Can Add To** and the setting rows show. Each setting row shows a one-line help under its name, and its info icon shows the full description. Unless a Custom Metadata save has already worked here, a **Needs a Change in Setup** note at the top shows one line, an **Open in Setup** button and **Show Steps** (T-SET-20). No note asks you to match a fiscal year: **Fiscal year start month** is a read-only row (T-SET-15). In **Features**, no description says "tab" or "Data Hygiene". |
| 4 | Click **Learn More** beside the info icon of any setting. | **Learn More** stands apart from any text, with a new-window icon. A new browser tab opens the matching admin-guide page on GitHub. The console tab is unchanged. |
| 5 | Scroll to the bottom of the page. | A **Recent Changes** heading with a table (columns **Setting**, **Old Value**, **New Value**, **Changed By**, **Changed At**), or "No settings have been changed yet. Every change you make is listed here." |
| 6 | In a console app, look at the workspace tab label. | The tab reads **BarnCRM Settings: General** (the open section). |
| 7 | Click **People and Households**, then scroll to the bottom of the page. | There is no **Recent Changes** heading or table on **People and Households**. Click **Automation**, **Access** and **Organization** in turn: none shows **Recent Changes**. |
| 8 | Type `greeting` in **Search settings** and click **Formal greeting pattern**. | The console switches to **People and Households**, and **Recent Changes** is still not shown. Click **General**: **Recent Changes** shows again. |

**Cleanup:** None.

## T-SET-02: Search for a Setting

**Purpose:** confirm search finds a setting by word and jumps to it, and says so when nothing matches.
**Prerequisites:** admin user.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**. Type `greeting` in **Search settings**. | A **Search Results** list appears as you type. It includes **Formal greeting pattern (People and Households)** and **Informal greeting pattern (People and Households)**. |
| 2 | Click **Formal greeting pattern**. | The console switches to **People and Households** and scrolls to the **Preview and Recompute** panel. |
| 3 | Clear the box and type `pause`. | The **Automation** section's entry is listed. |
| 4 | Clear the box and type `zzqx`. | "No settings match that search. Try a shorter word, for example greeting." |

**Cleanup:** None.

## T-SET-03: Save a Setting, See It in Recent Changes, Discard and Refuse a Bad Value

**Purpose:** confirm saves are recorded, unsaved edits can be discarded, and out-of-range numbers are refused.
**Prerequisites:** admin user. Note the current value of **Days to keep Error Log entries** (180 by default).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**, and open **Limits and Retention** at the bottom. Change **Days to keep Error Log entries** to `90`. | A bar docks to the bottom of the screen: "1 unsaved change", **Discard** and **Save**. Change **Days to keep settings changes** too: the bar says "2 unsaved changes". |
| 2 | Click **Discard**. | Both values return to what they were and the bar goes away. Nothing is added to **Recent Changes** (shown on **General** only). |
| 3 | Change the value to `5000` and click **Save**. | The box is marked as out of range and the page says "A number is outside the range its setting takes, so nothing was saved. Correct the marked value and save again." |
| 4 | Change the value to `90` and click **Save**. | "Saving..." for a few seconds, then "Your settings are saved." Open **General**: the top row of **Recent Changes** shows **Days to keep Error Log entries**, old value 180, new value 90, your name and the time. |
| 5 | Open **Error Log** without changing anything, then open **General**. | No save bar shows while nothing is unsaved, and no new row appears in **Recent Changes**. |
| 6 | Reload the page, open **General** and open **Limits and Retention**. | The box shows 90. |

**Cleanup:** set **Days to keep Error Log entries** back to 180 and save.

## T-SET-03A: A Blank Module Text Setting Says What Blank Means

**Purpose:** confirm a module text setting with no default explains its empty box, and that a fresh install fills Features Turned On.
**Prerequisites:** admin user; Fundraising and Volunteers installed with none of the seven settings below saved.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Fundraising** and find **Send thank-yous from this address**. | The empty box shows, in grey with the **Default** badge and no keep button: "Blank means each thank you is sent from the email address of the person who sends it." |
| 2 | Find **Receipt signer name**, **Receipt signer title**, **Receipt place of issue** and **Organization EIN** (the last two may be on **Receipts**). | Each shows its own "Blank means ..." sentence: no signer name; name with no title; no "Issued at" line, and an organization in Canada cannot issue receipts until it is filled in; no tax identification number printed. |
| 3 | Open **Volunteers** and find **Volunteer profile form**. | A search box for your forms, empty, with the help line "A published form volunteers use to update availability and emergency contact. Empty: no personal page." Typing part of a form's name lists matching forms. |
| 4 | Open **Projects** and find **Page clients see after paying online**. | The box shows your My Domain address, not an empty box. |
| 5 | Type a value in **Receipt signer name** and click away. | The grey sentence is replaced by what you typed. Click **Discard** and it returns. |
| 6 | Install the package into a fresh org as a person who has no BarnCRM permission yet (the installing user), then open **BarnCRM Settings**, **General**, **Features**. | **Features turned on** is not blank: it reads `None` until Turn On BarnCRM. |

**Cleanup:** none (step 5 was discarded).

## T-SET-04: Give and Remove a Role on the Access Page

**Purpose:** confirm a role can be given and taken away from the app, with a confirmation each time.
**Prerequisites:** admin user (a System Administrator, so it can assign permission sets). The staff user exists; if it already holds **Read Only**, remove it first.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Access**. | A card titled **Access** shows one card per role: **BarnCRM Admin**, **Team Member**, **Read Only**, and **Fundraising Staff** with Fundraising. No **Coordinator** card. Each heading ends with a count in brackets. |
| 2 | In **Find a person**, type `Staff`. | **Staff Tester** is listed with an email address. |
| 3 | Choose **Staff Tester**. In **Role**, choose **Read Only**. Click **Give Access**. | A dialog titled **Give Access** asks "Give Staff Tester the Read Only role?" with **Give Access** and **Cancel**. |
| 4 | Click **Cancel**. | The dialog closes and nothing changes. |
| 5 | Click **Give Access** again and confirm with **Give Access**. | A **Done** toast: "Staff Tester now has the Read Only role." **Staff Tester** appears on the **Read Only** card and its count goes up by one. |
| 6 | Click **Remove** beside **Staff Tester** on the **Read Only** card. | A dialog titled **Remove Access**: "Remove the Read Only role from Staff Tester? Any other role they hold stays in place." |
| 7 | Click **Remove**. | "Staff Tester no longer has the Read Only role." The name leaves the card. **Staff Tester** is still on the **Team Member** card. |
| 8 | Click **Create a User in Setup**. | Setup, Users opens in a new tab. |
| 9 | Back on **Access**, read the **Needs a Change in Setup** note. | It says "Core's extra permissions and every permission set a module lists here are given on this page; any other is assigned in Setup.", numbers three steps starting "Click the module's permission set.", and has **Open in Setup**. |
| 10 | In an org that installed BarnCRM as packages: create a user on **Minimum Access - Salesforce** and give them **Team Member**. | Under the buttons, **Standard Access Still Needed** lists "Accounts: Read, Create, Edit", "Contacts: Read, Create, Edit" and "Contact fields (Read, Edit): Account Name", then five steps, **Open in Setup** and **Check Again**. With Volunteers installed, **Check Again** a minute later also lists the report permissions. |
| 11 | Follow the steps, but leave out Edit on Contacts. Select **Check Again**. | Only "Contacts: Edit" is left. |
| 12 | Add it and put the permission set in a permission set group; assign the group to the user in place of the set. Select **Check Again**. | "Nothing is missing", with the user's name. BarnCRM created and assigned no permission set of its own accord. |

**Cleanup:** deactivate the user from step 10; delete the permission set and group.

## T-SET-05: Extra Permissions, and the Last Admin Is Protected

**Purpose:** confirm an extra permission is given with its warning and removed, and the last BarnCRM Admin cannot be removed.
**Prerequisites:** admin user, the only person on the **BarnCRM Admin** card (if the card is empty, give yourself the role first, as in T-SET-04). The staff user does not hold **BarnCRM Bulk Delete**.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Access**. Scroll to **Extra Permissions**. | One card each for **BarnCRM Record Finder and Export**, **BarnCRM Bulk Editor**, **BarnCRM Bulk Delete**, **BarnCRM Erase People**, **BarnCRM Duplicate Manager** and **BarnCRM Metadata Admin**, then the Fundraising sets (with **Salesforce Records Sync**, **Accounting Export** and **Inbound Gifts**). Bulk Delete and Erase People carry the warning "This permission lets the person remove data. Give it only to someone you trust to do that." |
| 2 | Choose **Staff Tester** in **Find a person**. In **Extra permission**, choose **BarnCRM Bulk Delete**. | Under the picker: "Delete many records at once from a Record Finder query, with undo from the Recycle Bin. Includes Record Finder and Export, so nothing else is needed." and the remove-data warning. |
| 3 | Click **Give Permission**. | The dialog asks "Give Staff Tester the BarnCRM Bulk Delete permission?" and repeats the warning. |
| 4 | Confirm with **Give Permission**. | "Staff Tester now has the BarnCRM Bulk Delete permission." The name appears on the **BarnCRM Bulk Delete** card. |
| 5 | Click **Remove** beside the name on that card and confirm. | "Staff Tester no longer has the BarnCRM Bulk Delete permission." The card reads "No one has been given this permission here." Staff Tester's role is unchanged. |
| 6 | On the **BarnCRM Admin** card, click **Remove** beside your own name. | The dialog adds "You are about to remove your own BarnCRM Admin role. You will lose access to BarnCRM Settings." |
| 7 | Click **Remove**. | A **That Did Not Work** toast: "You cannot remove the last person from the BarnCRM Admin role. Give the role to someone else first." Your name stays on the card. |

**Cleanup:** None.

## T-SET-06: Module Manager

**Purpose:** confirm the module list, Turn off and Turn on, the uninstall report and Check again.
**Prerequisites:** admin user. **Show Nonprofit Modules** ticked.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Modules**. | **Core** first, then the 8 modules every organization can use, in catalog order: **BarnCRM Events**, **BarnCRM Form Builder**, **BarnCRM Portal Builder**, **BarnCRM Memberships**, **BarnCRM Projects**, **BarnCRM Advanced Reporting**, **BarnCRM Migration** and **BarnCRM Org Optimizer**. Then a **Nonprofit Modules** section at the bottom with the 6 nonprofit modules: **BarnCRM Fundraising**, **BarnCRM Volunteers**, **BarnCRM Programs**, **BarnCRM Logic Model Builder**, **BarnCRM Grants** and **BarnCRM Grantmaking**. Each row says **Installed** or **Not installed** by what this org has deployed, shows a **Beta** badge (Core has none; see T-SET-06A) and has **What this module does**. || 2 | Look at a **Not installed** row. | "No install link is published for this module yet." (no module has a published install version on main). |
| 3 | Look at the **Core** row. | **Installed**, with no **Turn Off** button. |
| 4 | On the **BarnCRM Volunteers** row, click **Turn Off**. | The row says **Installed and off**. **Turn On** replaces **Turn Off**. A volunteer shift's public page (if the org has a Site) now shows nothing. |
| 5 | Open the **BarnCRM Home** tab and find the **Modules** card. | **BarnCRM Volunteers** shows **Off**. |
| 6 | Back in **Modules**, click **Turn On** on the Volunteers row. | The row says **Installed** again. No error shows. |
| 7 | Click **What an Uninstall Deletes** on the Volunteers row. | A box starts "A package uninstalls whole, with every area it holds." and lists each object with a count (a `+` means at least that many): the Volunteers objects first, then those of the other BarnCRM Nonprofit areas installed (Fundraising, Programs and the rest), then **Open Installed Packages**. |
| 8 | Click **Check again**. | The report box closes and the list reloads with the same statuses. |
| 9 | Read the line under the list. | "Turning a module off stops its automation and its public pages and webhooks, and keeps its records. It does not hide its tabs: to hide a module from someone, change their role on the Access page." |
| 10 | In the **Nonprofit Modules** section, look at **Show Nonprofit Modules**. | It is ticked (it is ticked on every org until someone clears it, including an org that saved its settings earlier) and the six nonprofit modules from step 1 are listed under it. No "Installed nonprofit modules hidden" line shows. |
| 11 | Clear **Show Nonprofit Modules**. | The six nonprofit rows disappear; **Core** and the 8 modules every organization can use stay, and the checkbox stays, now clear. A line under it reads "Installed nonprofit modules hidden: N" (N is however many of the six this org has installed). No error shows. |
| 12 | Reload the page. | The checkbox is still clear and the nonprofit rows are still hidden: the choice is saved for the whole org. |
| 13 | Tick **Show Nonprofit Modules**. | The nonprofit rows are back in the **Nonprofit Modules** section and the "hidden" line is gone. **Recent changes** in General lists both changes. |

**Cleanup:** make sure Volunteers is **Installed** (on) and **Show Nonprofit Modules** is ticked.

## T-SET-06A: Beta Badge on Every Module

**Purpose:** confirm every module shows a Beta badge and Core does not, and that the catalog's Beta checkbox controls it.
**Prerequisites:** admin user. At least one module installed.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Modules**. | A **Beta** badge shows beside the name of every module row (installed or not). The **Core** row has none. A screen reader reads the badge as "Beta". |
| 2 | Open the **BarnCRM Home** tab and find the **Modules** card. | Each installed module's name is followed by a **Beta** badge; Core's is not. |
| 3 | In Setup, open **Custom Metadata Types**, **BarnCRM Module**, **Manage Records**, and clear **Beta** on one module's record. Reload the two places above. | That module's badge is gone everywhere; every other module still has it. |
| 4 | Tick **Beta** on the record again. | The badge returns. |

**Cleanup:** make sure **Beta** is ticked on every module record.

## T-SET-07: Pause Automation and Switch One Off

**Purpose:** confirm the timed pause, its banners, Resume, and a single automation switch.
**Prerequisites:** admin user. Automation not paused.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Automation**. | A card titled **Automation** lists each automation with a description, "Runs on" and its object, and a switch. **How long** shows **2 hours**. |
| 2 | Open **How long**. | Options **1 hour**, **2 hours**, **4 hours**, **8 hours**, **24 hours**. |
| 3 | Choose **1 hour** and click **Pause All Automation**. | A yellow box: "Automation is paused until" a date and time one hour from now, then "Paused by" your name and "It turns itself back on then.", with a **Resume Automation** button inside it. **How long** and **Pause All Automation** are gone, and there is no other **Resume Automation** button. Every switch stays where it was. |
| 4 | Open the **BarnCRM Home** tab. | Under **Welcome to BarnCRM**: "BarnCRM automation is paused. Households and greetings are not being updated until it resumes." in a yellow warning box with a **Resume Automation** link. Click the link: **BarnCRM Settings** opens on **Automation**. |
| 5 | Back in **Automation**, click **Resume Automation** in the yellow box. | The yellow box disappears, and **How long** with **Pause All Automation** is back; no **Resume Automation** button shows. On **Home** the banner is gone after a reload. |
| 6 | Switch off **Record each relationship for both people**. | Next to the switch, for a few seconds: "Record each relationship for both people is off. Turn it back on here." A screen reader announces it. Reload the page: the switch is still off. |
| 7 | Switch it back on, open **General** and scroll to **Recent Changes**. | Rows for **Automation Paused Until** record the pause and the resume, and rows record both switch changes, each with your name. |

**Cleanup:** leave every switch on and automation not paused.

## T-SET-07A: One Failing Row Does Not Stop the Rest

**Purpose:** confirm that when BarnCRM automation fails on one record of a bulk save, only that record is refused.
**Prerequisites:** admin user, Households on, **Create households automatically** on. In Setup, an Account validation rule `Test_No_Refuse` with the formula `CONTAINS(Name, "Refuseme")` and the message "Test rule". A CSV of five people, last names `Avery`, `Blake`, `Refuseme`, `Drew`, `Emery`, first name `Test`.

| Step | Action | Expected result |
|---|---|---|
| 1 | Import the CSV with the **Generic contact list** template into People (see [Imports](imports.md)). | The run finishes. Four people are imported, each in a new household. One row is rejected: the `Refuseme` row, with a message saying the record was not saved. |
| 2 | Open **BarnCRM Settings**, **Error Log**. | An entry from the household automation names the failure. If the failure reached the trigger dispatcher, a Warning entry also says "Row 3 of this save was not saved" (the row in that save). |
| 3 | Search for `Avery` and `Emery`. | Both exist, each with a household. |

**Cleanup:** delete the validation rule and the four test people and their households.

## T-SET-07B: Bypass Automation for One User

**Purpose:** confirm the BarnCRM Automation Control setting skips automation for one user only.
**Prerequisites:** admin user, Households on, **Create households automatically** on. A second user, Sam, with the BarnCRM Team Member role.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Automation**. Under **Pause or Bypass for Some People**, choose **User**, pick Sam, and select **Add**. | Below **Whole Organization** (both boxes off), a row for Sam, type User, with **Bypass** ticked and **Pause All** off. |
| 2 | As Sam, create a person `Test Bypassed`. | The person saves with no household (the household automation was skipped for Sam). |
| 3 | As the admin, create a person `Test Normal`. | The person gets a household as usual. |
| 4 | Select **Remove** on Sam's row, then **Catch Up Now**. Wait a minute and open `Test Bypassed`. | Sam's row is gone and the page says the catch-up has started. Selecting **Catch Up Now** again at once says "A catch-up is already running." `Test Bypassed` now has a household. |
| 5 | Tick **Pause All** on **Whole Organization**. | A yellow bar at the top says automation is paused for everyone, with **Turn Off**. Create a person: no household. |
| 6 | Add your own profile, untick its **Bypass**, and create a person. | The person gets a household: your profile's row (both off) replaces the organization's for you. |
| 7 | Select **Remove** on your profile's row, choose **Cancel** in the **Remove Automation Settings** window (the row stays), then **Remove** again and confirm. Select **Turn Off** in the yellow bar. | The bar is gone and **Pause All** is off on **Whole Organization**. |
| 8 | As a user without **Manage BarnCRM Settings**, open the page. | The rows show, but the boxes, **Add**, **Remove** and **Catch Up Now** are disabled. |

**Cleanup:** delete the test people and their households.

## T-SET-07C: List Your Own Flow on the Automation Page

**Purpose:** confirm an org's own flow can be listed with a switch that Check BarnCRM Automation reads.
**Prerequisites:** admin user; an active record-triggered flow of your own, `My_Test_Flow`, that starts with the **Check BarnCRM Automation** action (Automation Name `Flow:My_Test_Flow`) and ends when **Run** is false, and otherwise sets a field you can see.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Automation**. Under **Your Own Flows**, pick `My_Test_Flow` and select **Add**. | The flow joins the automation list, switched on, with a description naming `Flow:My_Test_Flow`, and a **Remove** button. It is no longer offered in the picker. |
| 2 | Save a record the flow runs on. | The flow sets its field. |
| 3 | Switch the flow's row **Off** and save another record. | The flow does not set its field. |
| 4 | Select **Remove** on the row. In the **Remove Flow** window choose **Cancel** (the row stays), then **Remove** again and confirm. | The row is gone and the flow is offered again. The flow itself is unchanged and still active. |

**Cleanup:** deactivate or delete `My_Test_Flow`.

## T-SET-07H: Automations That Are Before-Save Flows

**Purpose:** confirm a packaged before-save flow follows its switch, the module switch, the pause and Bypass, and that the one-field rule template copies the pattern.
**Prerequisites:** admin user; Funders installed; automation not paused; no Bypass for you.

| Step | Action | Expected result |
|---|---|---|
| 1 | In Setup, **Flows**, open **Requirement: fill in the submitted date**. | It is active, starts **Before the record is saved**, and runs Automation Control, Get Switch Off, Get Module Off and Switch before Fill Submitted Date. **BarnCRM template: one-field rule before save** is listed too, inactive. |
| 2 | On a grant, add a requirement with Status **Submitted** and no Submitted Date. | Submitted Date is today. |
| 3 | In **BarnCRM Settings**, **Automation**, switch **Requirement: fill in the submitted date** off. Add another Submitted requirement. | Submitted Date stays blank. Switch it back on. |
| 4 | Turn Funders off in the Module Manager, add a Submitted requirement, then turn Funders back on. | Submitted Date stays blank while Funders is off (the Module Manager save is a deployment: wait for "Saved" before adding the requirement). |
| 5 | Pause automation for 1 hour and add a Submitted requirement; resume. Then add Bypass for yourself and do the same; remove it. | Submitted Date stays blank both times. |
| 6 | Add a Data Subject Request with Received Date today and no Due Date, then switch **Data Subject Request: set the due date** off and add another. | The first has Due Date today plus 30 days; the second has none. Switch it back on. |
| 7 | With Bypass on for yourself, set a running stewardship plan to Complete; remove Bypass. | Completed Date is today: that automation always runs. |
| 8 | Save As **BarnCRM template: one-field rule before save** as `My_Country_Rule`, set `cSwitchName` to `Flow:My_Country_Rule`, activate it and list it under **Your Own Flows**. Save a contact with no mailing country, switch the row off, and save another. | The first contact gets United States; the second keeps a blank country. |

**Cleanup:** deactivate and delete `My_Country_Rule` and remove its row; every switch on; no pause; no Bypass.

## T-SET-07D: The Automation Tab

**Purpose:** confirm Automation has its own tab in BarnCRM Admin Console and the Settings section still works.
**Prerequisites:** admin user; a staff user.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Admin Console** app. | The tabs read **BarnCRM Settings**, **Data Manager**, **Duplicate Manager**, **Automation Control**, **Org Checkup**, **Job History**, **Messages**, **Sample Data**, then any module admin tabs, and **Error Log** last. **Automation** has a factory icon. |
| 2 | Click **Automation**. | The **Automation** card (factory icon) shows the pause controls, the switches, **Pause or Bypass for Some People** and **Your Own Flows**, as on **BarnCRM Settings**, **Automation**. |
| 3 | Open **BarnCRM Admin Console** and click **Automation**. | It opens as a workspace tab with the same card. |
| 4 | Open **BarnCRM Settings**, **Automation**. | The same card shows there; a switch changed on one page shows changed on the other after a reload. |
| 5 | As the staff user, open the App Launcher and search `Automation`. | No **Automation Control** tab is offered. |

**Cleanup:** None.

## T-SET-08: Turn on a Feature Left Off

**Purpose:** confirm a feature that is off can be turned on once, behind a confirmation, and its tabs appear.
**Prerequisites:** admin user, in the org from [T-GS-02](getting-started.md#t-gs-02-turn-on-barncrm-choosing-features-and-hiding-the-nonprofit-modules) (Data Manager and Duplicate Manager left off).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**, **Features**. | A warning: "A feature can't be turned off once it is turned on. Turn on only what your organization will use." Eight rows. **Data Manager** and **Duplicate Manager** have **Turn On**; the rest say **On**. |
| 2 | Open the app's navigation menu. | **Data Manager** is not listed (nor **Record Finder**, which opens from Data Manager). **Data Manager** is not in the **Sections** list. |
| 3 | Click **Turn On** on **Data Manager**. | A dialog "Turn on Data Manager?": "Data Manager will be turned on for everyone, with its tabs, settings and automations. It can't be turned off again." |
| 4 | Click **Cancel**. | The row still shows **Turn On**. |
| 5 | Click **Turn On** again and confirm with **Turn On**. | "Data Manager is on. Its tabs appear for the right people within a few minutes." The row says **On** with no button. |
| 6 | Wait a few minutes, reload, and open the navigation menu. | **Data Manager** is listed, and its **Record Finder and Export Records** tile opens Record Finder. The **Data Manager** section is now in the **Sections** list. |

**Cleanup:** None (a feature cannot be turned off).

## T-SET-09: Show Nonprofit Modules Beyond the Module Manager

**Purpose:** confirm the one choice also decides what the Home page offers and whether Org Checkup mentions Gift Transaction Sync.
**Prerequisites:** admin user. **Show Nonprofit Modules** ticked. For step 4, an org with Nonprofit Cloud gift objects and without BarnCRM Nonprofit installed (skip it on other shapes).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**. | No **Edition** row: the choice lives in **Modules**. |
| 2 | Open **Modules** and clear **Show Nonprofit Modules**. | The nonprofit rows are hidden. |
| 3 | Open the **BarnCRM Home** tab and find the **Modules** card. | No nonprofit module that is not installed is listed. Installed ones still are. |
| 4 | Open **Org Checkup** and click **Run Org Checkup**. | No **Gift Transaction Sync Comes With BarnCRM Nonprofit** finding. |
| 5 | Tick **Show Nonprofit Modules** again, reload **Home** and run Org Checkup again. | The nonprofit modules are listed on Home; on the step 4 org the Gift Transaction Sync finding is back. **General**, **Recent Changes** lists both changes as **Show nonprofit modules**. |

**Cleanup:** leave **Show Nonprofit Modules** ticked.

## T-SET-10: Lists You Can Add To: Relationship Types

**Purpose:** confirm a person who can save Lists You Can Add To (BarnCRM Admin or Metadata Admin) can add, archive and restore a relationship type, that a missing picklist value is refused, and that match sources are not on this page (they are tested in [T-DUP-06 and T-DUP-07](duplicates.md#t-dup-06-a-deactivated-match-source-finds-nothing)).
**Prerequisites:** admin user holding **BarnCRM Admin**, which includes the permission to save Lists You Can Add To. Scratch orgs need no Apex Settings change; in an org where BarnCRM is installed as a package, turn on **Deploy Metadata from Non-Certified Package Versions via Apex** first. In Setup, Object Manager, Relationship, Fields & Relationships, **Type**: add `Mentor` and `Mentee`. Do not add `Godparent`.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**, **Lists You Can Add To**. | One list, **Relationship types**, with **Added by Your Organization** ("Nothing added yet.") and **Shipped with BarnCRM**, which lists eleven rows (Spouse, Parent, Child and so on). There is no **Match sources** list. |
| 2 | Under **Relationship types**, click **Add**. Enter **Name** `Godparent`, **Type** `Godparent`, **Reciprocal Type** `Mentee`. Click **Save**. | Refused: "Godparent is not a choice in the Type list on Relationship. Add it in Setup (Object Manager, Relationship, Fields, Type), then save again." |
| 3 | Change **Name** and **Type** to `Mentor`, keep **Reciprocal Type** `Mentee`, and **Save**. | "Saving. Salesforce applies the change in the background, usually within a minute." then "Saved. Mentor is in the list." The row is under **Added by Your Organization** with **Status** **In use**. |
| 4 | Add `Mentee` with **Reciprocal Type** `Mentor` the same way. | "Saved. Mentee is in the list." |
| 5 | Open the row menu on **Mentee** and choose **Archive**. Wait for "Saved". | **Status** reads **Archived**. |
| 6 | Choose **Restore** from the same menu. Wait for "Saved". | **Status** reads **In use**. Shipped relationship types have no Archive action. |

**Cleanup:** archive Mentor and Mentee.

## T-SET-11: BarnCRM Home Page and What's New

**Purpose:** confirm the home page cards for an admin and for staff, and that What's new is dismissed per person.
**Prerequisites:** admin user and staff user. Neither has dismissed What's new since the last deploy. The card shows only when a Release Note record exists, and a pre-release build ships none: in Setup, **Custom Metadata Types**, **Release Note**, **Manage Records**, **New**, create one with **Version** 0.11, the **Headline** quoted in step 1 and nine lines in **Details** (one line each for the points listed in step 1). Delete it when the test is done. Without a record the card is not shown, which is correct, and steps 1, 5 and 6 are skipped.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open the **BarnCRM Console** app, **BarnCRM Home** tab. | **What's New in BarnCRM** at the top ("Here is what changed since you last dismissed this card.", a **Version** heading showing **1.0** and the 1.0 Core notes, each with a bold headline and lines under it: "One place to set up, check and control BarnCRM", "Data tools for loading, finding, fixing and merging records" and "People, households and relationships on standard Contacts and Accounts"; no note for an earlier version), then **Welcome to BarnCRM**, **Getting Started** or **Getting Started Complete**, **Quick Links**, and **Needs Attention** below them only if something needs action. There is no Modules card, no errors chart and no rollups or seasonal address card. |
| 2 | In **Quick Links**, click the **Households** tile, go back, then the **BarnCRM Settings** tile. | Three icon tiles, each with a one-line description; each opens its tab. **Organizations** is also listed. |
| 3 | In an org where Org Checkup has never run, look at **Needs Attention** and click **Open Org Checkup**. | One row reads "Org Checkup has not run yet. Open it to check this org." The link opens the **Org Checkup** tab. Run it there. |
| 4 | Fix or clear what Org Checkup found until it is all clear, make sure the Error Log has no **New** entries, and reload **Home**. | **Needs Attention** is not shown at all. In an org where rollups or the seasonal swap have never run, there is still no row for them. |
| 5 | On **Home**, click **Dismiss** on What's new. Reload. | The card is gone and stays gone. |
| 6 | As staff, open the **BarnCRM Home** tab. | What's new is still shown (dismissing is per person). Staff sees **Welcome to BarnCRM**, **New Household** and **Quick Links** only: no Getting Started and no Needs Attention card. |
| 7 | As staff, click **New Household**. | A household named **New Household** is created and its page opens, with no record type prompt. As admin, delete it. |

**Cleanup:** None.

## T-SET-12: Error Log Tile and Errors on Home

**Purpose:** confirm a new error is counted on Home and can be acknowledged from the tile, and staff cannot change its status.
**Prerequisites:** admin and staff users. Create one entry from the CLI: `sf apex run --target-org <alias>` with `insert new Error_Log__c(Message__c='Testing guide entry', Context__c='Testing guide', Severity__c='Error', Status__c='New', Timestamp__c=System.now());`.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, open **Home**. Click **Open the Errors Logged by Day Report**, then go back. | **Needs Attention** has an errors row ("{n} new errors are waiting in the Error Log", or "1 new error ..."), with **Open the Error Log** and **Open the Errors Logged by Day Report**. The report opens and shows today's entry. |
| 2 | Open the **Org Optimizer** tab and its **Errors** tab. | An **Error Log** card with a badge "{n} new" lists **Testing guide entry** with **Testing guide** and the time, **Open This Entry** and **Mark Acknowledged**. |
| 3 | Click **Open This Entry**. | The Error Log record opens (as a subtab in the console). **Status** is **New**. |
| 4 | Back on the tile, click **Mark Acknowledged**. | The badge count drops by one (the entry stays in the recent list). The record's **Status** reads **Acknowledged**. On **Home**, the errors row counts one fewer after a reload, and is gone when no **New** entry is left. |
| 5 | As staff, open the **Error Log** tab and the entry. | The entry is readable. **Status** cannot be edited and **Technical Detail** is not shown. |
| 6 | As admin, on the **Error Log** card click **Copy for Bug Report** on **Testing guide entry**, then paste into a text editor. | A toast says it was copied. The text starts "BarnCRM bug report." and names **Testing guide**, **Error** and the time in UTC; it does not contain "Testing guide entry" (the message). If the browser blocks copying, a box on the card shows the same text. |

**Cleanup:** set the entry's **Status** to **Resolved** as admin.

## T-SET-13: Read-Only Users Across Settings

**Purpose:** confirm users without Manage BarnCRM Settings see every page read-only, with the reason.
**Prerequisites:** read-only user, then staff user.

| Step | Action | Expected result |
|---|---|---|
| 1 | As read-only, open **BarnCRM Settings**, **General**. | A notice: "You can read these settings but not change them. Ask your BarnCRM admin for the Manage BarnCRM Settings permission." Every control is greyed out and no save bar appears. **Features** shows **On** and no **Turn On** buttons. |
| 2 | Open **Access**. | "You can see this page but you cannot change roles. Ask someone with the BarnCRM Admin role to make the change, or to give you that role." No **Find a person**, **Role**, **Give Access** or **Remove**. Role cards list holders, or say "You can see this page but you cannot see who holds each role." |
| 3 | Open **Modules**. | "You can see the modules but not change them. Ask your BarnCRM admin for the Manage BarnCRM Settings permission." No **Turn Off**, **Turn On** or **What an Uninstall Deletes**. **Show Nonprofit Modules** is greyed out. |
| 4 | Open **Automation**. | "You can read this page but not change it. Ask your BarnCRM admin for the Manage BarnCRM Settings permission." **Pause All Automation**, **How long** and every switch are disabled (with automation running, **Resume Automation** is not shown). |
| 5 | Open **General** and look for **Lists You Can Add To**. | It is not shown (it needs BarnCRM Admin or BarnCRM Metadata Admin). |
| 6 | Repeat step 1 as staff. | The same read-only notice and greyed-out controls. |

**Cleanup:** None.

## T-SET-14: Organization Address

**Purpose:** confirm the address is one grouped block laid out like a Salesforce address, that it may be blank, that four parts are required once any is filled, and that receipts and letters print it.
**Prerequisites:** admin user; the Organization address is blank (or note what it holds).

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Organization**. | After **Organization legal name**, an **Organization Address** block shows **Street**, **Street 2**, then **City**, **State** and **Zip Code** on one row, then **Country**. No box is marked required while the whole address is blank. There is no separate row for each part. |
| 2 | Type `Springfield` in **City**. | **Street**, **City**, **State** and **Zip Code** are now marked required. **Street 2** and **Country** are not. |
| 3 | Click **Save Address**. | The page shows "Fill in the address parts marked required, or clear the whole address." and nothing is saved. |
| 4 | Fill **Street** `14 Bridge Street`, **State** `IL`, **Zip Code** `62701`. Leave **Street 2** and **Country** blank. Click **Save Address**, then open **General**. | "Organization address saved." On **General**, **Recent Changes** lists the four parts. |
| 5 | Reload and open **Organization**. | The four parts you saved are in their boxes. |
| 6 | Clear **Zip Code** and click **Save Address**. | A required-part message appears and the saved address is unchanged after a reload. |
| 7 | Search the console for `zip`, and click the **Organization ZIP code** result. | The console opens **Organization** and focuses the **Organization Address** block, not a separate row. |
| 8 | As read-only (T-SET-13), open **Organization**. | The address boxes are greyed out and there is no **Save Address** button. |
| 9 | Open **BarnCRM Settings**, **Organization** and clear all six boxes. Click **Save Address**. | "Organization address saved." A blank address is allowed. |
| 10 | Enter a Street 2 `Suite 3` and the four required parts again and save. Issue a receipt (see [Fundraising receipts and thank-yous](giving-receipts-and-acknowledgments.md)) or make a volunteer hours letter, and open the document. | The receipt letterhead shows the address as `14 Bridge Street`, `Suite 3`, `Springfield, IL 62701` on separate lines. A letter using `{OrganizationAddress}` shows `14 Bridge Street, Suite 3, Springfield, IL 62701` on one line. |

**Cleanup:** restore the address you noted in the prerequisites (or clear it) and save.

## T-SET-15: Values That Come From Setup

**Purpose:** confirm the organization name and the fiscal year start month are shown read only from Setup, never edited in BarnCRM, and follow a change made in Setup.
**Prerequisites:** admin user. Note the org's name and fiscal year start month in **Setup, Company Settings, Company Information** before you start.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings** and click **Organization**. | The first row is **Organization name**, showing the org's name exactly as Company Information shows it. It cannot be typed in. Its description says to click **Open in Setup**, and **Open in Setup** under the row opens **Company Information** in a new tab. **Organization legal name** is the next row, directly below it, and can be edited. |
| 2 | Hover over the help icon next to **Organization name**. | "Read only. This comes from Salesforce Setup and is changed there; BarnCRM shows it and keeps no copy." |
| 3 | Click **General**. | A **Fiscal year start month** row shows the month the fiscal year starts in Setup, by name (for example **January**). It cannot be changed here, and its description says to click **Open in Setup**, then recalculate rollups. **Open in Setup** under the row opens **Fiscal Year** in a new tab. There is no month list to choose from. |
| 4 | Change **Organization legal name** and click **Save**, then click **General**. | Saved. **Recent Changes** lists the legal name only; **Organization name** never appears there. |
| 5 | In Setup, open **Company Information**, click **Edit**, add ` Test` to the end of **Organization Name** and save. Reload **BarnCRM Settings**, **Organization**. | **Organization name** shows the new name. |
| 6 | Sign in as the staff user and open **BarnCRM Settings**, **Organization**. | **Organization name** shows the same value, read only. |

**Cleanup:** In Setup, **Company Information**, set **Organization Name** back to what it was. Set **Organization legal name** back if you changed it in step 4.

## T-SET-16: Overlapping Apps Are an Org Checkup Note

**Purpose:** confirm an installed app that overlaps a BarnCRM module is named in Org Checkup, only when installed, and that Settings lists no other products.
**Prerequisites:** admin user. One test org with none of NPSP, Nonprofit Cloud Fundraising, Volunteers for Salesforce, the Program Management Module, the Outbound Funds Module, Memberships Essentials or DLRS (the usual scratch org), and one with NPSP installed (`barn-npsp`).

| Step | Action | Expected result |
|---|---|---|
| 1 | In the org with none of those apps, open **BarnCRM Settings**, **Integrations** (shown while BarnCRM Admin and Data Management or Integration Builder is installed). | Only the **Open Migration Assistant** and **Open Integration Builder** rows of the installed packages. No list of other products, and no product roadmap. |
| 2 | Open the **Org Checkup** tab and click **Run Org Checkup** (or **Run Again**). | No **Another App Does the Work of a BarnCRM Module** finding. |
| 3 | In the NPSP org, run Org Checkup. | Under **Your Org**, a blue finding **Another App Does the Work of a BarnCRM Module** names **Nonprofit Success Pack (NPSP)** and the BarnCRM module it overlaps, and says to use one or the other for the same records. No app that is not installed is named. |
| 4 | With BarnCRM Admin and Data Management installed, click **Open Migration Assistant** on that finding. | The **Migration Assistant** tab opens and lists the NPSP kits, each with **Start**. Without that package the finding has no button. |
| 5 | Open **BarnCRM Settings**, **Integrations**, and click **Open Migration Assistant**. | The same tab opens. |

## T-SET-17: People and Households, and Boxes on Every Page

**Purpose:** confirm Households and Relationships are one **People and Households** section, every section groups its settings into headed boxes, and links to the old sections land in the right box.
**Prerequisites:** admin user. The **Households** and **Relationships** features on, and **Notify people when their long jobs end** ticked on **General**. A job notification for a household name recompute is easiest to get by clicking **Update All Household Names** in step 4.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings** and read the **Sections** list. | **People and Households** is the first item under **People**, right after **Organization**, then **Addresses**. There is no **Households** and no **Relationships** section. |
| 2 | Click **People and Households**. | Four bordered boxes, in order, each with a Title Case heading: **People** (**How people belong to a household**, **Create households automatically**), **Households** (**Delete households left empty**, **Keep households of deleted people**), **Household Names and Greetings** (the **Preview and Recompute** panel, **Include people who have died in names**) and **Relationships** (**Record each relationship for both people**). Every setting shows its value; none is blank. There is no duplicates row and no note about duplicate rules: those are on **Duplicate Manager**. |
| 3 | Tick **Keep households of deleted people**, click **Save**, then untick it and save again. | Both saves say the settings were saved. **General**, **Recent Changes** lists both changes. |
| 4 | Back on **People and Households**, click **Update All Household Names** and confirm. Wait for the bell, then open its **Household name recompute finished** notification. | The console opens on **People and Households**, scrolled to the **Household Names and Greetings** box, with focus on its heading. |
| 5 | Open each other section in turn: **General**, **Organization**, **Duplicate Manager**, **Addresses**, **Fundraising**, **Receipts**, **Rollups**, **Volunteers**, **Error Log**, **Data Manager**, **Modules**, **Automation**, **Access**, **Org Optimizer**, **Integrations**, **Org Checkup**. | Every setting is inside a bordered box with a Title Case heading, as listed in the admin guide's "Sections and their boxes". A section with no list, such as **Access**, shows one box headed with its own name. No setting that showed before is missing. |
| 6 | In the browser address bar, change the end of the console's address to `?c__section=Relationships` and press Enter. | **People and Households** opens, scrolled to the **Relationships** box. |
| 7 | Do the same with `?c__section=Households`. | **People and Households** opens, scrolled to the **Households** box. |
| 8 | Open **Getting Started** on the Home page, go to **Households** and click **Where This Lives in Settings**. | **People and Households** opens at the **Household Names and Greetings** box. |

**Cleanup:** leave **Keep households of deleted people** unticked (the default).

## T-SET-18: Keep a Shown Default as a Saved Choice

**Purpose:** confirm a setting that shows a default nobody saved can be kept as a saved choice in one click, through the normal save.
**Prerequisites:** admin user, then read-only user. **Digest frequency** (Error Log), **Years unchanged before flagging a person** and **Days without login to flag a user** (Org Optimizer) never saved in this org.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Error Log**. | No banner shows at the top of the section. **Digest frequency** shows **Daily**, with a **Default** badge under it and a **Keep This Setting** button beside the badge, inside the **Error Digest** box. A setting already saved shows no badge. |
| 2 | Click **Keep This Setting** under **Digest frequency**. | "Your settings are saved." The badge and the button are gone, and **Digest frequency** still shows **Daily**. |
| 3 | Open **General** and read **Recent Changes**. | The top row is **Digest frequency**, old value empty, new value **Daily**, with your name. |
| 4 | Open **Org Optimizer**. Change **Days without login to flag a user** to `120` without saving. | Its badge and button are gone; **Years unchanged before flagging a person** still shows **5** with its badge and button. |
| 5 | Click **Keep This Setting** under **Years unchanged before flagging a person**. | "Your settings are saved." Its badge is gone, **Days without login to flag a user** still shows `120` and the save bar still says "1 unsaved change". Click **Discard**: it shows **90** again, with its badge. |
| 5A | Open **Org Optimizer** again after **Discard** (or reload it) with **Days without login to flag a user** and **Years unchanged before flagging a person** still showing their **Default** badges. Do not change anything. | A bar docks to the bottom with the one **Save All Defaults** button (no **Discard**), saying how many settings in this section show a default that was never saved. Click it: "Your settings are saved." Both badges are gone, and **Recent Changes** on **General** has a row for each. |
| 5B | Open a section with an unsaved default (for example reset by an org that never saved it), change another value there and look at the bar. | The button now reads **Save**, with **Discard**, and the text ends "Save also keeps the defaults shown here that were never saved." Click **Save**: the change and the defaults are saved in one save, each as its own **Recent Changes** row. A section with no unsaved default and no change shows no bar. |
| 6 | Sign in as the read-only user and open **Org Optimizer**. | **Days without login to flag a user** has its **Default** badge with no **Keep This Setting** button. |
| 7 | As an admin in an org with Person Accounts where **How people belong to a household** was never saved, open **People and Households**. | In the **People** box it shows **One household per person (simple)** with a **Default** badge under it and no **Keep This Setting** button, because BarnCRM would choose the flexible way for this org. In an org without Person Accounts or Nonprofit Cloud the same row has the button. |
**Cleanup:** none. The values kept are the defaults BarnCRM was already using, so nothing behaves differently.

## T-SET-18B: Blank Settings Say What They Mean

**Purpose:** confirm no setting on Organization or Error Log is a blank box with nothing said, and that Company Information is offered but never used until saved.
**Prerequisites:** admin user; an org where **Organization legal name**, the organization address and **Digest recipients** were never saved (note and clear them if they were), and Company Information (Setup, Company Settings) has a name and a full address.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Error Log**. | **Digest recipients** is empty, reads **Everyone with the Manage BarnCRM Settings permission** in grey inside the box, and has a **Default** badge with no **Keep This Setting** button. |
| 2 | Open **Organization**. | **Organization legal name** reads **Not set** in grey, with a **Default** badge and, under the box, "Company Information in Salesforce Setup has (your company name)." with **Use This Value**. Every empty address box reads **Not set**. Above the address, "No address is saved yet. Company Information in Salesforce Setup has (the address)." with **Use This Address**. With Fundraising, the tax identification number and receipt rows read **Not set** too. |
| 3 | Click **Use This Value**. | The legal name box holds the company name; the offer is gone; the save bar says "1 unsaved change". Nothing is saved yet. Click **Discard**: the box reads **Not set** again. |
| 4 | Click **Use This Address**, then **Save Address**. | The address boxes hold the company address (a second street line in **Street 2**), "Organization address saved.", and the offer does not come back after a reload. |
| 5 | Sign in as the read-only user and open **Organization**. | The **Not set** text and badges show; there is no **Use This Value** or **Use This Address**. |

**Cleanup:** clear the organization address (or set back what you noted) and save.

## T-SET-19: Finish Setup for a Module Whose Setup Never Ran

**Purpose:** confirm Org Checkup and the Modules page flag a module whose setup steps never ran (source copied in by hand), Finish Setup runs them, and the flag clears.
**Prerequisites:** admin user and the read-only user (T-SET-13). An org deployed with `scripts/org/deploy-packages.sh <alias>` (default settings), which runs every module's setup steps, or installed as packages.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Modules**. | No row says "Its setup steps never ran". |
| 2 | Imitate a module copied in by hand: in Setup, open **Custom Settings**, **BarnCRM Settings**, **Manage**, **Edit** the org default, remove `Giving` from **Modules Setup Run** (leave the rest, comma separated) and save. | Saved. |
| 3 | Back in **Modules**, click **Check again**. | Only the **BarnCRM Fundraising** row says "Its setup steps never ran, which happens when source is copied in by hand. Finish Setup runs the steps a package install runs." and has a **Finish Setup** button. |
| 4 | As the read-only user, open **Modules**. | The same sentence on **BarnCRM Fundraising**, with no **Finish Setup** button. |
| 5 | As admin, open the **Org Checkup** tab and run Org Checkup. | A warning **Setup Never Ran for BarnCRM Fundraising** names the module and has **Finish Setup**. |
| 6 | Click **Finish Setup**, then **Confirm**. | **Done. Setup steps ran for: BarnCRM Fundraising.**, and the report re-runs without the warning. |
| 7 | Open **Modules**. | No row says "Its setup steps never ran". |
| 8 | Repeat step 2, then in **Modules** click **Finish Setup** on the **BarnCRM Fundraising** row. | The sentence and the button go away. No error shows, although Fundraising's steps had already run once: they only add what is missing, so the org has one General Fund and one of each receipt letter, not two. |
| 9 | Open **General** and scroll to **Recent Changes**. | **Finish Setup** and **Org Checkup: Finish Setup** each list **BarnCRM Fundraising**, with your name. |
| 10 | In a scratch org where nobody holds **Manage BarnCRM Settings** (remove BarnCRM Admin from every user), repeat step 2, then open **Modules** as a System Administrator. | **Finish Setup** shows on the **BarnCRM Fundraising** row (no other button does). Click it: the steps run and the notice goes away. Give BarnCRM Admin back to one user: a System Administrator without it no longer sees the button. |

**Cleanup:** None: **Modules Setup Run** lists Fundraising again.

## T-SET-20: Needs a Change in Setup Opens the Right Setup Page

**Purpose:** confirm every **Needs a Change in Setup** note gives one sentence on why, numbered steps, and an **Open in Setup** button that opens the right Setup page in a new tab, and that **Check Again** re-reads a check.
**Prerequisites:** an admin user with **BarnCRM Admin**, and a second user with settings access (Manage BarnCRM Settings) but neither BarnCRM Admin nor **BarnCRM Metadata Admin** (for step 1). Deliverability **Access level** is **All email**. Fundraising and Mirror installed for steps 7 to 10 (skip them on a Core-only org). A note whose change is already made is not shown at all.

| Step | Action | Expected result |
|---|---|---|
| 1 | As the user with settings access but neither BarnCRM Admin nor Metadata Admin, open **BarnCRM Settings**, **General**, and click **Open in Setup** on the **Lists You Can Add To** note. | The note shows **Not done yet** with a warning icon and **Check Again**. A new browser tab opens **Permission Sets**. The BarnCRM tab is unchanged. Every note in this test shows one line under **Needs a Change in Setup**, the button, and **Show Steps**, closed; opening **Show Steps** shows one sentence on why and 2 to 4 numbered steps (here: click BarnCRM Admin, or BarnCRM Metadata Admin; click Manage Assignments, then Add Assignment; tick the person, then click Next and Assign). |
| 1a | As the admin with BarnCRM Admin, open **General**. | No **Lists You Can Add To** note is shown: BarnCRM Admin already holds the permission. The note does not mention the Apex Settings switch. |
| 1b | Assign the first user **BarnCRM Metadata Admin** in Setup, then back on **General** click **Check Again**. | The note is gone, and stays gone after a reload. |
| 2 | Click **Duplicate Manager**, then **Open in Setup**. | A new tab opens **Duplicate Rules**. |
| 3 | Click **Rollups**, then **Open in Setup**. | A new tab opens **Object Manager**; the first step says to click the object the rollup totals onto. |
| 4 | Click **Error Log**. | No email note: the org already sends all email. |
| 5 | In Setup, **Deliverability**, set **Access level** to **System email only** and save. Back in BarnCRM, reload and click **Error Log**, then **Open in Setup** on the note. | The note shows **Not done yet** and **Check Again**; a new tab opens **Deliverability**. Set **Access level** back to **All email**, save, click **Check Again**: the note goes without reloading. |
| 6 | Click **Access**, then **Open in Setup** on the note. | A new tab opens **Permission Sets**. |
| 7 | Open **Fundraising**, **Thank-Yous**. Click **Open in Setup** on each note in turn. | The From address note opens **Organization-Wide Addresses** and the template note opens **Classic Email Templates**. There is no email note while the org sends all email; with **System email only** it shows, opens **Deliverability** and has **Check Again**. |
| 8 | Open **Receipts**, then **Open in Setup** on the note. | A new tab opens **Lightning App Builder** (the Lightning Pages list). There is no note about Fundraising permission sets. |
| 9 | Open **Fundraising**, **Campaign Sync**. Click **Open in Setup** on each of the two notes. | The Campaign access note opens **Permission Sets**; the Marketing User note opens **Users**. |
| 10 | Open **Fundraising**, **Opportunity Sync**, then **Open in Setup**; then open **Accounting Export**. | **Permission Sets** opens. **Accounting Export** shows no **Needs a Change in Setup** note. |

**Cleanup:** None, if Deliverability is back to **All email**.

## T-SET-21: A Setting Added in an Upgrade Starts at Its Shipped Value

**Not run.** The settings store holds only values an org saved, so a setting added in an upgrade has no saved value and reads its shipped default; there is no upgrade step to test. The number is kept so later test numbers stay the same.

## T-SET-22: Nightly Job Names, Template Names and Descriptions

**Purpose:** confirm nightly jobs are named in one style and that shipped names read in title casing.
**Prerequisites:** the admin user; Fundraising and Programs installed.

| Step | Action | Expected result |
|---|---|---|
| 1 | In an org where they were never scheduled, choose **Start Scheduled Jobs**, then open Setup, **Scheduled Jobs**. | The names read "BarnCRM Fundraising Installment Top Up", "BarnCRM Fundraising Installments Overdue", "BarnCRM Fundraising Donor Levels" and "BarnCRM Fundraising Ask Reminders". When scheduled, the other two read "BarnCRM Fundraising Thank-Yous" and "BarnCRM Fundraising Pledge Reminders", and the two gift syncs read "BarnCRM Fundraising Opportunity Sync" and "BarnCRM Fundraising Gift Transaction Sync". |
| 2 | Open **BarnCRM Settings**, **General**, panel **Nightly Jobs**. | Each scheduled job shows as scheduled; none is offered for scheduling again or shown twice. |
| 3 | Open **Data Manager**, select **Import a File**, and open the **Template** picker. | Template names are in title casing, for example "Generic Gift List" and "NPSP: Opportunities and Payments". A template you renamed keeps your name. |
| 4 | Open the **Programs Admin** permission set in Setup. | Its description names case notes and service deliveries. |

**Cleanup:** leave the jobs scheduled as they were.

## T-SET-23: Settings Save Cues, Setting Names, Org Checkup and Error Log Links, Narrow Screens

**Purpose:** confirm a panel says it saves on its own, the save bar says what it covers, setting names read as form labels, Org Checkup and Error Log open Org Optimizer, and a narrow screen gets a Section box.
**Prerequisites:** admin user; the Org Optimizer and Households features on.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **People and Households**. | Setting names are in sentence case (**Create households automatically**, **Delete households left empty**); box titles stay in Title Case. The household naming panel shows **Saves on its own** by its heading and its **Save** button at the top of the panel. |
| 2 | Tick **Delete households left empty** (do not save). | The save bar reads "1 unsaved change in this section". |
| 3 | Open **General** without saving. | The save bar reads "0 unsaved changes in this section and 1 in other sections". Click **Discard**. |
| 4 | Open **General** and open **Limits and Retention** at the bottom. | **Records per batch in imports** and **Batch size for bulk edit and delete** each read 200; each description says to lower it only after a limit error. Open **Import**: the first row's button reads **Open Super Importer**. |
| 5 | Open **Org Checkup** and click **Open Org Checkup**. | The **Org Checkup** tab opens, showing the last run (it does not start a new one). |
| 6 | Open **BarnCRM Settings**, **Error Log**. | The first box has **Open Error Log**; below it the digest settings only. Click it: the **Error Log** tab opens. Open **Automation**: an **Open Automation** button opens the **Automation Control** tab. |
| 7 | Narrow the browser window to phone width (or open on a phone) and reopen **BarnCRM Settings**. | The section list is replaced by a **Section** box under the search. Choose **Addresses**: the Addresses section shows and focus moves to its first box heading. |
| 8 | Log in as a user who can open BarnCRM Settings but has neither Record Finder and Export nor Manage BarnCRM Settings, and open **Org Checkup**, then **Error Log**. | Org Checkup shows the Org Checkup report itself, with no **Open Org Checkup** button; Error Log has no **Open the Error Log** button. |

**Cleanup:** none.

## T-SET-24: Module Turn Off Confirmation, Turn On BarnCRM Feature List and Household Name Parts

**Purpose:** confirm Turn Off asks first, Turn On BarnCRM names the default features, and the name pattern parts insert by click and by drag.
**Prerequisites:** admin user; an installed module that is on (Fundraising); for step 3, a fresh org where Turn On BarnCRM has not run (or reopen Getting Started and open step 1).

| Step | Action | Expected result |
|---|---|---|
| 1 | **BarnCRM Settings**, **Modules**, on **BarnCRM Fundraising** click **Turn Off**, then **Cancel**. | A window titled "Turn Off BarnCRM Fundraising?" says its automation stops, its records stay, and its tabs stay visible (change a role on the Access page to hide them). After **Cancel** Fundraising is still on. |
| 2 | Click **Turn Off** again and confirm with **Turn Off**. Then **Turn On**. | The row reads **Installed and off**, then back on. |
| 3 | On **Home**, open step 1 of Getting Started, **Turn On BarnCRM**. | Under **What should BarnCRM turn on?** each default feature is listed by name, ticked, with a help icon, and a line reads "You can turn each one on or off later in BarnCRM Settings." |
| 4 | **People and Households**, household naming panel: click in **Household name pattern** before `Family`, then click the `{FirstName}` part under it. | `{FirstName}` is added at the cursor with spaces around it, the preview updates, and a screen reader hears "Added {FirstName} to Household name pattern." |
| 5 | Drag the `and` part (on a touch screen, press and hold, then drag) onto the formal greeting box and let go between two words. | `and` is added where you let go and the preview updates. Do not save. |
| 6 | Reload the page. | The patterns are back to their saved values. |

**Cleanup:** turn Fundraising back on if step 2 left it off.

## T-SET-25: One Nightly Run

**Purpose:** confirm every nightly job runs from the one schedule, in order, and the panel shows each job's result.
**Prerequisites:** the admin user.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open Setup, **Scheduled Jobs**. | One **BarnCRM Nightly Jobs** job at midnight, plus **BarnCRM Tab Access Check**; no other BarnCRM nightly job. |
| 2 | Open **BarnCRM Settings**, **General**, **Nightly Jobs**. | Says the run is scheduled; lists each job in time order with its time and On or Off. |
| 3 | Delete **BarnCRM Nightly Jobs** in Setup, then reload the panel. | Says it is not scheduled and shows **Start Scheduled Jobs**. Org Checkup lists **Nightly Jobs Are Not Scheduled**. |
| 4 | Press **Start Scheduled Jobs**. | The panel says it is scheduled. |
| 5 | On the **Error Log** section, press **Stop Daily Run**; back on **Nightly Jobs**. | The Error Log digest reads Off; the run stays scheduled. |
| 6 | The next morning, read the panel. | Each job shows a last run and a result (Done, Done With Errors, Skipped for jobs that are off). |
| 7 | Sign in as a user without Manage BarnCRM Settings and open the panel. | The list shows; there is no Schedule button. |
| 8 | As the admin, open **General**, **Limits and Retention**, then **Org Optimizer**, **Thresholds and Retention**. | General shows its "Days to keep" settings with their defaults (settings changes 730, merge history 365, import history 365) and Org Optimizer shows field usage counts at 730; the panel lists **Record Cleanup** at 1:20, On. |
| 9 | Set **Days to keep merge history** to 5 and save. | A value below 30 is not accepted (the range is 30 to 3650). Set it back to 365. |

**Cleanup:** press **Schedule Daily Run** on the Error Log section again.

## T-SET-26: A Setting That Picks From Another Field's Values

**Purpose:** confirm a Picklist From Field setting offers only active values, keeps a retired saved value, and falls back to a text box when the field is absent.
**Prerequisites:** the admin user; BarnCRM Fundraising installed. For steps 1 to 3, an org with Nonprofit Cloud (Gift Transaction Status); for step 4, an org without it.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Fundraising**, **Sync with Salesforce Records**. | **Status given to copied Gift Transactions** is a dropdown showing `Paid` (the default, with the Default badge); it lists only the active Gift Transaction Status values. |
| 2 | Choose another value and save. | The save succeeds and the page keeps the choice. Recent changes lists it. |
| 3 | In Setup, make that Status value inactive; reload the setting. | The dropdown still shows the saved value, and saving the section keeps it. |
| 4 | In an org without Nonprofit Cloud, open the same setting. | A text box showing `Paid`; any text saves. |

## T-SET-28: Form Builder and Logic Model Builder Are Found by Their Settings Rows

**Purpose:** confirm Form Builder and Logic Model Builder show as installed through the settings row each ships, not an object name, and the row opens the module's tab.
**Prerequisites:** the admin user; Form Builder and Logic Model Builder installed, **Show Nonprofit Modules** ticked.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Modules**. | **BarnCRM Form Builder** and **BarnCRM Logic Model Builder** read **Installed**. |
| 2 | Open the **Forms** section (under People), then select **Open Forms**. | The Forms tab opens on its list view. |
| 3 | Open the **Logic Models** section (under Programs), then select **Open Logic Model Builder**. | The Logic Models tab opens on its list view. |
| 4 | In an org with Core only, open **BarnCRM Settings**. | No Form Builder or Logic Models section; **Modules** lists both as not installed. |

## T-SET-29: Admin and Read Only Permission Sets Match Staff

**Purpose:** confirm BarnCRM Admin adds only its intended extras to BarnCRM Staff, and BarnCRM Read Only is the read-only view of Staff.
**Prerequisites:** a scratch or test org with Core deployed; access to Setup, **Permission Sets**.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Read Only Access**, **Object Settings**, **Merge Settlement Ready**. | **Read** is ticked and **Create** is not; the set cannot publish the event. |
| 2 | In the same set open **Error Log Event**. | **Read** and **Create** are ticked, the same as BarnCRM Staff. Sign in as the read-only user, cause an error, and open the Error Log as an admin: the entry is there, written through the event. |
| 3 | Open **BarnCRM Admin Access**, **Object Settings**, **Contact**, then field permissions. | Email, Phone, Mobile Phone, Home Phone, Mailing Address, Title, Birthdate, Email Opt Out, Fax Opt Out and Do Not Call are listed with Read and Edit: the import templates and Load Sample Data write them in user mode, Person Erasure empties them, and the opt-outs must never be dropped from a migration file (see the admin guide, Importing, Fields the BarnCRM Admin Role Can Import). |
| 4 | Open **Governance Hub Read Only**, **Object Settings**, **Policy Acknowledgment**. | **Edit** is ticked and **Create** is not, as for Governance Hub Staff. As a read-only user answer your own acknowledgment on the hub: it saves. Marking another person's request Acknowledged (Data Loader or a flow) is refused with "Only the person asked can acknowledge this." |

**Cleanup:** none.

## T-SET-30: Settings Are Custom Metadata You Can Deploy

**Purpose:** confirm a saved setting is a Setting Value record, a deployed one is read, BarnCRM keeps no other settings store, and Is Organization follows the record type setting.
**Prerequisites:** admin user; a second org or sandbox to deploy to; for step 6, at least one account of the organization record type.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**, **Limits and Retention**, set **Days to keep Error Log entries** to `90` and save. | "Saving...", then "Your settings are saved." In Setup, **Custom Metadata Types**, **Setting Value**, **Manage Records**: a record **Error_Log_Retention_Days** holds `90`. |
| 2 | Retrieve that record (`sf project retrieve start --metadata CustomMetadata:Setting_Value.Error_Log_Retention_Days`), change its value to `120` and deploy it to the other org. | The other org's **BarnCRM Settings** shows 120 for that setting, with no **Default** badge. |
| 3 | In Setup, edit the record and empty **Value**. Reload **BarnCRM Settings**. | The setting shows its default (180) with the **Default** badge. |
| 4 | In a package install without the Apex Settings switch (admin guide, Installing, Step 3), change any setting and save. | The page shows the refusal and the value on screen goes back to what is saved; the reason is in the **Error Log**. Turn the switch on and save again: it saves. |
| 5 | In Setup, open **Custom Settings**. | **BarnCRM Automation Control** is the only BarnCRM custom setting listed. |
| 6 | Choose a different **Record type for organizations** and save; after a minute open the **Organizations** list. | Accounts of the new record type are listed and those of the old one are not. Change an account's record type to the chosen one: it shows in the list at once. |

**Cleanup:** put the record type and **Days to keep Error Log entries** back as they were and save.

## T-SET-31: Limits and Retention Box, and One Home for Each Tool

**Purpose:** confirm batch sizes, run limits and keep-for-days values sit in a closed Limits and Retention box that search still reaches, and that Automation, Org Checkup and Error Log each open their own tab.
**Prerequisites:** admin user.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **General**. | **Limits and Retention** is the last box, closed, with a chevron beside its heading. No setting of it shows. |
| 2 | Choose the **Limits and Retention** heading. | The box opens and lists the two Records per batch settings, Rows imported first as a trial, Most rows in a Record Finder export, the Bulk Editor and Bulk Delete run limits, Days an import can be undone, When to delete an import's rows and the five Days to keep settings. Choose the heading again: it closes. |
| 3 | Open **Data Manager**. | Importing and Gift Matching on Import only; none of the limits shows here. |
| 4 | In the settings search, type `merge history` and choose **Days to keep merge history**. | **General** opens with **Limits and Retention** open and the setting focused. |
| 5 | Open **Automation**, then **Org Checkup**, then **Error Log**, and choose each **Open** button. | They open the **Automation Control**, **Org Checkup** and **Error Log** tabs. The Automation section shows no switches of its own. |
| 6 | Look at the section list. | Organization, People, Data, Fundraising (when installed), Programs (when installed), Activities (when installed), System, Error Log last; each section with its icon. |

## T-SET-32: Help Lines and Settings Shown Only When They Apply

**Purpose:** confirm each setting shows a one-line help under its name, and that a setting that depends on another shows and hides as that one changes, before saving, without losing a value.
**Prerequisites:** admin user; an org with Core, Memberships, Events and Projects deployed; **Send renewal reminders** (Memberships) unticked and saved; **Turn on Payments** ticked.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Memberships**. | Under each setting's name is one short grey line saying what it does; the info icon below it still opens the longer description. With a screen reader, moving onto a setting reads its name and then that line. |
| 2 | Look for the renewal reminder days and template. | They are not shown while **Send renewal reminders** is unticked. |
| 3 | Tick **Send renewal reminders** (do not save). | The reminder days and template appear at once. |
| 4 | Change the reminder days to `45`, then untick **Send renewal reminders**. | The two rows go again. The save bar still counts both changes. |
| 5 | Tick it again. | The rows return, and the days still read `45`. Select **Discard**. |
| 6 | Untick **Send renewal reminders** if it is ticked, and look at the save bar with nothing changed. | If it offers **Save All Defaults**, its count leaves out the hidden reminder rows; saving does not save them. |
| 7 | Type `days before a membership` in **Search settings**. | No result is offered to click. The search says the matching settings show once the setting they depend on is on, and lists **Days before a membership ends to remind (Memberships)** with "Shows when Send renewal reminders is on" under it. |
| 8 | Open **Projects** and untick **Track time and budgets** (do not save). | The professional services settings, billing, online payments, invoice due days and the invoice return page all hide together. Select **Discard**: they return. |
| 9 | Open **Payments** and untick **Turn on Payments** (do not save), then open **Events**. | The Events setting for taking payment online is hidden. Back on **Payments**, select **Discard**; on **Events** it shows again. |
| 10 | Open **Error Log** and, in the **Error Digest** box, set the digest frequency to every day (do not save). | The admin summary setting for the weekly digest hides; set the frequency back to once a week and it returns. Select **Discard**. |

**Cleanup:** None (every change was discarded).

## T-SET-33: Email Templates Are Chosen, and Save Keeps Only What It Should

**Purpose:** confirm template settings offer active templates, a hidden out-of-range number stops Save with a clear message, and Save never keeps the household choice in passing.
**Prerequisites:** the admin user; Memberships installed; an org without Person Accounts where nobody has saved **How people belong to a household**.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Memberships**, tick **Send renewal reminders** and open **Renewal reminder template name**. | A dropdown of your active email templates by name, showing the shipped renewal template. |
| 2 | Choose another active template and save. In Setup, make it inactive; reload the page. | The dropdown still shows the chosen template, and saving the section keeps it. |
| 3 | Set the reminder days to `500`, untick **Send renewal reminders**, and click **Save**. | Nothing is saved. The message names the reminder days setting, its range of 1 to 365, and that it shows when **Send renewal reminders** is on. Select **Discard**. |
| 4 | Open **People and Households**, change **Create households automatically**, and save. Reopen the section. | **How people belong to a household** still carries the **Default** badge: Save did not keep it. Put the setting back and save. |

**Cleanup:** choose the shipped renewal template again and make the other template active.

## T-SET-34: Turning a Shipped Entry Off Needs Manage BarnCRM Settings

**Purpose:** confirm Metadata Admin alone adds the org's own entries but cannot turn a shipped relationship type or match source off.
**Prerequisites:** a user with **BarnCRM Metadata Admin** and the **Duplicate Manager** tab, but no BarnCRM Admin and no Manage BarnCRM Settings.

| Step | Action | Expected result |
|---|---|---|
| 1 | As that user, open **BarnCRM Settings**, **General**, **Lists You Can Add To**. | Under **Relationship types**, **Shipped with BarnCRM** has no row menu, and a line above it says turning a shipped row off or on also needs Manage BarnCRM Settings. **Add** still works. |
| 2 | Open **Duplicate Manager**, **Matching Logic**. | Each shipped source shows its status and no switch, with the same line above the list. The organization's own sources keep their switch. |
| 3 | As the admin user (BarnCRM Admin), repeat steps 1 and 2. | The shipped row menu and the shipped source switches are there, and no line about the permission shows. |

**Cleanup:** None.
