# Address Verification

## What It Does

Address Verification, part of the optional **BarnCRM Admin and Data Management** package, checks your United
States addresses with your organization's own **Smarty** account, and marks each one **Verified** or
**Failed** in its **Verification Status**, with the **Latest Verified Date** of the last success.
A report or a Record Finder query on those two fields shows which mailing addresses to fix before a
mailing. With **Save Smarty's corrected spelling** on, a verified address also takes the service's standard
spelling, such as "123 Main St" for "123 main street".

BarnCRM sells no lookups. You bring your own Smarty account and key, and every lookup counts
against that account's allowance.

## Before You Install

- Offered in both editions (see [Module Manager](module-manager.md)). It needs BarnCRM Core only.
- A **Smarty** account (smarty.com). Its free plan has a monthly allowance and needs no billing
  account. Create a **secret key** pair in your Smarty account; you need its **Auth ID** and
  **Auth Token**. Smarty checks United States addresses only.
- Another verification app may already write Verification Status and Latest Verified Date. Use
  one or the other: switch this module's automation off (below) if you keep the other app.

## Setting It Up

1. Install the BarnCRM Admin and Data Management package from **BarnCRM Settings**,
   **Modules** (see [Module Manager](module-manager.md)).
   Holders of BarnCRM Admin get **Address Verification Admin**.
