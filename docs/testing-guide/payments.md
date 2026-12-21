# Payments

Scripts for Payments, which comes with Core: its switch, settings and connecting through Named Credentials, Org Checkup, a Stripe and a PayPal test payment end to end, refunds, each processor event used once, abandoned checkouts and access. Setup detail: [Payments](../admin-guide/payments.md). Online giving through Zapier is guidance only and has no script.

Before you start: an org from [Before you test](before-you-test.md), with Core and one of Fundraising, Events, Memberships or Projects deployed (Payments shows only alongside one of them), **Turn on Payments** left on in BarnCRM Settings (the default), an active Salesforce Site, a Stripe account in test mode and a PayPal developer account with a sandbox app and a sandbox buyer. So that they need none of those modules' pages, the scripts start a checkout from **Developer Console**, **Debug**, **Open Execute Anonymous Window**, with:

```apex
Callable api = (Callable) Type.forName('PaymentsApi').newInstance();
System.debug(api.call('startCheckout', new Map<String, Object>{
  'amount' => 25, 'description' => 'Test payment', 'payerEmail' => 'tester@example.org',
  'successUrl' => 'https://example.org/thanks', 'cancelUrl' => 'https://example.org/cancelled'
}));
```

Open the debug log and copy the `checkoutUrl` value into a browser.

## T-PAY-01: Settings and Org Checkup

**Purpose:** confirm the settings show their defaults and Org Checkup lists what is missing.
**Prerequisites:** admin (BarnCRM Admin, which gives Payments Admin).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Payments**. | **Processor** Stripe, **Mode** Test, **Default currency** USD, and a **Payments Setup** link. |
| 1a | Change **Default currency** to CAD and save. Reload the page. | The save shows Saving, then Saved; after the reload **Default currency** is still CAD. Set it back to USD. |
| 1b | Set **Default currency** to KWD and save, then start any paid checkout (for example a paid event registration). Set it back to USD. | The checkout is refused: `Payments cannot charge in KWD, a currency with three decimal places. Choose another currency.` No payment is recorded. |
| 2 | Open **Org Checkup**. | `Payment Processor Is Not Connected` for Stripe, `Payment Processing Is Not Scheduled` with **Schedule Payment Processing**, and, if the Site guest lacks it, `A Site Guest User Is Missing Guest Access` naming **Payments Webhook Guest**, with **Give Guest Access**. |
| 3 | Select both fixes. | Both findings are gone after the page refreshes. **Setup > Scheduled Jobs** lists four `BarnCRM Payments Processing` jobs. |
| 4 | Open **Payments Setup**. | "Processing is scheduled" and no **Schedule Processing** button. |
| 5 | In **Setup > Scheduled Jobs**, delete the four `BarnCRM Payments Processing` jobs. Reload **Payments Setup**. | A warning that processing is not scheduled and a **Schedule Processing** button. |
| 6 | Select **Schedule Processing**. | "Processing is scheduled"; the four jobs are back in **Scheduled Jobs**. |

**Cleanup:** None.

## T-PAY-02: Connecting Through a Named Credential

