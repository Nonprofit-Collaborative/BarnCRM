# Public Site

## What It Does

Some BarnCRM pages are open to people with no Salesforce login: public forms, the address
Stripe and PayPal send payment news to, and the address another app posts webhooks to. All of
them sit on one **Salesforce Site**. You set the Site up once in Setup, and every module that
needs it uses the same one. Experience Cloud is not needed.

BarnCRM keeps the people on your Site away from your data. The Site's guest user gets **no
access to any record**: each module gives it only the page or address it serves, through a guest
permission set, and anything sent in is stored and handled later by BarnCRM, never as the
visitor.

## Where It Comes From

The Site check is part of BarnCRM Core, in both editions. It does something only while a module
that serves public pages is installed and turned on:

| Module | Serves | Guest permission set | Gives the guest user |
|---|---|---|---|
| BarnCRM Form Builder and Portals | Public forms, while a public form is published | Form Builder Public Guest | The public form page and its Apex class, nothing else. |
| BarnCRM Payments | The payment receiver, always while installed | Payments Webhook Guest | The address the processor calls and access to the processor credentials (never their values), so public pages can start checkouts. |
| BarnCRM Integration Builder | The webhook receiver, while a published recipe receives webhooks | BarnCRM Integration Builder Webhook Guest | The webhook receiver class and nothing else: no object, field, record, connection or key. |

## Setting Up the Site (Once)

Salesforce requires these steps in **Setup**, and no app can do them for you:

1. **Setup > Sites**: register your Sites domain, if the org has none yet.
2. Select **New** and give the Site a label and name. For public forms, set **Active Site Home
   Page** to **FormsPublic**; otherwise leave the home page as it is. Save.
3. For public forms: under **Site Visualforce Pages**, add **FormsPublic** if it is not listed.
   Open **Public Access Settings** only if you want to check it: the guest user needs no object
   access for any BarnCRM page.
4. Choose the Site's default owner for records its guest user creates, if Salesforce asks.
5. **Activate** the Site.
6. Open **Org Checkup** in Settings and select **Give Guest Access** if it is listed (see below).

Two more steps apply to public forms only, and are on the [Form Builder](forms.md#setting-up-a-site-once)
page: allowing guest file uploads and checking email deliverability.

## Seeing the Site in Settings

**Settings > Organization > Public Site** shows each active Site with its address, read from
Setup, or **No active Site.** It cannot be changed there: select **Open in Setup** to go to
**Sites**.

## Org Checkup

Org Checkup asks every installed, turned-on module whether it serves public pages now, then
checks the Site once for all of them:

| Check | Severity | What to do |
|---|---|---|
| No Active Site for Public Pages | Warning | Names the modules that need a Site. Do the steps above. |
| A Site Guest User Is Missing Guest Access | Warning | Lists each Site and the guest permission set its guest user lacks. Select **Give Guest Access**: it gives each of them every set listed, as you, so you need Assign Permission Sets. |
| A Site Guest User Can Read People or Organizations | Error | Remove Read on Contact and Account from the guest user's profile and permission sets in Setup. No BarnCRM public page needs it, and BarnCRM never changes it for you. |

A module's own checks (for example public form processing, or a processor not connected) stay
on its own page: [Form Builder](forms.md), [Payments](payments.md) and
[Integration Builder](connector.md).

## Common Mistakes

- **A second Site for each module.** One Site serves every module. A second Site works, but each
  guest user needs the guest sets, and Org Checkup lists each one.
- **Giving the guest user object access.** No BarnCRM public page needs it. If Org Checkup
  reports that a guest user can read people or organizations, remove that access.
- **Pointing an app at the Salesforce login address** instead of the Site address the module's
  setup page shows.

## Removing It

Before uninstalling a module that serves public pages, remove its guest permission set from
each Site guest user that holds it. Deactivate the Site in Setup once no module needs it.