2. Enter your Smarty key in Salesforce **Setup** (see
   [Entering the Key in Setup](#entering-the-key-in-setup)).
3. Select **Address Verification Setup** and, on the Smarty card, **Check Connection**. It
   looks up one sample address through Smarty (this counts as one lookup) and, when Smarty
   answers, reads **Connected**. Nothing is checked until it does.
4. Give **Address Verification User** to everyone whose saves should be checked at once (see
   [Access](#access)).
5. Select **Verify Waiting Addresses** to check the addresses you already have, up to the nightly
   limit, in the background.

Checking a connection, **Disconnect** and starting a check need the **Manage BarnCRM Settings**
permission. **Disconnect** asks you to confirm, then marks Smarty not connected, so nothing is looked up;
its key stays on the External Credential until you remove it in Setup. It shows only while Smarty is connected.

### Entering the Key in Setup

The key is kept by Salesforce on an External Credential the module ships empty, never by
BarnCRM: its code cannot read, show or store it. The Smarty card on Address Verification Setup
names the credential, principal and parameters, with the steps:

1. **Setup > Named Credentials**, then the **External Credentials** tab.
2. Open **BarnCRM Smarty**.
3. Under **Principals**, edit `Barn_Smarty_Key`.
4. Add each **Authentication Parameter**, named exactly as the card says, and save: `AuthId`
   (the Auth ID) and `AuthToken` (the Auth Token). They are sent in an Authorization header,
   never in the address of the call.
5. Back on Address Verification Setup, select **Check Connection**.

To change a key later, edit the parameter's value the same way and check the connection again.
With a namespaced package install, the names on the card carry the package prefix; use them as
shown.

## A Five-Minute Walkthrough

Do this as Maria, with the sample data loaded and your Smarty Auth ID and Auth Token ready.

1. Enter the key in Setup as described in Entering the Key in Setup: **BarnCRM Smarty**,
   principal `Barn_Smarty_Key`, parameters `AuthId` and `AuthToken`.
2. Back in BarnCRM, select **Address Verification Setup**. On the Smarty card, click **Check
   Connection**. The card says Smarty is connected and that one test lookup was made, which
   counts against your Smarty account.
3. On the **Access** page, give yourself **Address Verification User**, so your own saves are
   checked at once.
4. Open a person who has a current United States address and change the address's street, for
   example to `123 main street`, then save. The address goes back to **Unverified** at once.
5. Wait a moment and open the address again. **Verification Status** reads **Verified** and
   **Latest Verified Date** is today. With **Save Smarty's corrected spelling** on, the street also reads
   `123 Main St`.
6. Change the address's street to something Smarty cannot find and save. Wait a moment. The
   status reads **Failed** and **Latest Verified Date** keeps the earlier date.
7. On Address Verification Setup, click **Verify Waiting Addresses**. The page says
   `Started.` and that waiting addresses are checked in the background.

## Settings

All in **BarnCRM Settings**, **Addresses** (see [Saving Your
Changes](barncrm-settings.md#saving-your-changes)). Whether Smarty
is connected is not a setting: Check Connection and Disconnect record it at once.

| Setting | Default | What it does |
|---|---|---|
| Check addresses with Smarty on save | On | Checks a current address within moments of it being added, or its street, city, state, postal code or country changing. |
| Save Smarty's corrected spelling | Off | A verified address also takes Smarty's street, city, state and postal code. The country is never changed. |
| Re-check verified addresses (months) | 12 | The nightly check looks up a verified address again after this many months. 0 never re-checks. |
| Most addresses checked each night | 200 | The most addresses the nightly check looks up in one night, oldest first. 0 stops the nightly check. Set it to what your Smarty plan covers. |

## When Addresses Are Checked

- **When saved.** A change to the street, city, state, postal code or country sets the address
  back to **Unverified** at once, then it is looked up moments later. Up to 50 addresses of one
  save are looked up this way; the rest, and addresses saved by an import or another background
  job, wait for the nightly check.
- **Every night**, in the [nightly run](nightly-jobs.md) as **Address Verification** at 3:50 AM:
  current addresses that are Unverified, and verified ones older than the re-check months, oldest
  first, up to the nightly limit. The step runs only while the module is on and Smarty is
  connected.
- **Now**: **Verify Waiting Addresses** on Address Verification Setup starts the same check.

Only **Current** addresses are checked; Former and Undeliverable ones never are. An address whose
country is not blank, US, USA or United States is left Unverified.

## What Is Written

| The service says | Verification Status | Latest Verified Date | Street, city, state, postal code |
|---|---|---|---|
| A deliverable address | Verified | Today | Standardized only with Apply Corrections on |
| Not found, or only part of it confirmed | Failed | Unchanged (the last success) | Unchanged |
| An error (wrong key, allowance used up, no answer, no access to the credential) | Unchanged (Unverified) | Unchanged | Unchanged |

A Smarty error is logged once per run in the [Error Log](error-log.md) and the addresses are tried
again the next night. A call that cannot use the credential at all (no key in Setup, or a person
without access to it) stops that run at once, so nothing else is tried. The module looks up and
writes as the person who saved the address, or as whoever scheduled the nightly run.

## Switching It Off

- **Automation**: the **Address Verification: check on save** switch on the [Automation](automation-control.md)
  page stops the on-save check and leaves Verification Status alone; Pause All covers it too.
- **Nightly**: the **Address Verification** switch on the Nightly Jobs panel stops the nightly
  check.
- **Module**: Turn off in the Module Manager stops both.

## Common Mistakes

**Nothing is checked, and Check Connection fails.** The card says the provider `could not be
reached through its Named Credential`, with Smarty's answer. In Setup, check that `AuthId` and
`AuthToken` are on the principal exactly as the card names them, and that your permission sets
give access to that principal. The Error Log has the detail. Then click **Check Connection**
again.

**Saved addresses stay Unverified until the next morning.** The person saving does not hold
**Address Verification User**, so no lookup is queued on save. The nightly check, which runs as
the admin who scheduled it, picks them up, and the Error Log gets one Warning a day saying so.
Add the permission on the **Access** page.

**`Smarty did not answer for ... addresses. They stay Unverified and are tried again tonight.`**
The key is wrong or missing, the person saving lacks access to it, or your Smarty allowance is
used up. Check the key, the permission, and your Smarty plan, and set **Most addresses checked each night** to what the plan covers.

**An address outside the United States stays Unverified.** Smarty checks United States
addresses only, and an address whose country is not blank, US, USA or United States is left
alone, as are Former and Undeliverable addresses. This is expected; do not wait for it.

**`Only someone with the Manage BarnCRM Settings permission can check a connection, disconnect
or start a check.`** Ask a BarnCRM Admin to do it, or to assign you the BarnCRM Admin permission
set.

**`Nothing was started: the module is off, the provider is not connected, or the nightly limit
is 0.`** Turn the module on, check the connection, and set **Most addresses checked each night**
above 0, then click **Verify Waiting Addresses** again.

## Org Checkup

While the module is on, [Org Checkup](health-check.md) reports:

- **Address Provider Is Not Connected** (warning): **Check Connection** has not succeeded for
  Smarty, so nothing is checked. Org Checkup makes no test lookup itself, since
  each one counts against your account.
- **Addresses Are Waiting To Be Verified** (information): current addresses Unverified for more
  than 30 days, with the count. Raise the nightly limit, select Verify Waiting Addresses, or
  check whether they are outside the United States.

## Access

| Permission set | Who gets it | What it allows |
|---|---|---|
| Address Verification Admin | BarnCRM Admin holders, and the installer | The Address Verification Setup tab, and access to the Smarty credential (never its values) |
| Address Verification User | Whoever you choose, on the **Access** page (never given automatically) | Access to the Smarty credential (never its values), and nothing else |

A lookup on save runs as the person saving, and Salesforce lets it use the credential only when
that person has access to it. In BarnCRM, open the **Access** page, choose **Address Verification
User** among the extra permissions and add it to the staff whose saves should be checked at once
(see [Access](access.md)). Without it, no lookup is queued when they save: their new and
changed addresses stay Unverified until the nightly check, which runs as the admin who scheduled
it, and the Error Log gets one Warning a day saying so, not one per save. Nobody can read a key:
Salesforce keeps it encrypted on the External Credential.
