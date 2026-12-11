# Sample data

## Purpose

Tracked as **C-10** in the product plan: 200 realistic households (440 contacts), 25
organizations, 60 connections between people in different households and 80 affiliations,
plus, where the Fundraising package is installed, three years of gifts against 8 funds and 7
appeals, 24 pledges and recurring commitments with their installments, 11 asks across the
pipeline's stages and outcomes (two won as pledges), 30 soft credits and
24 tributes. A contributor or reviewer sees the product working immediately, with numbers
in the reports, without hand-entering data.

## Format

The sample set is not a `sf data import tree` plan. It ships as JSON static resources,
loaded and removed inside the org by Apex, so that every record goes through the same
triggers a real import would (automatic household naming, greetings, member counts,
default allocations, installment schedules, automatic household soft credits), and so that
"remove sample data" is a single in-app action rather than a manual delete:

- `packages/core/main/default/staticresources/SampleData.json`, read by `SampleDataLoader`
  in Core: households, people, organizations, connections, affiliations.
- `packages/nonprofit/main/default/staticresources/GivingSampleData.json` and
  `VolunteersSampleData.json`, in Core's generic format below, loaded by Core's `SampleDataFile`
  with the module's hook class (`GivingSampleDataHooks`, `VolunteersSampleDataHooks`) in the
  BarnCRM Nonprofit package: funds, appeals, gifts with their allocations, commitments, asks, soft
  credits and tributes; jobs, skills, a schedule, shifts, sign-ups, hours, volunteer skills and
  requirements. They ship with BarnCRM Nonprofit, so an org without it never carries them.
- `ProjectsSampleData.json` and `CorporateHubSampleData.json`, in the Projects and
  Core packages' `staticresources`: four projects with their work, and a Governance Hub board with its
  library, calendar and agreements. Same generic format and loader as the files below.
- `MembershipsSampleData.json` (levels, benefits, memberships) and `ScholarshipsSampleData.json`
  (programs, cycles, applications, reviews, awards, disbursements, requirements), in the same
  format. Payments has no set: its records are made only by the checkout and the
  webhook receiver.
- `FundersSampleData.json`, `ProgramsSampleData.json` and `EventsSampleData.json`, in each
  module's `staticresources`: the module sets in Core's generic format below, loaded
  by Core's `SampleDataFile` with no loader Apex in the module.
- `LogicModelsSampleData.json` in `packages/nonprofit/main/default/staticresources`: logic
  models for the Programs sample programs After-school tutoring and Food pantry, with every
  column, arrows with assumptions and evidence, and indicators with targets and results. It
  names each program with `find`, so it loads after Programs and loads nothing without it.
- `FormsSampleData.json`, `PortalSampleData.json` and `TerritorySampleData.json`:
  three example forms with versions and submissions; one Inactive, invite-only portal with its
  accesses; three state territories with rules and a member.
- `packages/core/main/default/staticresources/CoreSampleData.json`, in the same generic
  format (module `Core`), loaded first after Core's own set: three saved Record Finder queries (one a Backup
  Set), two seasonal addresses and three interaction notes on Core's sample records. Hand
  written, not generated.

### Module files

A module ships its set as a static resource named as `SampleDataModules` lists it (for
example `FundersSampleData`), and Core loads it:

```json
{
  "module": "Funders",
  "countLabel": "Grants",
  "count": { "object": "Grant__c", "where": "Sample_Data__c = TRUE" },
  "steps": [
    {
      "object": "Grant__c",
      "records": [
        {
          "key": "award",
          "Name": "Youth Programs Award",
          "Funder__c": { "sample": "O001" },
          "Award_Start_Date__c": { "days": -30 },
          "Sample_Data__c": true
        }
      ]
    },
    { "object": "Grant_Payment__c", "records": [{ "Grant__c": { "ref": "award" }, "Amount__c": 17500 }] }
  ],
  "remove": [{ "object": "Grant__c", "where": "Sample_Data__c = TRUE" }]
}
```

- Each step is one insert, in user mode, in its own transaction, in file order. A record is its
  field values by API name, plus an optional `key`.
