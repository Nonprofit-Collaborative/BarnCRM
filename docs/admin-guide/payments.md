# Payments

## What It Does

Payments lets BarnCRM take money online through **your own Stripe or PayPal account**. When
another BarnCRM module needs a payment (a paid event registration, an online gift, membership
dues), Payments sends the payer to Stripe's or PayPal's own checkout page, and records the
result when the processor reports it: paid, failed, refunded or cancelled. The money goes
straight from the payer to your account. BarnCRM never holds money and never sees or stores a
card number.

On its own, Payments takes no payments: the modules that charge (Events' paid
registration, Fundraising's online donations, memberships, donor portal payments, project
invoices) use it. Payments comes with BarnCRM Core, and its switch shows in BarnCRM Settings
once one of those modules is installed; then you can connect your processor and check the setup.

Your processor's secrets (the Stripe secret key, the PayPal client id and secret) are entered in
Salesforce **Setup**, on External Credentials that Payments ships empty. Salesforce keeps them
encrypted and adds them to each call to the processor; BarnCRM's code never reads, shows or
stores them.

## How to Turn It On

### Before You Start

- Payments is in **both editions** and comes with BarnCRM Core.
- It shows in BarnCRM Settings and Getting Started only once a module that takes payments is
  installed: Fundraising, Events, Memberships or Projects. Until then Payments counts as off.
- You need a Stripe account, a PayPal Business account, or both. BarnCRM charges nothing; the
  processor charges its usual fees to your account.
- You need a Salesforce Site, the one every BarnCRM public page shares (see
  [Public Site](public-site.md)). The processor sends its news to an address on it.

### Turning It On

