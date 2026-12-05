# Security Policy

## Supported versions

BarnCRM is pre-release. Beta package versions exist for testing only; no version has been released, and none is listed on AppExchange.

| Version | Supported |
|---|---|
| `main` | Yes, the only supported line |
| Beta package versions | No; each is replaced by the next build |
| Released versions | None yet |

Once versions are released, this table will list which of them receive security fixes.

## Reporting a vulnerability

Please report security issues privately, in either of these ways:

- **Email** security@barncrm.com.
- **GitHub private vulnerability reporting:** go to the Security tab of https://github.com/Nonprofit-Collaborative/BarnCRM and choose "Report a vulnerability".

Do not open a public issue, a pull request, or a discussion post for a suspected vulnerability. Do not post details on social media or a community forum before we have had a chance to respond.

Reports are kept private. An automated first review may read a report to sort it and point to the code involved; a maintainer reads every report and decides what happens.

## What to include

The more of this you can give us, the faster we can confirm and fix:

- What the issue is and what an attacker could do with it.
- Which package (Core or a module such as Giving, Volunteers or Portal Builder) and which component (object, Apex class, LWC, permission set, REST endpoint, the portal client).
- The org shape you saw it on: Platform only, Sales and Service Cloud, NPSP installed, or Person Accounts enabled.
- Steps to reproduce, ideally in a fresh scratch org created with `scripts/org/create-scratch-org.sh`.
- The commit or version you tested.
- Any proof of concept code, logs, or screenshots (with real constituent data removed).
- How you would like to be credited, or that you prefer not to be.

## What to expect

- Reports are read; there is no guaranteed response time.
- Where we can, we confirm or dispute the finding and share our assessment.
- We coordinate public disclosure with you, and credit you in the release notes unless you prefer otherwise.

BarnCRM is a free, self-service project with no support service, so none of this is a commitment.

## Scope notes

BarnCRM is a Salesforce managed package that runs inside your own Salesforce org, which shapes what a vulnerability here can be:

- **No external callouts until an administrator sets one up.** Payment processing (Stripe, PayPal), address verification (Smarty), the grants.gov search and Integration Builder recipes call out only through Named Credentials the administrator configures.
- **No BarnCRM server and no vendor copy of your data.** There is no hosted component and no telemetry. The Portal Builder client runs on the organization's own website and reaches its own org through a proxy that keeps the OAuth secret server side.
- **REST endpoints ship in modules, not Core**: Form Builder, Payments webhooks, Integration Builder webhooks, the Portal Builder API, Projects requests and the Fundraising inbound gift API. None is reachable from outside the org until an administrator sets it up (a Site, an External Client App, or a signed-in user's own access). Each checks its caller and is documented.
- Issues in Salesforce itself, rather than in this code, belong to Salesforce: report those through https://trust.salesforce.com. If you are unsure which it is, report it privately as described above and say so.
- Org configuration mistakes made by an administrator (over-broad profiles, sharing settings, guest user access) are not vulnerabilities in this project, but if our defaults or our documentation encouraged the mistake, that is a real issue and we want to hear it.

## Our practices

- Salesforce Code Analyzer (PMD, ESLint, retire-js, Flow) runs on every pull request and must show zero high or critical findings; the Graph Engine (CRUD and FLS paths) runs once per version.
- CRUD and field-level security are enforced in user mode (`WITH USER_MODE` or `Security.stripInaccessible`) on queries and DML that touch user-facing data. Each system mode site is documented.
- Apex is `with sharing` by default; every class states its sharing, and `without sharing` is used only where a documented reason requires it.
- No hard-coded IDs, and no secrets in metadata or source.
- Every Apex test runs in test orgs before each version, and the packages are installed and tested in a fresh org before a build is kept.
- Salesforce security review is required before any AppExchange listing, and we design for it from the start rather than remediating at the end.

## Safe harbor

We will not pursue or support legal action against anyone who reports a vulnerability in good faith, follows this policy, tests only against their own org or a scratch org they created, avoids privacy violations and service disruption, and gives us reasonable time to fix the issue before disclosing it publicly.