- A value is a literal, `{ "ref": key }` (a record this file inserted earlier), `{ "sample":
  key }` (Core's sample person, household or organization by `Sample_Data_Key__c`),
  `{ "find": object, "where": clause }` (the newest record of another module's object the clause
  matches, such as a sample program an earlier module's set loaded), `{ "hook": action,
  "input": value }` (what the module's hook answers), `{ "currentUser": true }`, or `{ "days":
  n, "months": m, "time": "HH:mm" }` (today moved, as a date, a local date and time, or a
  time; `"zone": "org"` reads the time in the org's time zone, not the loading person's).
- A record whose `ref`, `sample`, `find` or `hook` does not resolve is left out unless the value
  says `"optional": true`. A step or field the loader cannot create is skipped.
- A record's `"reuse"`, a value as above: when it resolves, the record is not inserted and its
  key stands for the record found (the org's own default fund for the sample General Fund).
  Removal never deletes the record found, which is not flagged.
- A step's `"chunk": n` inserts its records n per transaction, for a set larger than one
  transaction's automation can take; keys travel between chunks and steps.
- A step with `"whenSetting": { "object": settings object, "field": checkbox }` runs only while
  that setting is on, for a feature that is off by default and whose rules refuse its records
  while off (Projects requests and change requests).
- A record's `ref` names a key from an earlier step only: a record that points at another record
  of its own step (a committee and its parent board) goes in a step of its own after it.
- `count` is the status card's number. `remove` entries are deleted in order, in chunks, with
  partial success: a record the organization's own records point at is kept and named in one
  Warning in the Error Log. `hasSampleRecords` is true while any `remove` entry matches. An
  entry may say `"chunk": n` (fewer rows per transaction, for a heavy delete) and `"keep": [{
  "where": clause, "reason": text }]`: rows the organization's own records still need, where a
  delete would not be refused but would take or blank them (a master-detail parent, a lookup
  that clears); each clause is read when the entry's turn comes, and the rows it finds are kept
  and named in the same Warning with the reason.
- What a file cannot say as field values, the module's own hook does. A module registers one
  class for the `SampleDataHook` seam in its catalog row (`Extensions__c`, `SampleDataHook:
  <Class>`), and its file names an action of it: in a `hook` value; as a step's `"call":
  action` (no object: runs the verb, inserts nothing); or as a step's or removal entry's
  `"around": action`, run with the rows (or the chunk's Ids) before the insert (or delete) and
  with null after it. A file reaches only its own module's hook, and Core never names a module
  class. Fundraising's: the org's own default fund, ask stages the org still has, the default
  allocation stood down around the gift inserts, overdue installments marked with the daily
  job's method, and the giving history protection stood down around each delete. Volunteers':
  the hours attendance did not already write, the volunteer profiles, the approval verbs on
  hours, and Approved hours reopened before their delete.

The Core, Fundraising and Volunteers files are generated, not hand-edited, by
`scripts/data/generate-sample-data.py` (Python 3, standard library only, no dependencies to
install). The generator is deterministic: fixed random seeds mean running it again
produces byte-identical files, so a regenerated file is easy to diff in code review.

The JSON shape:

```json
{
  "households": [
    {
      "key": "H001",
      "name": null,
      "customName": false,
      "anniversary": "1998-06-12",
      "address": { "street": "...", "city": "...", "state": "...", "postalCode": "..." },
      "members": [
        {
          "firstName": "...",
          "lastName": "...",
          "salutation": "Mr.",
          "householdRole": "Head",
          "email": "...@example.org",
          "phone": "...",
          "mailingStreet": "...",
          "mailingCity": "...",
          "mailingState": "...",
          "mailingPostalCode": "...",
          "birthdate": "1975-03-02",
          "preferredName": "...",
          "deceased": false
        }
      ]
    }
  ],
  "organizations": [{ "key": "O001", "name": "...", "type": "business", "website": "...", "phone": "..." }],
  "relationships": [
    {
      "person": "H001-1",
      "relatedPerson": "H070-2",
      "type": "Sibling",
      "status": "Current",
      "startDate": "2004-05-12",
      "endDate": null,
      "description": "..."
    }
  ],
  "affiliations": [
    {
      "person": "H001-1",
      "organization": "O005",
      "role": "Board Member",
      "status": "Current",
      "isPrimary": true,
      "startDate": "2016-02-08",
      "endDate": null
    }
  ]
}
```

Every member carries a `key` of the form `H001-1`, and every household and organization
carries its own (`H001`, `O005`). The loader writes these to `Sample_Data_Key__c` on the
Account and the Contact, which is the whole join between Core's file and the module files: the
Fundraising and Volunteers files name their people by the same keys (`{ "sample": "H067-1" }`),
so a gift finds its donor in a later transaction without depending on names or on the order
records were inserted in. A donor key with a `-` is a person (`Donor_Contact__c`), one
without is an organization (`Donor_Account__c`).

The Fundraising file, in load order: the funds (the General Fund with `"reuse": { "hook":
"ownDefaultFund" }`), the parent appeals, the child appeals, the commitments, the asks, the
gifts (`"chunk": 100`, `"around": "noDefaultAllocations"`), the refunds and matching gifts that
name another gift, the allocations (`"chunk": 200`), the soft credits, the tributes, and `{
"call": "markOverdue" }`. Its removal takes the asks, then the refunds and the businesses'
matching gifts, then the other gifts, the commitments, the appeals and the funds, each `"chunk":
100` with `"around": "standDownProtection"`; allocations, soft credits and tributes go with
their gift, installments with their commitment.

Asks use the packaged default stages, through `{ "hook": "askStage", "input": "Identified",
"optional": true }`: a stage the org has removed from its stage list loads blank and the ask
takes the org's first stage. A won ask names the sample pledge that closed it. Dates are day
offsets (`{ "days": -957 }`), not calendar dates, counted from the day the set is loaded, so a
set loaded a year from now still has gifts in the current year and the retention reports, the
fiscal-year rollups and the dashboard all have something true to show. A gift that reverses
another names it in `Original_Gift__c` and carries the `Refund_Reason__c`; nothing in the file
carries a receipt number, because a receipted gift cannot be deleted and the set has to stay
removable. An employer's matching gift names the employee's gift in `Matched_Gift__c` and loads
after it, so the matching rules link both sides; removal deletes the employer's gift before the
employee's. A stock gift carries `Stock_Symbol__c` and `Stock_Shares__c`, and a gift that came
through a donor-advised fund or a family foundation carries `Gift_Source__c` and, for a named
fund, `Gift_Source_Name__c`. Each gift keeps `External_Id__c` `SAMPLE-` and its key.

The Volunteers file loads skills, jobs, job skills, the schedule, 16 shifts (times with `"zone":
"org"`), 44 sign-ups, `{ "call": "attendedHours" }`, the garden hours, volunteer skills,
requirements, `{ "call": "profiles" }` and `{ "call": "decideHours" }`, for the first 24 of
Core's people by key. Its removal takes the sample people's hours (`"around":
"reopenApprovedHours"`) and sign-ups, then the shifts, schedules and jobs, the volunteer skills
and requirements, and the skills, with `keep` clauses for a shift a real person is signed up
for or has hours on, a job with a kept shift or a real person's hours, and a skill a real
person has or a real job asks for.

`name` is `null` for every household except the roughly three with `customName: true`
(and the staff household), because household name, formal greeting, and informal greeting
are computed by the household naming trigger, not by the sample data set, exactly as a
real import would produce them. Custom-name households carry the name directly, matching
`Custom_Name__c` behavior.

The set deliberately includes: households sharing a surname and households with differing
surnames, a few hyphenated surnames, single-person households, about ten
three-generation households, five households with a deceased member, three households
with a custom name (for example "The Reverend and Mrs. Alvarez"), one household guaranteed
to be "The Garcia Family" (used by the admin guide's walkthrough), and one "Staff
Household" containing Maria, David, Priya, Tom, Jen, and Sam so the personas are always
findable in a freshly loaded org. Mailing addresses spread across a dozen US states.

The giving history is shaped the way a real list is, so the reports have something to
report on: multi-year donors who give in all three years, lapsed donors whose last gift is
more than eighteen months old, donors whose first gift is in the last few months, a handful
of major donors, and about a fifth of households who have never given. Gift sizes are
weighted small (most gifts under 500, a few above 10,000). The set also holds two refunded
gifts and one written-off gift, each recorded the way Fundraising records them (the original keeps its
amount and takes the reversed status, and a linked negative gift carries the money back
out), so the rollup behaviour is visible rather than theoretical, and one lapsed
monthly donor whose last three installments are overdue.

## Regeneration

Change the generator, then run:

```bash
python3 scripts/data/generate-sample-data.py
```

This overwrites the three static resource bodies in place (pass a folder to write them there
instead, for a comparison). Commit the regenerated files
alongside the generator change. The script prints the counts of every kind of record and
the resulting file sizes (each kept under 400 KB) so a change that grows the set
unexpectedly is caught at generation time, not in review.

## Loading and removing

`SampleDataLoader.load()` (Apex) reads the Core static resource and starts
`SampleDataStageBatch`, which runs one stage per execute: households and organizations
first (record types by DeveloperName, `Sample_Data__c` true, `Sample_Data_Key__c` set),
then contacts in chunks of 100, then the connections and affiliations. Its finish starts
module sample sets in `SampleDataModules` order. Each is a file `SampleDataFile` reads; its
stages (`SampleDataFile.LoadStages`, run by the same batch class) run one step, or one chunk of
a chunked step, per execute: Fundraising's funds, appeals, commitments and asks, then the gifts
in chunks of 100 and the allocations in chunks of 200. Batch Apex rather than a queueable
chain, because Developer Edition, trial and scratch orgs stop a chain after five jobs.

`SampleDataLoader.remove()` starts deleting every record carrying the flag, in stages of
about a hundred records run by `SampleDataRemoveBatch` (a `SampleDataStageBatch` subclass, so
removal has no queueable chain limit either): each module's records first, in reverse module
order (`SampleDataFile.RemoveStages`), because a gift points at a person and a household, then
Core's (`SampleDataRemoveStages`): connections, affiliations, contacts and accounts. Allocations, soft credits and tributes are details of a gift, and
installments are details of a commitment, so they go with their master. Both actions are
exposed to admins on the **Sample Data** tab (`sampleDataManager` LWC);
see `docs/admin-guide/sample-data.md`.
`scripts/org/seed-sample-data.sh` runs the load from the command line for contributors
setting up a scratch org.