**Purpose:** confirm secrets are entered only in Setup, never reach BarnCRM, and Check Connection, Disconnect and the mode check work.
**Prerequisites:** admin, after T-PAY-01.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Payments Setup**. | A Stripe address and a PayPal address on your Site, ending `/payments/v1/stripe?token=` and `/payments/v1/paypal?token=`, a warning that the addresses need a token, and **Generate Token**. A Stripe and a PayPal card, each **Not connected**, naming its External Credential, principal and parameters (`SecretKey`; `ClientId, ClientSecret`) with the Setup steps. No box for a secret. |
| 1a | Select **Generate Token** (no confirmation is asked). Copy both addresses. | Each address now ends with a 64-character token, with a warning that it is shown only once. The button reads **Regenerate Token**. |
| 2 | Select **Check Connection** on the Stripe card before entering anything in Setup. | A message that Stripe could not be reached through its Named Credential; still **Not connected**. The **Error Log** has a row for it. |
| 3 | In **Setup > Named Credentials > External Credentials**, open **BarnCRM Stripe**, edit the principal `Barn_Stripe_Key`, add the parameter `SecretKey` with your Stripe test secret key and save. Select **Check Connection** again. | `Stripe is connected (Test mode).`; the card reads **Connected**. `Payment Processor Is Not Connected` is gone from Org Checkup. |
| 4 | Reload Payments Setup and look at the page's network responses. | No secret appears anywhere. |
| 5 | In **BarnCRM Settings**, set **Mode** to Live. Open **Org Checkup**. | `Stripe Key Does Not Match the Mode`. Set **Mode** back to Test: the finding is gone. |
| 6 | In Setup, change `SecretKey` to `sk_test_wrong` and open **Org Checkup**. | `Payment Processor Connection Failed`. Put the right key back; select **Check Connection**: connected again, and the finding is gone. |
| 7 | Select **Disconnect** on the Stripe card. Select **Cancel** in the dialog "Disconnect Stripe?", then select **Disconnect** again and confirm. | Cancel changes nothing and the card stays connected. After confirming: **Not connected**, the Stripe **Disconnect** button is gone, and Org Checkup shows `Payment Processor Is Not Connected`. Select **Check Connection** to connect again. |

**Cleanup:** None (Stripe stays connected for T-PAY-03).

## T-PAY-03: A Stripe Test Payment

**Purpose:** confirm checkout on Stripe's page and Paid from the event as Stripe has it.
**Prerequisites:** admin; Stripe connected (T-PAY-02); in Stripe test mode, a webhook endpoint at the Stripe address with the six events the Admin Guide lists (no signing secret is entered anywhere).

| Step | Action | Expected result |
|---|---|---|
| 1 | Run the snippet above. | The debug log shows a `paymentId`, a `checkoutUrl` on `checkout.stripe.com` and status `Pending`. |
| 2 | Open the **Payments** tab and the new payment. | Status **Pending**, Amount 25.00, Currency USD, Processor Stripe, Mode Test. |
| 3 | Open the `checkoutUrl`, pay with card `4242 4242 4242 4242`, any future date, any CVC. | Stripe shows its success page, then goes to `https://example.org/thanks`. |
| 4 | Wait for the next quarter hour (or run `System.enqueueJob(new PaymentEventProcessor.Run());` in Execute Anonymous). | The payment is **Paid** with **Paid At** filled in. **Payment Events** shows `checkout.session.completed` **Applied**. |

**Cleanup:** None (T-PAY-04 uses this payment).

## T-PAY-04: Refunds

**Purpose:** confirm partial and full refunds from Stripe.
**Prerequisites:** admin, after T-PAY-03.

| Step | Action | Expected result |
|---|---|---|
| 1 | In Stripe, refund 10.00 of the payment. Process as in T-PAY-03 step 4. | The payment stays **Paid** with **Amount Refunded** 10.00. |
| 2 | Refund the remaining 15.00. Process again. | **Refunded**, Amount Refunded 25.00. |

**Cleanup:** None.

## T-PAY-05: Each Event Used Once, Forged Events Refused

**Purpose:** confirm idempotency, and that a Stripe event is used only as Stripe itself has it (fetched back through the Named Credential, no signature check).
**Prerequisites:** admin, after T-PAY-04.