**Turn on Payments**, in the **Payments** section of BarnCRM Settings, is on from the start
(see [Turn On Switches](barncrm-settings.md#turn-on-switches)). When Core is installed or
upgraded while Payments shows and is on, BarnCRM gives you, the person who installed it, the
**Payments Admin** permission set, and gives everyone who already has a BarnCRM role their
Payments permission set (see below). A module that takes payments, installed later, gives the
roles their Payments sets with its own. Unticking the switch stops checkouts and the receiver
(see Common Mistakes).

Payments has no app of its own: its **Payments** tab is in the **BarnCRM Console** app, and the
**Payments Setup** and **Payment Events** tabs are in the **BarnCRM Admin Console** app.

### Roles and Permission Sets

You never assign the Payments permission sets by hand. Give people their BarnCRM role on the
[Access](access.md) page, and Payments gives each role its set while it is on:

| BarnCRM role | Payments set they get | What they can do |
|---|---|---|
| Admin (anyone holding BarnCRM Admin) | Payments Admin | Everything: the settings, Payments Setup, every payment and processor event |
| Team Member, Fundraising Staff (Fundraising) | Payments Staff | See the payments shared with them (below) |
| Read Only | Payments Read Only | See the payments shared with them (below) |

Nobody changes a payment's status by hand: it comes only from the processor.

### Who Sees Which Payments

Payments are private. Payments Staff and Payments Read Only do not see every payment on their
own: each payment is shared, read only, with the public group **Payments Viewers**, and staff see
the payments they own and those shared with them. Payments Admin sees every payment.

BarnCRM creates the group when it first gives the Payments sets to BarnCRM's roles, with **All Internal Users** in it, so to
start with everyone a Payments set lets read payments sees them all. Each night BarnCRM creates
the group again if it was deleted, and shares every payment with it again. BarnCRM changes only
the **All Internal Users** member, and only when you change the preset below.

**Who Sees Payments** is a section of **Payments Setup** (for anyone who can manage BarnCRM
settings), saved at once for the whole organization:

- **Everyone with Payments access** (the default): the group holds All Internal Users.
- **Only people I choose**: All Internal Users are taken out within a minute, and a list appears.
  Type two letters of a name in **Find a person or public group**, click **Add**, and click the
  close icon beside a name to remove it. BarnCRM never puts All Internal Users back on its own;
  choosing **Everyone with Payments access** again does. The change is recorded in the
  settings change history.

Until you add people, only Payments Admin and each payment's owner see payments. Keep in the list anyone who
processes online donation page submissions: Fundraising reads the payment when it writes the
gift, so someone who cannot see the payment gets no gift written (the Error Log says which
payment).

Payments Staff, Payments Admin and Payments Webhook Guest also give access to the processor
credentials (never their values), so the people and public pages that start checkouts can call
the processor. Payments Read Only does not.

## Setting Up (About 20 Minutes)

### 1. Choose in BarnCRM Settings

Open **BarnCRM Settings**, **Payments**:

| Setting | Default | What it does |
|---|---|---|
| Processor | Stripe | The processor used when a module does not choose one. |
| Mode | Test | **Test** uses your processor's test keys and takes no real money. Switch to **Live** only after a test payment worked end to end. |
| Default currency | USD | The three-letter currency used when a module does not name one. Amounts are charged in the processor's own units: whole amounts where it takes no decimals (JPY and KRW at both, ISK at Stripe, HUF and TWD at PayPal), cents elsewhere. A three-decimal currency (BHD, IQD, JOD, KWD, LYD, OMR, TND) is refused, and no checkout starts. |
| Charge recurring payments automatically | Off | When on, a donor who pays a recurring gift online sets up automatic payments: the processor saves the card and charges it each period, and the donor can update the card from the donor portal. See [Automatic Recurring Payments](#automatic-recurring-payments). |
| Days to keep processor messages | 365 | How many days a processed payment event is kept before the nightly Record Cleanup deletes it. Anything from 30 to 3650. See [Payment Events Kept](#payment-events-kept). |

### Setting Up a Site (Once)

Payments uses the one Site every BarnCRM public page shares: if one is already active, there is
nothing to add. Otherwise set it up as [Public Site](public-site.md) shows. Org Checkup then
checks the Site and, with **Give Guest Access**, gives its guest user **Payments Webhook Guest**:
the address the processor calls and access to the processor credentials (never their values), so
public pages on the Site can start checkouts. The guest user gets no access to any record.

### Entering a Secret in Setup

Each processor's card on **Payments Setup** names its External Credential, principal and
parameters, with the steps. In general:

1. **Setup > Named Credentials**, then the **External Credentials** tab.
2. Open the credential (**BarnCRM Stripe** or **BarnCRM PayPal**).
3. Under **Principals**, edit the principal (`Barn_Stripe_Key` or `Barn_PayPal_App`).
4. Add each **Authentication Parameter**, named exactly as the card says, with its value, and
   save. To change a secret later, edit the parameter's value the same way.
5. Back on **Payments Setup**, select **Check Connection**.

With a namespaced package install, the names on the card carry the package prefix; use them as
shown.

### 2. Connect Stripe

1. In your Stripe Dashboard, turn on **Test mode** (while Mode is Test).
2. **Developers > API keys**: copy the **Secret key** (`sk_test_...`). A restricted key with
   write access to Checkout Sessions and read access to Events and Balance works too.
3. In Setup, on the **BarnCRM Stripe** External Credential, principal `Barn_Stripe_Key`, add the
   parameter `SecretKey` with that key (see [Entering a Secret in Setup](#entering-a-secret-in-setup)).
4. Open **Payments Setup** in BarnCRM and select **Check Connection** on the Stripe card. It
   reads **Connected** and says which mode the key is for.
5. On Payments Setup, select **Generate Token** (or, if a token was made before and you no
   longer have the addresses, **Regenerate Token**). Copy the **Stripe address** it then shows,
   for example
   `https://yourorg.my.salesforce-sites.com/services/apexrest/barn/barncrm/payments/v1/stripe?token=...`
   (with no `barn/` in an org where BarnCRM was deployed from source; the page always shows the
   right one).
   Copy all of it: the random token after the question mark is what lets Stripe's posts in, and
   a post without it is refused and stores nothing. The token is shown only this once: BarnCRM
   keeps a fingerprint (hash) of it, never the token, so copy the PayPal address now too if you
   use PayPal.
6. In Stripe, **Developers > Webhooks > Add endpoint**: paste the address and choose these
   events: `checkout.session.completed`, `checkout.session.async_payment_succeeded`,
   `checkout.session.async_payment_failed`, `checkout.session.expired`, `charge.refunded`,
   `payment_intent.payment_failed`, and, for automatic recurring payments, `invoice.paid`,
   `invoice.payment_failed` and `customer.subscription.deleted`. Save. You do not need the
   signing secret: BarnCRM fetches each event back from Stripe with your secret key and uses only
   Stripe's own copy, so a forged message is never applied.

### 3. Connect PayPal

1. At developer.paypal.com, **Apps & Credentials**: choose **Sandbox** (while Mode is Test) and
   create an app. Copy its **Client ID** and **Secret**.
2. In Setup, on the **BarnCRM PayPal** External Credential, principal `Barn_PayPal_App`, add the
   parameters `ClientId` and `ClientSecret`. One app's credentials serve the mode you are in:
   **BarnCRM PayPal Sandbox** is used in Test mode and **BarnCRM PayPal Live** in Live mode.
3. In the app, **Add Webhook**: paste the **PayPal address** you copied when the token was shown
   (or Regenerate Token on **Payments Setup** and paste the new Stripe address in Stripe too) and choose
   **Checkout order approved**, **Payment capture completed**, **Payment capture denied**,
   **Payment capture refunded** and **Payment capture reversed**. Save, and copy the **Webhook
   ID** PayPal shows.
4. In **Payments Setup**, paste the webhook id and select **Save Webhook ID**, then select
   **Check Connection** on the PayPal card.

### 4. Schedule Processing

**Payments Setup** says whether processing is scheduled. If it is not, select **Schedule
Processing** there (or **Schedule Payment Processing** in Org Checkup). Nothing is scheduled
until you choose to. It runs every 15 minutes as you, so keep your user active. It checks each processor event, records the payment's new status
and tells the module the payment belongs to.

### 5. Test, Then Go Live

Make a test payment from the module that charges (for example a paid event registration) with
Stripe's test card `4242 4242 4242 4242` or a PayPal sandbox buyer. Within 15 minutes the
payment shows **Paid** on the **Payments** tab. Refund it in the processor's dashboard: the
payment shows **Refunded** at the next run.

To go live: in the processor switch to live mode, create the live webhook the same way, replace
the secrets on the External Credential in Setup with the live ones (and, for PayPal, save the
live webhook id), set **Mode** to **Live**, then select **Check Connection** again. Payments
started in test mode keep Mode **Test**, so reports can leave them out.

## A Five-Minute Walkthrough

Do this as Maria, in Test mode, after the setup steps above. The sample data is not the starting
point here, because a payment comes from the processor: use one of the modules that charges, such
as a paid event registration.

1. Open the **Payments Setup** page. The processor you use reads **Connected**; if it reads
   **Not connected**, select **Check Connection** on its card. A Stripe card also says which mode
   the key is for: it must say test.
2. Check that the page says processing is scheduled. If it does not, select **Schedule
   Processing**.
3. From the module that charges, make a test payment with Stripe's test card
   `4242 4242 4242 4242` (or a PayPal sandbox buyer).
4. Open the **Payments** tab. Within 15 minutes the payment shows **Paid**, with **Paid At**
   filled in.
5. Open **Payment Events**. The processor's messages are listed, each marked **Applied**.
6. In the processor's dashboard, refund the payment. At the next run the payment shows
   **Refunded**.

## The Payments Setup Page

It shows the address to give each processor and, for each processor, a card with:

- **Connected** or **Not connected**: whether **Check Connection** last succeeded.
- The External Credential, principal and parameter names to fill in Setup, with the steps.
- **Check Connection**: one call to the processor through its Named Credential, as you
  (Stripe: reads your balance, which also says whether the key is live; PayPal: signs in, in the
  current mode). Success marks the processor connected; failure says why, marks it not
  connected and writes the detail to the Error Log. Checkouts start only for a connected
  processor.
- For PayPal, the **PayPal Webhook ID** box and **Save Webhook ID**.
- **Generate Token** (under the addresses, until a token exists): makes the random token the
  addresses end with and shows the full addresses this once, with a reminder to copy them. BarnCRM
  does not keep the token itself, so on later visits each address ends in `?token=` with nothing
  after it.
- **Regenerate Token** (once a token exists, after a confirmation): replaces the token and shows
  the new addresses once. The addresses already given to Stripe and PayPal stop working until you
  paste in the new ones. Use it if an address may have been shared, or if you no longer have it.
- **Disconnect**: after you confirm, marks the processor not connected (and, for PayPal, clears the webhook id).
  It shows only on a connected processor, or on PayPal while a webhook id is saved.
  The secrets stay on the External Credential until you remove them in Setup.

BarnCRM never shows a secret: it cannot read one.

## Payments and Their Status

| Status | Means |
|---|---|
| Pending | The payer was sent to the checkout page and has not paid yet. |
| Paid | The processor captured the money. **Paid At** says when. |
| Failed | The processor declined or failed the charge. The payer can try again; a later success sets Paid. |
| Refunded | The whole amount was refunded in the processor's dashboard. A partial refund keeps Paid and shows **Amount Refunded**. |
| Cancelled | The payer left the checkout page, or it expired: Stripe tells BarnCRM, and any payment still Pending after 2 days is cancelled. |

Refunds are made in Stripe or PayPal, never in BarnCRM; BarnCRM records them when the processor
reports them.

The date a payment gives a gift, a membership term, an invoice or a recurring gift event is the
day **Paid At** falls on in your organization's default time zone (**Setup**, **Company
Information**), whoever processes it. A gift paid at 11:30 PM in your time zone is dated that
day, even when the payment is processed by a user whose own time zone has already moved to the
next day.

**Payment Events** lists every message the processors sent, with what was done with it
(Applied, Ignored, Rejected, Failed) and why. Each processor message is used once, however many
times it is sent. A Stripe message is fetched back from Stripe before it is used: if Stripe has
no event with that id in your account, the message is **Rejected** ("Stripe has no event with
this ID"). A message whose processor could not be reached stays **Received**, the Error Log says
why, and it is tried again at the next run. A run takes a limited number of messages, each
processor's oldest in turn, so a backlog at one never holds up the other; the rest wait,
**Received**, for the next run.

### Payment Events Kept

The nightly **Record Cleanup** job (see [Nightly Jobs](nightly-jobs.md)) deletes a payment event
once it was processed (Applied, Ignored, Rejected or Failed) and is older than **Days to keep processor messages** (default 365; BarnCRM Settings, **Payments**, **Limits and Retention**). An event still **Received** is never deleted, whatever its age.
The payments themselves are never deleted. Saving a shorter number deletes nothing at once: the
next night's run does.

## Automatic Recurring Payments

With **Charge recurring payments automatically** on, a donor who chooses **Pay Online** on
a recurring gift in the donor portal sets up automatic payments for the gift's amount and how
often it comes (weekly, every two weeks, monthly, quarterly, twice a year or yearly), on your
Stripe page. Automatic payments use Stripe: when PayPal is your chosen processor, each payment
of a recurring gift is paid through its own PayPal link. From then on:

- **Stripe charges each period** from the saved card and retries a failed charge on its own
  schedule. Each charge it reports paid becomes a **Paid** payment with
  the same **Subscription Id** as the first, and a **Received** gift on the recurring gift.
- **The recurring gift keeps its health.** The gift gets **Processor Subscription Id** and
  **Processor Customer Id**, and each failed charge, card update and cancellation becomes a
  Recurring Gift Event, so **Failed Charges**, **Card Expires** and **Cancelled at Processor**
  stay current on the Recurring Donor Health page. A renewed charge writes no event (its payment
  and gift record it): it sets Failed Charges back to 0 and clears Cancelled at Processor.
- **The donor updates the card** with **Update Card** in the donor portal: an email with a link
  to Stripe's own card form, valid 24 hours. BarnCRM never sees the card. Stripe retries a
  failed charge on the new card.
- **Pay Online is refused** on a recurring gift that is charged automatically, so nobody pays
  twice.

Before you turn it on, add the subscription events to your Stripe webhook (step 2 above). To
stop a donor's automatic payments, cancel the subscription in your Stripe dashboard: BarnCRM records **Cancelled at Processor** and never changes the gift's Status.
Recurring gifts set up outside BarnCRM (for example through a Zapier recipe) keep working; for
Stripe ones, fill **Processor Customer Id** (`cus_...`) on the recurring gift to let
the donor use Update Card.

## Org Checkup

The Site and its guest access are checked once for every module, as [Public Site](public-site.md)
shows. Payments adds:

| Check | What to do |
|---|---|
| Payment Processor Is Not Connected | Enter the processor's secrets on its External Credential in Setup, then select **Check Connection** on **Payments Setup** (PayPal also needs its webhook id). |
| Payment Processor Connection Failed | Stripe is connected but a test call now fails (Org Checkup calls Stripe each time it runs). Check the secret on the External Credential principal and your permission sets, then **Check Connection**. |
| Stripe Key Does Not Match the Mode | A live key with Mode Test, or a test key with Mode Live. Enter the right key in Setup or change Mode. |
| Payment Processing Is Not Scheduled | Select **Schedule Payment Processing**. |
| Payment News Is Waiting | Processor messages have waited over an hour: check processing is scheduled, its user is active, then the Error Log. |

## For Module Builders

How another module starts a checkout and hears about status changes is in the
[Core README](../../packages/core/README.md#the-payment-seam).

## Common Mistakes

- **Test keys with Mode Live** (or the other way round): Org Checkup says so for Stripe;
  PayPal sandbox credentials fail to sign in when Mode is Live.
- **The webhook pointed at the Salesforce login address** instead of the Site address shown on
  Payments Setup: the processor gets an error and nothing is recorded.
- **The address pasted without its token**, or an old address after **Regenerate Token**: the
  receiver answers 404 and stores nothing. Copy the full address from Payments Setup again.
- **Payments turned off in BarnCRM Settings**: checkouts are refused, and the receiver answers
  503 ("try later") and stores nothing. Stripe and PayPal send each
  event again for a few days, so turn Payments back on and the events arrive.
- **The hourly limit**: each processor's address stores at most 500 events an hour and refuses
  the rest (the processor sends them again later). The first refusal each hour writes one
  Warning to the Error Log and Org Checkup shows `Payment Receiver Hit Its Hourly Limit` for a
  day. If the volume is not yours, regenerate the token.
- **The webhook created before the processor is connected**: until **Check Connection** has
  succeeded (and, for PayPal, the webhook id is saved), the processor's address refuses every
  message and stores nothing. Stripe and PayPal retry, so connect soon after adding the webhook.
  Event types the module does not use are acknowledged and not stored.
- **Secrets entered without Check Connection**: the processor stays **Not connected** and no
  checkout starts until you select it.
- **Someone without a Payments permission set starting a checkout**: the call to the processor
  fails, because only the Payments sets give access to the credential. Give them a BarnCRM role
  on the Access page.
- **Processing not scheduled, or scheduled by a user who was then deactivated**: payments stay
  Pending. Org Checkup reports both.
- **A three-decimal currency** (BHD, IQD, JOD, KWD, LYD, OMR, TND): the checkout is refused with
  a message naming the currency, and nothing is recorded. Choose another currency.
- **Refunding in BarnCRM**: there is no refund button; refund in the processor's dashboard.
  For a Fundraising gift, the refund is then recorded on the gift as a negative gift
  ([Refunds](refunds.md)).
- **Charge recurring payments automatically on without the subscription events** in the webhook: the first
  payment is recorded, but renewals, failed charges and card updates are not.

## Other Fundraising Tools

Givebutter, Donorbox and similar tools are connected through Zapier, not through Payments: see
[Online Giving Through Zapier](online-giving-zapier.md).
