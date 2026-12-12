# BarnCRM Core

Core is the foundation package: people, households, relationships, affiliations and addresses,
the BarnCRM apps, BarnCRM Settings, Module Manager, imports, Record Finder and bulk tools,
duplicate review, Org Checkup, the Error Log, Governance Hub, Rollup Builder, Payments, Sample
Data, and the trigger, settings and document template seams every module builds on. It runs on a
Platform-only org and names no module: it reaches a module only by name at run time.

## Depends On

Nothing. Every other package depends on Core, so it installs first.
`scripts/org/deploy-packages.sh <alias> --core-only` deploys it alone.

## Links

- Admin Guide: [Index](../../docs/admin-guide/README.md),
  [Getting Started](../../docs/admin-guide/getting-started.md),
  [BarnCRM Settings](../../docs/admin-guide/barncrm-settings.md),
  [Module Manager](../../docs/admin-guide/module-manager.md),
  [Rollups](../../docs/admin-guide/rollups.md), [Payments](../../docs/admin-guide/payments.md)
- Feature catalog: [Core](../../docs/barncrm-features.md#core)
- Contributor guide: [CI](../../docs/contributor-guide/ci.md),
  [Dynamic Apex and the trigger framework](../../docs/contributor-guide/dynamic-apex.md),
  [Module settings](../../docs/contributor-guide/module-settings.md),
  [UX kit](../../docs/contributor-guide/ux-kit.md),
  [Repeating schedules](../../docs/contributor-guide/repeating-schedules.md)

## Rollup Builder

The rollup engine and the Rollup Builder: totals on households, people, organizations and module
records, calculated from definitions an administrator creates in the app, instantly, every night
or both, with a retry queue and a full nightly run. It is a Core tool with its own switch in
BarnCRM Settings (Turn on Rollup Builder), on by default. While it is off its automations and
nightly step do not run and its settings are hidden. Core's saves and merges reach it through the
`RollupEngineExtension` seam.

## Payments

Takes payments through the organization's own Stripe or PayPal account on the processor's hosted
checkout page, records each as a payment with one status flow, and receives the processors'
webhooks on the org's Salesforce Site. BarnCRM holds no money and stores no card data or secret.
It is a Core tool with its own switch in BarnCRM Settings (Turn on Payments), on by default and
shown only while a module that takes payments (Fundraising, Events, Memberships, Projects) is
installed; otherwise it counts as off. Modules that charge reach it only through the seam below.

### The Payment Seam

A module that charges never names a Payments class or object at compile time, and Payments never
names it. Both directions are `System.Callable` classes found by name, passing plain maps.

#### Starting a Checkout

```apex
Callable payments = (Callable) NamespaceUtil.build('PaymentsApi', Callable.class, 'MyModule');
if (payments == null || payments.call('isReady', new Map<String, Object>()) != true) {
	// Payments is off or has no processor keys: hide the paid option.
}
Map<String, Object> started = (Map<String, Object>) payments.call('startCheckout', new Map<String, Object>{
	'amount' => 40.00,                         // required, over zero
	'description' => 'Spring Gala: 2 tickets', // required, shown on the checkout page
	'successUrl' => 'https://example.org/paid',     // required, https
	'cancelUrl' => 'https://example.org/cancelled', // required, https
	'currency' => 'USD',              // optional, default the setting
	'processor' => 'Stripe',          // optional, Stripe or PayPal, default the setting
	'payerName' => 'Ana Rivera',      // optional
	'payerEmail' => 'ana@example.org',// optional, prefilled on Stripe
	'personId' => contactId,          // optional, a Contact id
	'sourceRecordId' => registration.Id, // optional, your record
	'listener' => 'EventPaymentListener', // optional, your Callable class
	'detail' => installmentId          // optional, kept as the payment's detail until the processor's
});
// started: { paymentId, checkoutUrl, status ('Pending'), reference }
```

- It makes the processor callout before it writes the payment, so call it **before your own
  writes** in the transaction (for example from its own controller call), then store
  `paymentId` on your record and send the payer to `checkoutUrl`.
- A bad argument, missing keys, Payments turned off or a processor refusal throws
  `PaymentsApi.PaymentException` with a message fit to show the person; the cause is in the
  Error Log.
- It works for a Site guest (a public page): the payment is written in system mode. It is Apex
  only; never expose it to a page directly.

Other calls: `call('getPayment', new Map<String, Object>{ 'paymentId' => id })` returns the
payment map below (null when not found); `call('isReady', new Map<String, Object>{ 'processor' =>
'PayPal' })` returns true when Payments is on and that processor's keys are set; `call('countRecent', new
Map<String, Object>{ 'sourceRecordId' => id, 'minutes' => 10, 'status' => 'Pending' })` returns
how many payments for your record were started in the last minutes (default 60), of that status
if given (a count only, so a public page may ask it, for example to refuse card testing).

#### Automatic Recurring Payments

With the setting **Charge recurring payments automatically** on, `startCheckout` with `'interval' =>
'month'` (`week`, `month` or `year`) and `'intervalCount' => 1` (1 to 12) starts a Stripe
subscription instead of one payment; with it off, or with PayPal, both keys are ignored and the
checkout is one payment. Ask first with `call('isReady', new Map<String, Object>{ 'recurring' =>
true })`, true only when the processor is Stripe, its keys are set and the setting is on. The
first payment gains a Subscription Id once paid; each later charge Stripe reports paid is a new
payment, copied from the first, told to your listener as usual. `call('updateCard', new
Map<String, Object>{ 'subscriptionId' => 'sub_...', 'customerId' => 'cus_...', 'returnUrl' =>
'https://...' })` returns `{ url }`, Stripe's own page for a new card. Your listener is also told,
once per run, `call('subscriptionsChanged', new Map<String, Object>{ 'changes' => [change, ...]
})`, each change `{ subscriptionId, customerId, sourceRecordId, personId, processor, mode, event,
eventKey, eventDate, amount, cardExpires, detail }` with `event` one of `chargeSucceeded`,
`chargeFailed`, `cardUpdated`, `cancelled`. `eventKey` is the processor event's unique key: use
it to record each change once. It runs in a savepoint like `paymentsChanged`.

#### Being Told of a Change

Give `listener` the name of a class of yours that implements `System.Callable`, with a public
no-argument constructor (and `@NamespaceAccessible` once packaged). When a payment's status or
refunded amount changes, the processing job first calls your class once for the whole run,
`call('paymentsChanged', new Map<String, Object>{ 'payments' => [payment, ...] })`, with every
changed payment of yours. Answer `true` when you handled them, which keeps a run of many
payments inside the limits (one query for all, not one per payment). Answer anything else (a
listener written before this form answers null) and it calls `call('paymentChanged', payment)`
once per payment instead. Each payment map holds:

| Key | Value |
|---|---|
| `paymentId` | The payment's id |
| `sourceRecordId` | Your record, as you passed it |
| `personId` | The Contact id, if given |
| `status` | `Pending`, `Paid`, `Failed`, `Refunded` or `Cancelled` |
| `previousStatus` | The status before |
| `amount`, `amountRefunded` | Decimals |
| `currency` | Three letters |
| `processor`, `mode` | `Stripe` or `PayPal`; `Test` or `Live` |
| `paidAt` | Datetime or null |
| `detail` | The processor's failure, refund or cancellation reason, or null |

- It runs as the administrator who scheduled processing, in user mode, inside a savepoint: if
  your listener throws, your writes are undone and the failure logged, and the payment keeps its
  new status. A failed `paymentsChanged` is followed by `paymentChanged` for each payment, each
  in its own savepoint. Make both safe to call twice with the same status.
- Do no callout in it; enqueue a job if you need one.
- Test mode payments arrive the same way with `mode` `Test`; decide whether to act on them.

#### Stability

The action names and keys above are permanent once released: new optional keys may be added,
none removed or renamed. Ignore keys you do not know.

#### Testing a Consumer

In your tests, inject your own `Callable` where you build `PaymentsApi`, and call your listener
directly with a map shaped like the table above.