| Step | Action | Expected result |
|---|---|---|
| 1 | In Stripe, **Developers > Events**, open the `charge.refunded` event and select **Resend**. | Stripe reports a 200 answer. **Payment Events** gains no new row and the payment is unchanged. |
| 2 | From a terminal, `curl -X POST <Stripe address> -d '{}'` (the full address, with its `token=`). | The answer is 400. No Payment Event is added. |
| 2a | `curl -i -X POST <Stripe address without ?token=...> -d '{}'`, then again with a wrong token. | Both answers are 404 with an empty body. No Payment Event is added. |
| 2b | On **Payments Setup**, select **Regenerate Token** and confirm. Post to the old address. | The addresses show a new token, with a warning that it is shown only once, and the old address answers 404. Put the new address in Stripe and PayPal. |
| 2b1 | Reload **Payments Setup**. | The addresses end in `?token=` with nothing after it, a line says only a fingerprint of the token is kept, and the button reads **Regenerate Token**. The address copied in 2b still answers 400 to `curl -X POST <address> -d '{}'`. |
| 2c | Optional: with the receiver at its hourly cap (500 events from one processor in an hour), post again. | The answer is 429; the **Error Log** gains one Warning for the hour (not one per post) and **Org Checkup** shows `Payment Receiver Hit Its Hourly Limit`. |
| 3 | `curl -X POST <Stripe address> -H 'Content-Type: application/json' -d '{"id":"evt_forged123","type":"checkout.session.completed","data":{"object":{"client_reference_id":"<a Pending payment Id>"}}}'`, then process. | The answer is 200 and a Payment Event `stripe:evt_forged123` is **Received**. After processing it is **Rejected**, "Stripe has no event with this ID", and the payment is still **Pending**. |
| 4 | Post the same body with `"type":"customer.created"`. | The answer is 200 and nothing is stored: Payments does not use that type. |

**Cleanup:** None.

## T-PAY-06: A PayPal Sandbox Payment

**Purpose:** confirm the approve link, capture and Paid.
**Prerequisites:** admin; the PayPal sandbox app's client id and secret entered as `ClientId` and `ClientSecret` on the **BarnCRM PayPal** External Credential's principal `Barn_PayPal_App` in Setup; its webhook id (webhook at the PayPal address with the five events the Admin Guide lists) saved with **Save Webhook ID** and **Check Connection** showing PayPal connected (Sandbox) on **Payments Setup**; processing scheduled.

| Step | Action | Expected result |
|---|---|---|
| 1 | Run the snippet with `'processor' => 'PayPal'` added. | A `checkoutUrl` on `sandbox.paypal.com`. |
| 2 | Open it, sign in as the sandbox buyer and approve. | PayPal goes to `https://example.org/thanks`. The payment is still **Pending**. |
| 3 | Process twice (approval, then the capture event). | The payment is **Paid**. Payment Events shows `CHECKOUT.ORDER.APPROVED` and `PAYMENT.CAPTURE.COMPLETED` **Applied**. |
| 4 | In the sandbox merchant account refund the payment and process. | **Refunded**. |

**Cleanup:** None.

## T-PAY-07: Abandoned and Expired Checkouts

**Purpose:** confirm a checkout left unpaid ends Cancelled.
**Prerequisites:** admin.

| Step | Action | Expected result |
|---|---|---|
| 1 | Run the snippet, open the Stripe page and close it without paying. In Stripe, open the session under **Payments > Checkout sessions** and expire it (or wait 24 hours). Process. | The payment is **Cancelled**, Detail `The checkout expired or was left.` |
| 2 | Run the snippet with `'processor' => 'PayPal'` and never open the link. Two days later, process. | **Cancelled** with the same detail. |

**Cleanup:** None.

## T-PAY-08: Who Can Do What

**Purpose:** confirm staff and read only users see the payments shared through the Payments Viewers group, have no View All, and cannot change payments.
**Prerequisites:** a Team Member user and a Read Only user; at least two payments the admin started.

| Step | Action | Expected result |
|---|---|---|
| 1 | As the Team Member, open the **Payments** tab and a payment. | The payment shows; there is no **Edit** and no **Delete**. **Payments Setup** and **Payment Events** are not in the app. |
| 2 | As the Read Only user, the same. | The same. |
| 3 | As the Team Member, run the snippet above in Execute Anonymous. | A `checkoutUrl` on `checkout.stripe.com`: Payments Staff gives access to the Stripe credential. |
| 4 | As the Read Only user, run the snippet. | The checkout does not start: Payments Read Only gives no access to the credential. |
| 5 | In Setup, open **Permission Sets**, **Payments Staff**, then **Object Settings**, **Payments**. Do the same for **Payments Read Only**. | **View All** is off in both. |
| 6 | In Setup, open **Public Groups**, **Payments Viewers**. | The group exists with **All Internal Users** as its member. |
| 7 | As admin, open **Payments Setup**, **Who Sees Payments**. | **Everyone with Payments access** is chosen, with the line `Default: Everyone with Payments access.`, and no member list. |
| 8 | Choose **Only people I choose**. | **Saved. The change takes effect within a minute.** A member list shows `No one is chosen yet.` After a minute **Payments Viewers** in Setup no longer has All Internal Users. |
| 9 | Type the first letters of the Team Member's name in **Find a person or public group** and click **Add**. Repeat steps 1 and 2. | The Team Member is listed and still sees every payment; the Read Only user sees none on the Payments tab. |
| 10 | Wait for the nightly Role Access Check (or ask a developer to run it). | All Internal Users are not back in the group; the Team Member stays. |
| 11 | As the Team Member (no Manage BarnCRM Settings), open **Payments Setup** if it is reachable. | The preset and list are disabled; no change can be saved. |
| 12 | As admin, choose **Everyone with Payments access**. | After a minute All Internal Users are in the group again and the Read Only user sees every payment. |

**Cleanup:** Choose **Everyone with Payments access**; remove the Team Member from the list first if you want it empty.

## T-PAY-09: Automatic Recurring Payments With Stripe

**Purpose:** confirm a subscription's first payment, a renewal, a failed charge, a card update and a cancellation.
**Prerequisites:** admin; T-PAY-03's Stripe webhook with `invoice.paid`, `invoice.payment_failed` and `customer.subscription.deleted` added; **Charge recurring payments automatically** on in BarnCRM Settings, Payments.

| Step | Action | Expected result |
|---|---|---|
| 1 | Run the snippet with `'interval' => 'month', 'intervalCount' => 1` added. Open the `checkoutUrl`. | Stripe's page says the amount is charged monthly. |
| 2 | Pay with `4242 4242 4242 4242` and process. | The payment is **Paid** with a **Subscription Id** (`sub_...`) and a **Processor Payment Id**. Payment Events shows `checkout.session.completed` and `invoice.paid` **Applied**. |
| 3 | In Stripe, open the subscription and use a test clock (or **Update subscription**, **Reset billing cycle**) to bill the next period; process. | A second **Paid** payment for 25.00 with the same Subscription Id and its own Reference. |
| 4 | In Execute Anonymous: `System.debug(api.call('updateCard', new Map<String, Object>{ 'subscriptionId' => '<sub id>', 'customerId' => '<cus id from Stripe>', 'returnUrl' => 'https://example.org/thanks' }));` Open the `url`. | Stripe's page asks for a card and charges nothing. |
| 5 | Enter `4000 0000 0000 0341` (attaches, then fails when charged), expiry 12/34; process. | In Stripe the subscription's default payment method is the new card. Payment Events shows `checkout.session.completed` **Applied**. |
| 6 | Bill the next period again; process. | No new payment; Payment Events shows `invoice.payment_failed` **Applied**. |
| 7 | Run with `'subscriptionId' => 'I-NOTSTRIPE'` and no customer. | Refused: only a Stripe subscription has a card page. |
| 8 | Cancel the subscription in Stripe; process. | Payment Events shows `customer.subscription.deleted` **Applied**; no payment changes. |
| 9 | With PayPal connected (T-PAY-06), run the snippet with `'processor' => 'PayPal', 'interval' => 'month', 'intervalCount' => 1` added. | A one-time `checkoutUrl` on `sandbox.paypal.com`; the payment has no **Subscription Id**. |
| 10 | Turn **Charge recurring payments automatically** off and repeat step 1. | A one-off checkout: Stripe's page shows no "monthly". |

**Cleanup:** turn Charge recurring payments automatically off.

## T-PAY-10: Payment Dates Use the Org's Time Zone

**Purpose:** confirm that a gift paid online takes the date in the org's time zone, not the processing user's.
**Prerequisites:** admin; Fundraising installed with an appeal whose online donation page works (Stripe connected, T-PAY-02); the org's default time zone in **Setup**, **Company Information** noted.

| Step | Action | Expected result |
|---|---|---|
| 1 | In your own **Settings**, **Language & Time Zone**, set a time zone at least ten hours ahead of the org's (for an org in America/Los_Angeles, choose Asia/Tokyo). | Saved. |
| 2 | In the evening of the org's day (after 3 PM in Los Angeles, so it is already the next day in Tokyo), give through the donation page in Stripe test mode, then process payments. | The gift is **Received**. Its **Gift Date** is the org's date, the day **Paid At** falls on in the org's time zone, not your Tokyo date. |

**Cleanup:** set your time zone back.

## T-PAY-11: Payment Events Kept

**Purpose:** confirm the setting Days to keep processor messages shows its default and the nightly Record Cleanup deletes only processed events past it.
**Prerequisites:** admin.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Payments**. | **Days to keep processor messages** shows 365. |
| 2 | Enter 10 and save, then 60 and save. | 10 is refused with a message naming the range 30 to 3650; 60 is saved. |
| 3 | Ask a developer to run the nightly Record Cleanup in the test org with events older than 60 days in place (or see the Apex test `PaymentEventCleanupTest`). | Applied, Ignored, Rejected and Failed events older than 60 days are deleted; newer ones and every **Received** event stay. Payments are unchanged. |

**Cleanup:** set **Days to keep processor messages** back to 365.

## T-PAY-12: One Processor's Outage Never Holds Up the Other

**Purpose:** confirm a PayPal sign-in failure leaves PayPal messages waiting while Stripe messages are still applied, and that no second processing run starts beside one still going.
**Prerequisites:** admin; both Stripe and PayPal connected in test mode; processing scheduled.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | In Setup, change the `Barn_PayPal` External Credential's client secret to a wrong value. Pay one PayPal test checkout, then one Stripe test checkout. | Both messages show **Received** on **Payment Events**. |
| 2 | Wait for the next quarter-hour run (or see the Apex test `PaymentBulkTest.aPayPalOutageNeverHoldsUpStripeEvents`). | The Stripe message is **Applied** and its payment **Paid**; the PayPal message stays **Received**; the Error Log has at most two PayPal entries for the run. |
| 3 | Put the right client secret back and wait for the next run. | The PayPal message is **Applied**. |

**Cleanup:** none.

## T-PAY-13: Turn On Payments Shows Only With a Module That Takes Payments

**Purpose:** confirm the Payments switch is on by default, shows only while Fundraising, Events, Memberships or Projects is installed, and that turning it off stops checkouts and the receiver.
**Prerequisites:** admin; Stripe connected in test mode (T-PAY-02); a second org with Core deployed and none of those four modules, for step 1.
**Smoke:** no

| Step | Action | Expected result |
|---|---|---|
| 1 | In the org with Core only, open **BarnCRM Settings** and read the section list, then open **Org Checkup**. | No **Payments** section, so no **Turn on Payments** row; Org Checkup lists no Payments finding. |
| 2 | In the test org, open **BarnCRM Settings**, **Payments**. | **Turn on Payments** is shown, ticked, with its settings below it. |
| 3 | Untick **Turn on Payments** and save. Run the checkout snippet at the top of this page. | The section shows only **Turn on Payments**; the snippet fails with "Online payments are turned off. An administrator can turn Payments back on in BarnCRM Settings." |
| 4 | Send a Stripe test event to the receiver address (Stripe dashboard, the webhook's **Send test event**). | Stripe shows the reply 503; **Payment Events** has no new row. |
| 5 | Tick **Turn on Payments** again and save. Run the snippet. | The settings are back as they were; the snippet returns a `checkoutUrl`. |

**Cleanup:** none.
