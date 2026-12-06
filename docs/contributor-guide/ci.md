# Continuous integration

This page explains what `.github/workflows/ci.yml` does, how the org tests run locally, and
how to sign off commits under the project's DCO policy.

The workflow never touches a Salesforce org and holds no org credential: it sets
`permissions: contents: read` (the one job that posts a status adds `statuses: write`). Apex
tests run only on a maintainer's or contributor's machine, through
`scripts/org/run-org-tests.sh`, which posts the required `Org tests (local)` status. To run the
gates and package builds from a new machine, see the
[fresh machine runbook](fresh-machine-runbook.md).

## Jobs

### `static`

Runs on every pull request and push to `main`. No Salesforce org is needed for this job.
Steps:

1. `npm ci`
2. `npm run prettier:verify`
3. `npm run lint`. Besides the LWC rules, it holds the pure modules to plain JavaScript:
   each file in `PURE_MODULES` at the top of `eslint.config.js` (today `c/csvParser`,
   `c/zipReader`, `c/filesImportModel` and the import wizard's `xlsx.js`) fails
   lint if it imports `lwc`, `lightning/*` or `@salesforce/*`. A pure module is a helper inside
   a component bundle (its file name differs from the bundle's), or a shared service module,
   that works on plain values only; add each new one to the list, and the config
   refuses to load if a listed file no longer exists, so a rename cannot drop a module out
   of the rule silently. Without the rule the next edit can pull in the platform and the
   module stops being testable without stubs.
   Lint also refuses `toISOString().slice(0, 10)` (and `substring`, `substr`, `split('T')`)
   anywhere in LWC code, tests included: `toISOString()` is UTC, so an evening user west of
   Greenwich gets tomorrow. Use `isoDate()` from `c/barnFormat` for today or
   any local day, and `utcIsoDate()` for the UTC day of a UTC timestamp; `barnFormat.js` is the
   one file exempt.
   The next workflow step, `npm run lint:slds`, runs Salesforce's SLDS linter
   (`@salesforce-ux/slds-linter`, pinned in `package.json`) over every component's HTML and
   CSS under `packages/`, failing the build on any SLDS 2 (Cosmos theme) finding: a
   hard-coded color, spacing, font size, shadow or radius instead of a `--slds-g-*` global
   styling hook, a deprecated `--lwc-*` design token, a private or unsupported hook, an
   override of an SLDS class, a retired class name (`--` modifiers instead of `_`), or the
   modal close button issue. The CLI exits 0 when it finds warnings only, and most SLDS 2
   findings are warnings, so the script passes only when the linter prints "No SLDS
   Violations found". `npx slds-linter lint packages --fix` applies the safe fixes; review
   each one.
4. `npm run test:unit:coverage`. `jest.config.js` sets a `coverageThreshold` (statements 89,
   branches 79, functions 89, lines 89: about two points under the current totals), so the
   step fails when coverage drops below it. Raise the floor as coverage rises; never lower it
   to land a change. Each component test also calls `expectAccessible(element)` from
   `barn/a11y` (`packages/core/test/jest-helpers/a11y.js`): it fails on a lightning form
   control with no label, a button icon or button menu with no alternative text, a button or
   link with no text, an image with no `alt`, or a positive `tabindex`, and it also runs
   `@sa11y/jest` (axe-core with Salesforce's rules) whenever that package is installed (it is
   not a devDependency yet). `scripts/ci/check-jest-a11y.py` fails the build if a component
   with a template has no test making that call and is not in
   `scripts/ci/jest-a11y-baseline.txt`, or if a baseline entry now makes it; the baseline only
   shrinks.
5. `scripts/ci/check-namespace.sh`, failing the build if a hard-coded namespace prefix
   appears in source.
6. `scripts/ci/check-standard-objects.sh`, failing the build if a standard Salesforce
   object is referenced outside the gift mirror and Nonprofit Cloud classes of
   `packages/nonprofit` (there only in string literals, checked with
   comments and strings blanked, so a static reference still fails), and separately if any Apex or metadata
   file names a Nonprofit Cloud object. The second half covers the fundraising objects, the
   objects a household is actually built out of there (`PartyRelationshipGroup`, whose Type
   of Household is what makes an Account a native household, and `AccountContactRelation`,
   which carries membership), and the contact point objects. It is checked in Apex and
   metadata only, because a component's JavaScript cannot reference an SObject and several of
   our own component names are the same words. A gate that matched
   `GiftTransaction` alone would let Core name the two objects Nonprofit
   Cloud households are made of and still pass.
   It also checks BarnCRM Nonprofit's object and field declarations (everything
   under `packages/nonprofit/**/objects/`): its Apex may name Campaign or Opportunity as strings,
   but a lookup, formula or field declared on one of those objects is resolved at deploy time
   and refuses the install where the object is absent. A folder named after a denied object
   fails, and so does a denied name in the file outside its prose (label, description, help
   text, values).
   The next workflow step, `scripts/ci/check-person-account-fields.py`, closes the gap both
   gates leave: a static reference to a Person Account field (`IsPersonAccount`,
   `PersonEmail`, `PersonMailingPostalCode`, any `__pc` or `__pr` field) anywhere under
   `packages/`. Apex comments and string literals are ignored,
   because holding the name as text and resolving it through describe is the allowed seam
   (`dynamic-apex.md`); a token such as `Account.PersonEmail`, a static SOQL query naming one,
   an `@salesforce/schema` import, a `field-name` attribute, or a metadata reference such as a
   permission set field grant fails. Custom metadata records are data and are skipped. There
   is no exemption marker.
   The step after it, `scripts/ci/check-field-references.py`, fails the build when Apex, a
   component or metadata names one of BarnCRM's own custom fields or objects that no
   package defines any more. **The dev gate orgs (barn-pa, barn-sales) keep every field ever
   deployed to them, so a reference to a removed field still compiles there and the org
   gates pass. Only this check or a clean org catches it.** A field removed from a package
   can come back in a SOQL SELECT and fail the check-only deploy to a clean org.
   - The index is every `objects/<Object>/` folder and `fields/<Field>.field-meta.xml`
     under `packages/`, plus sharing reasons, report types (`Gifts__c`) and child
     relationship names (`Gift_Allocations__r`).
   - A custom name is `Name__c`, `Name__mdt`, `Name__e` or `Name__r`. A namespaced name
     (`npsp__Name__c`) belongs to another package and is skipped.
   - `Object.Field__c` on an object the repo defines (a standard object counts when the
     repo adds a field to it) must name a field of that object. A static SOQL query on a
     repo object must name only that object's fields; a subquery is checked against its
     own FROM. Any other unnamespaced custom name must exist somewhere in the repo.
   - Fields on an object the repo does not define (`GiftTransaction.X__c`, a query FROM an
     NPC object) are skipped. So are Apex comments and string literals (dynamic SOQL and
     `record.get('X__c')` are the describe seam), Jest tests, metadata prose (label,
     description, help text, values) and XML comments. In JavaScript only
     `@salesforce/schema` imports and strings that are exactly `Object.Field__c` count; in
     HTML, `field-name` and `object-api-name` values.
   - Custom metadata records are checked too: each `<field>` must be a field of the
     record's type.
   - A justified exception goes in `scripts/ci/field-references-allowlist.txt` as
     `path token  # reason`, with the token as the check prints it. It has no entries today.
   - Its tests are in `scripts/ci/tests/test_check_field_references.py`.
7. `scripts/ci/check-object-allowlist.py`, failing the build if Apex or an `objects/`
   folder anywhere under `packages/` names a standard object that is not on the allowlist
   in that script. This is the other half of check 6 and the stronger shape: check 6 is a
   denylist, so it can only fail on a name somebody thought to write down, and the failure
   that matters is the object nobody thought of. A static Apex reference to an object a
   subscriber org does not have is a compile error, and one compile error in one class
   refuses the whole package, so the promise that Core installs on a Platform-only org
   needs a gate where everything is forbidden unless it is listed.
   Each allowed name carries its reason on its own line in the script. Names are read only from positions where a bare identifier can be an
   SObject (`new X(`, `List<X>`, `X.SObjectType`, `FROM X`); the docstring says why that is
   narrower than every possible reference, and an unrecognized name always fails, so
   widening the patterns is safe.
   A line carrying the `// detection-only:` marker is skipped, the same marker check 6
   honours and for the same reason: a name held as a String constant, or inside the text
   of a query only run after a describe says the object is there, is not a compile-time
   reference and cannot refuse a deployment. That is the required pattern for an
   object a subscriber org may not have, so the gate permits the one shape the
   architecture insists on.
8. `scripts/ci/check-custom-metadata.py`, failing the build if a shipped custom metadata
   record names a field its type does not define. Such a record refuses the whole
   deployment, and nothing else in the suite sees it: the offline Apex compiler does not
   read custom metadata records. It also fails a record that uses the `xsd:` prefix
   without declaring `xmlns:xsd`, a label over 40 characters, and a missing label (see
   "Resolved 2026-09-22" below, a custom metadata deploy failure kept as a worked example). And it compares each migration import template (key
   `npc_` or `npsp_`) with its sample export in `docs/admin-guide/samples/`: the Apex tests
   build rows from the template's own headings, so only this sees a misspelt heading.
   It also checks where each shown Setting Definition row sits (`Section__c`, `Group__c`,
   `Box__c`, `Section_Icon__c`, `Section_Order__c`; see `module-settings.md`): rows of one
   section agree on group, icon and order, a section in a group gives its icon and order, and
   on a page where any row names a box other than Limits and Retention every row names one.
   `scripts/ci/check-labels.py` does the same for custom labels: a name or short
   description over 80 characters, a value over 1000, or any of them missing, each of
   which only an org would otherwise report.
   `scripts/ci/check-label-budget.py` fails when the label total across all packages
   passes its budget (3,215; target 3,000), when a label is referenced nowhere in
   `packages/`, or when a label reads as help prose (a sentence whose name ends in a help
   word such as `Intro`, `Help`, `Description`, `Note` or `Empty`; see the script's docstring). An org allows 5,000 custom labels; installed managed package labels do not
   count, but every source deploy does, beside the org's own labels, and a source deploy
   never deletes a label. Reuse an existing label of the same text and meaning (Core's
   `Core_Kit_Save`, `Core_CmdtManager_CancelButton`, `Core_OrgOptimizer_Refresh`, the
   `Core_Shared_*` words and the `Core_Format_*` patterns such as `{0} ({1})`; modules may
   use a Core label once it is unprotected) before adding one. Help and guidance prose
   is never a label: it goes in the package's help catalog (`docs/contributor-guide/ux-kit.md`,
   Help Text).
   `scripts/ci/check-custom-object-count.py` counts the `__c` objects and custom settings the
   packages define (each name once) and fails at 200, the Enterprise Edition limit (the suite
   reached 201 once); it warns from 190 and prints the count per package.
   `scripts/ci/check-fallback-layouts.py` fails on a tabbed custom object with no
   `layouts/X__c-*.layout-meta.xml` in its package (the New and Edit windows read it).
   `scripts/ci/check-layout-standard-actions.py` fails on a packaged layout that lists the
   standard `LogACall`, `NewTask` or `NewEvent` action, which fails a managed install into an
   org without the namespace: list the layout on its module's catalog row
   (`BarnCRM_Module__mdt.Activity_Layouts__c`) instead, and Core adds the actions after install.
   `scripts/ci/check-label-protection.py` fails on a label with `<protected>false</protected>`
   whose name appears in no other package: an unprotected label becomes subscriber-visible API
   once packaged, so a label is unprotected only when another package reads it (the reverse,
   a cross-package label that is protected, is `check-namespace-readiness.py`). Omit
   `<protected>` or set it true; when a module starts to use a Core label, set it false.
   `scripts/ci/check-list-views.py`, `check-log-in-loop.py` and
   `check-shipped-permission-sets.py` run in CI too (each failure message names the fix).
   `scripts/ci/check-apex-budget.py` fails when a package's non-test Apex, measured as the
   org measures it (every character but comments; `@IsTest` classes excluded) after the
   indentation strip described below, passes its cap (`CAPS` in the script, re-based to the
   stripped size and about 0.5 to 2 percent above each package's size), or when a
   package has no cap. It prints the stripped total, which is what an org counts, and the raw
   repository total beside it; the caps and targets apply to the stripped one. An org allows 6,000,000 characters for its own code and every unmanaged
   BarnCRM package together, and scratch orgs allow 10,000,000, so only this sees growth.
   Raise a cap only in the pull request that needs it, and say why. The trim pass targets
   5,000,000 for the full suite (Core and every module in one org) and 2,000,000 for
   Core (the check reports the distance); a full suite over 5,600,000 fails the check;
   `--report` prints each package's size and the largest classes.
   **Apex is indented with tabs** (`"useTabs": true` in the `*.{cls,trigger}` override of
   `.prettierrc`, with `tabWidth` still 4 so lines wrap where they did). The org counts every
   character but comments, leading whitespace included (about a quarter of the source was
   indentation), and a tab is one character where four spaces are four: in one test org, BarnHelp's
   `ApexClass.LengthWithoutComments` fell from 4,380 to 3,672 (16 percent), and the whole suite
   from 4,394,706 to 3,523,686 characters (Core from 2,421,585 to 1,942,950). Format with
   Prettier and the repository's configuration, so a hand-indented file does not creep the
   count back up.
   `scripts/ci/check-aura-lds.py` fails on an `@AuraEnabled` method that is one
   user-mode query over one object, or one single-record DML statement, with no aggregate,
   describe, service call or system-mode work: the LWC reads or writes that with a GraphQL
   wire or `uiRecordApi`. Existing matches are listed in `scripts/ci/aura-lds-allowlist.txt`
   as `Class.method`, each marked keep (with the reason) or convert (with the target); remove a line when its method is converted (a stale line fails
   too). DML words inside string literals do not count as a write.
   `scripts/ci/check-lwc-namespace.py` fails when a Lightning web component hands the platform
   a custom API name written as text: a quoted `X__c` or `X__r` on a line naming
   `objectApiName`, `apiName`, `fieldApiName`, `fields`, `fieldName`, `getFieldValue`,
   `getPicklistValues`, `getObjectInfo(s)`, `createRecord` or `updateRecord`; inside a
   `*FIELDS` or `*OBJECTS` array constant or an `*OBJECT*` constant; an unquoted key of a
   `defaults: { ... }` record form object; `.fields.X__c`; a bare name in a gql`` query; and
   `object-api-name="X__c"` or `field-name="X__c"` in a template. In a managed install such a
   name stays unprefixed and the platform refuses it ("did you mean barn__Ticket_Type__c?");
   use a schema import (`@salesforce/schema`), which carries the namespace. Keys of plain
   objects an Apex controller builds are not the platform's names and are not flagged; an
   Apex method that returns SObjects serializes their keys with the prefix, so read them
   through `withoutNamespace` from `c/barnFormat`. Justified exceptions are listed in
   `scripts/ci/lwc-namespace-allowlist.txt` as `path: literal` with the reason; a stale line
   fails. `--list` prints every match. The same check fails on any dynamic import with a `c/`
   specifier (`import('c/x')`), with no allowlist: packaging namespaces a static import but not
   a dynamic one, so in a managed install the browser asks for `c:x` and the import fails.
   Import the component statically.
   **Deploys and package builds strip the indentation that is left.** The
   repository stays formatted and readable; the copy that goes to an org loses the leading
   spaces and tabs on every line of every `.cls` and `.trigger` file. That took
   the full suite from 5,307,460 raw characters (88 percent of 6,000,000) to 4,902,193 (82
   percent) when it was introduced. `scripts/packaging/strip-apex-indent.py --stage DIR` copies `sfdx-project.json`,
   `.forceignore` and every package directory into `DIR`, with Apex stripped and every other
   file, `-meta.xml` included, byte for byte; a line that starts inside a string literal is left
   alone. Newlines stay, so stack traces and coverage report the repository's line numbers.
   Apex viewed in Setup appears without indentation and behaves identically.
   `deploy-packages.sh` (and so `run-org-tests.sh` and `create-scratch-org.sh`),
   `seed-sample-data.sh`, `create-versions.sh` and `package-upgrade-test.sh`'s builds each stage
   once and run `sf` from the staged copy, and remove it on exit. `STRIP_APEX_INDENT=0` skips
   staging and deploys the source as written (debugging, or when you want a scratch org's
   source tracking to see the repository files: tracking records for a staged deploy live in
   the staged copy and are discarded). Run `sf project deploy start` by hand from the
   repository and the raw source goes, which an org counts about 8 percent larger. Unit tests:
   `scripts/ci/tests/test_strip_apex_indent.py`.
   `scripts/ci/check-help-text.py` checks those catalogs (`BarnHelp_<Package>.json`): every
   key a `helpText`, `BarnHelp.text` or `help-key` names is in its package's catalog and
   written as a literal, every catalog key is used and is not also a label, translations are
   listed and hold only English keys, no text holds an em or en dash, and code reads only its
   own package's and Core's help.
   `scripts/ci/check-metadata-lengths.py` (`npm run check:metadata-lengths`) covers the
   other limits only an org reports: a description over 255 characters on a custom
   permission, permission set, permission set group, FlexiPage, Lightning web component
   bundle, tab or app; a field label over 40, inline help over 510, a field or object
   description over 1000, a custom label value over 1000; two layout actions with the same
   sort order or name; a record page visibility rule that tests a lookup field itself (the
   platform refuses EQUAL and NE there, so test a field across it, such as
   `{!Record.Donor_Account__r.Name}`); a dynamic related list column value that names
   several fields instead of one per `valueListItems`; and an Apex class, interface or enum named after a reserved Apex type
   (Page, Package, Type, Object, Limit, Group, Case, Sort, Select, Trigger, System, Schema,
   Database). Lengths are counted with leading and trailing whitespace trimmed but the line
   breaks and indentation inside counted, as the platform does, so a description that
   Prettier wraps across lines needs a few characters of room.
9. `scripts/ci/check-symlinks.sh`, failing the build if a tracked file is a symlink
   pointing outside the repository or at an absolute path. Such a link resolves on the
   machine that committed it and dangles everywhere else, so every local check passes and
   CI fails. This ran because a stray `.tools` symlink, left in an agent worktree and swept
   in by `git add -A`, can break the offline Apex compile check on `main`.
10. `scripts/ci/check-permission-sets.py`, failing the build if a packaged permission set
   grants access to a class, tab, app, custom permission, object, record type or field that
   the repository does not ship, or a permission set group contains a set that is not there. A dangling grant refuses the whole deployment, and the
   permission sets are assembled by hand at every merge from each branch's integration
   file, so the reference and the metadata can drift apart silently.
   Alongside it, `scripts/ci/check-generated-permission-sets.py` fails the build
   when a role trio's Admin or Read Only set differs from its Staff set plus its delta in
   `scripts/permission-sets/deltas/<Prefix>.json`. Those two sets are generated: change the
   Staff set or the delta, then run `python3 scripts/permission-sets/generate.py`. The
   committed XML stays the deployed source.
   `--bootstrap <Prefix>` writes the delta that reproduces a trio's current sets.
11. `scripts/ci/check-help-links.py`, failing the build if a Setting Definition's Learn
   more link points at a page that does not exist. `SettingsController` appends
   `Help_Path__c` to a base already ending in `docs/admin-guide/`, so a row storing
   `admin-guide/access.md` produces a 404 that nothing else notices: the value is a string,
   so it deploys, and it is only wrong once an administrator clicks it in an org looking for
   help.
12. `scripts/ci/check-visual-standard.py`, failing the build if a Lightning web component
   adds a look the suite visual standard replaced: `slds-text-title_caps`, a solid
   `slds-box slds-theme_*` message, a `slds-table` that does not stack on a phone (unless it
   carries `data-wide-table`), a `<table>` with no `aria-label`, `aria-labelledby` or
   `<caption>`, or an inverse badge. Screens
   built earlier are counted in `scripts/ci/visual-standard-baseline.txt`; a count may only go
   down. See [UX kit](ux-kit.md#visual-standard).
   `scripts/ci/check-components-reachable.py`, failing the build if a Lightning web
   component marked `isExposed` is on no flexipage, in no quick action, nested in no other
   component, and not named in the settings console import switch. Exposed means an
   administrator *could* place it, never that the package ships anywhere that does, and an
   unreachable component is a feature that does not exist however green its tests are. Typical
   causes are a panel a guide tells users to find that no page shows, and a component named
   across a package boundary the settings console cannot cross.
13. `scripts/ci/check-record-pages-assigned.py`, failing the build if a packaged record page
   flexipage is named by no `actionOverrides` assignment, or if an app assigns one for some
   of the form factors it declares and not the others. The reachability check proves a component is on a
   page and says so in its own header that it proves nothing about the page: a FlexiPage
   cannot name the record type it serves, that assignment lives in the Lightning app, and a
   page nothing assigns is never shown, so the component sits on a page nobody opens. Same
   defect class one level up, and the same symptom: it deploys, every test passes, and the
   administrator sees none of it until they wire it up by hand in the Lightning App Builder.
   Beside it, `scripts/ci/check-record-page-copies.py` fails the build if a module copy of
   Core's `Contact_Record_Page` or `Account_Record_Page` (`<Prefix>_Contact_Record_Page`)
   lacks any component Core's page has. A copy may add panels, never drop one.
14. `scripts/ci/check-openapi.js` (`npm run check:openapi`) fails the build if
   `docs/api/inbound-gift-api.openapi.yaml` does not parse as YAML, is
   not OpenAPI 3.1, has a `$ref` that resolves to nothing, an operation without a unique
   `operationId` or a response without a description, or has drifted from the Apex: its
   request properties and required list against `InboundGift`, its result properties
   against `InboundGiftResult`, its `outcome` and `errorCode` values against that class's
   constants, and its two length limits against `InboundGiftRequest`. The document is only
   read by integrators' tools, never by the build, so without this a broken file or a new
   field missing from it would ship and be found by a partner. It is not a full OpenAPI
   validator, which would need a network install; it reads the file with the `yaml`
   package already in `devDependencies`.
15. `scripts/ci/check-setting-defaults.py`, failing the build if a Setting Definition's
   `Default_Value__c` is not a JSON literal, a module's Checkbox, Number or Picklist
   row ships none, a DeveloperName or group plus key repeats across packages, a module's
   picklist values overrun the short read, a hierarchy custom setting ships a checkbox
   switched on, or a class outside the tests saves the record `getOrgDefaults()` returned. An
   unsaved setting reads only its shipped default, so a default that is missing or unreadable
   switches a feature off on every fresh install, silently, which is a defect only an org run
   finds. A ship-on
   setting added in an upgrade needs no upgrade step.
   `scripts/ci/check-setting-object-explicit.py` fails the build if a Setting Definition
   record omits `Settings_Object__c`. A custom metadata default is applied only when a record
   is created, never when a record that omits the field is redeployed or upgraded, so an org
   keeps the value it first stored, which can point at an object that no longer exists and
   refuse every save with "That setting does not exist in this org".
   `scripts/ci/check-apex-access-modes.py` fails the build if packaged Apex (tests
   excepted) leaves its sharing or access mode to the platform default: a class
   with no `with`, `without` or `inherited sharing` keyword (an inner class only when it
   touches the database), an inline query with no `WITH USER_MODE` or `WITH SYSTEM_MODE`, a
   DML statement with no `as user` or `as system`, or a `Database` or `Search` method with no
   `AccessLevel`. A query string that carries its own `WITH` clause is marked with an
   `// Access mode:` comment on the call's line or the line above. From API version 67.0 a
   query or DML statement with no mode runs in user mode and a class with no keyword runs
   with sharing (Apex Developer Guide, Versioned Behavior Changes), so an elevated read that
   relied on the old system-mode default fails for a user without access, and only an org
   run as that user shows it.
   `scripts/ci/check-auraenabled-guards.py` fails the build if an `@AuraEnabled` method does
   something risky and calls no permission guard. A method relies on
   Apex class access plus user-mode queries and DML, which the check above enforces; a custom
   permission check is required only when the method's own body runs in system mode
   (`AccessLevel.SYSTEM_MODE`, `WITH SYSTEM_MODE`, `as system`), sends email (`Messaging.`),
   makes a callout (`Http`, `HttpRequest`), deletes in bulk (`Database.delete`, `delete` of a
   collection, a call into a `BulkDelete*` service) or saves settings (`SettingsService`,
   `SettingStore`, `SettingsWriter`, `ModuleSettings` save calls). Email, callouts, system-mode
   writes (DML `as system`, or a `Database` DML method given `AccessLevel.SYSTEM_MODE`) and
   bulk deletes are also followed out of the method, through same-class helpers and
   `Class.method(` calls into any other packaged class, up to four levels, stopping at a method
   that calls a guard itself, so a service that sends the email, makes the callout, writes in
   system mode or deletes in bulk counts against the `@AuraEnabled` method that reaches it
   A system-mode read and a settings change count only in the method's
   own body. `ErrorLogWriter` is not followed: it writes only the package's own Error Log rows
   and nearly every catch block reaches it. A guard is `FeatureManagement.checkPermission`,
   `BarnCRMPermissions.*`, or a `require*`, `canManage*`, `canSave*`, `canRun*` or
   `assert*Permission*` call, in the method or a same-class helper it calls (up to three
   levels). A method that is risky but needs no gate is listed in
   `scripts/ci/auraenabled-guard-allowlist.txt` as `Class.method | reason`; the reason is
   mandatory, and an entry fails once the method is guarded, no longer risky or gone.
   `scripts/ci/check-tests-run-as.py` fails the build if an `@IsTest` or `@TestSetup` method
   in a package (the vendored engine excepted) never calls `System.runAs` and
   carries no `// runs-as: deploying user (reason)` comment (a `@TestSetup` that only calls
   `TestUsers` is fine), or if a `TestUsers` call made in two or more test methods of a class
   is not also made in a `@TestSetup` of that class. See "Tests run as a user they create"
   below for why.
   `scripts/ci/check-aura-non-admin-tests.py` fails the build if a class with an
   `@AuraEnabled` method has no test that calls it and builds a non-admin user
   (`TestDataFactory.createUser`, `TestUsers.standardUserWith`, `peopleReaderWith`,
   `minimumAccessUserWith`, or a user on `TestUsers.readOnlyProfileId()` and the like), unless
   `scripts/ci/aura-non-admin-allowlist.txt` lists it as `# admin only: reason` or as
   `# not yet`. `TestUsers.admin()` keeps the administrator's profile, so a test run only as an
   admin cannot see a missing field permission or class grant that breaks the page for staff
   (admin test calls far outnumber non-admin ones). The `not yet` entries
   only shrink: one fails once its class has such a test. Write the staff test as a Standard
   User holding the package's Staff or Read Only set (`BarnCRM_Staff`, `Giving_Staff`), with
   records the user owns where the object is private.
   `scripts/ci/check-test-relevance.py` fails the build if a test class (the vendored engine
   excepted) has neither `@IsTest(testFor='...')` nor `@IsTest(critical=true)` and is not in
   `scripts/ci/test-relevance-cross-cutting.txt`, or if a `testFor` names a class or trigger
   that is not in `packages/`. See "Relevant tests" below.
   `scripts/ci/check-lwc-apex-params.py` fails the build if a component calls an Apex method
   with an object literal whose keys are not that method's parameter names. The platform
   drops an unknown key without an error and the parameter arrives as null, and a Jest mock
   accepts any shape, so nothing else sees it.
   `scripts/ci/check-aura-param-types.py` fails the build if an `@AuraEnabled` method takes a
   parameter whose type is an Apex class of the packages, an inner class, an interface or enum,
   or a List, Set or Map holding one. In a namespaced org (`barn-ns`, every managed package
   install) such a parameter arrives with every field empty, or the call fails with "An
   internal server error has occurred", and Jest and unnamespaced orgs never show it. The method takes
   `String <thing>Json` instead, reads it with `JSON.deserialize`, and the component sends
   `JSON.stringify(...)`; see the UX Kit's Text and Date Helpers. A justified exception goes in
   `scripts/ci/aura-param-types-allowlist.txt` as `Class.method | reason`; the reason is
   mandatory, and an entry fails once the method no longer takes a custom type.
   `scripts/ci/check-aura-class-access.py` fails the build if an Apex class with an
   `@AuraEnabled` method that a component imports is granted (`classAccesses`) in no permission
   set of the package that holds the class or the component. The platform refuses the call for
   a user without that grant, and a Jest mock cannot see it. A deliberate exception goes in
   `scripts/ci/aura-class-access-allowlist.txt` as `Class  reason`.
   `scripts/ci/check-aura-same-package.py` fails the build if a component imports an Apex
   method of a class in another package. A package version build refuses it even within one
   namespace, and an `@AuraEnabled` method cannot be `@NamespaceAccessible`, so the component
   calls a class of its own package, which calls a `@NamespaceAccessible` twin in the other
   (`QueryFieldCatalog.objectInfo`, `ImportController.batch`).
   `scripts/ci/check-trigger-handler-records.py` fails the build if a class that extends
   `TriggerHandler` (directly or through another handler) reads `Trigger.new`, `Trigger.old`,
   `Trigger.newMap` or `Trigger.oldMap`. A handler reads its records through `newRecords()`,
   `oldRecords()`, `newRecordsById()` and `oldRecordsById()`, because the dispatcher narrows
   them and reruns a handler on the rest after a failure; only
   `TriggerHandler` reads the platform's own.
   `scripts/ci/check-trigger-static-state.py` fails the build if a trigger handler's `before`
   method assigns a new collection to, or clears, one of the handler's static `Map`, `Set` or
   `List` fields. Such a field carries what the before event noted to the after event, and a
   save of more than 200 rows (two chunks) or a dispatcher retry runs the before again, so a
   reset drops the first chunk's state. Add to it keyed by record
   Id and remove what the after event used; a deliberate reset is listed in
   `scripts/ci/trigger-static-state-allowlist.txt` with its reason. Each handler holding such
   state has a test that saves or deletes more than 200 rows at once.
   `scripts/ci/check-global-describe.py` fails the build if packaged Apex other than
   `NamespaceUtil` calls `Schema.getGlobalDescribe()`. The describe costs about 12 ms of CPU in
   a large org and cannot change within a transaction, so every class reads the one copy
   `NamespaceUtil.globalDescribe()` keeps per transaction and running user. Test
   classes are exempt.
   `scripts/ci/check-async-starter.py` fails the build if packaged Apex calls
   `Database.executeBatch` or `System.enqueueJob` directly, outside `AsyncStarter` and the
   allowance `scripts/ci/async-starter-allowlist.txt` gives each file. A button or
   nightly step starts its work with `AsyncStarter.batch(work, scope, context)` or
   `AsyncStarter.queue(work, context)`: it refuses when 95 batch jobs are already waiting or
   this request may queue no more, logs the refusal once and throws
   `AsyncStarter.BusyException`, whose message asks the person to try again in a few minutes.
   The allowlist keeps jobs that chain themselves, starts from a trigger or save, post-install
   steps and batches over values; its counts must match, so lower one as a call moves over.
   `scripts/ci/check-shadowed-constants.py` fails the build if a local, parameter or loop
   variable has the name of a `static final` constant of its class, ignoring case, and the
   constant's spelling is read where the variable is visible. Apex names ignore case, so a
   parameter `context` hides `CONTEXT` and `CONTEXT + '.run'` logs the job context object
   instead of the class name; a call that happens to fit compiles and does the wrong thing
   silently. A local's own initializer still reads the constant. Rename the variable; a
   deliberate one goes in `scripts/ci/shadowed-constants-allowlist.txt` as
   `ClassName.name # reason`.
16. `python3 -m unittest discover -s scripts/migration/tests`, the migration kit's unit tests
   ([Migration kit](migration-kit.md)). They need no org, and one of them builds the
   mapping from the real package source, so a new object or field that breaks it fails here.
17. `scripts/ci/check-flow-templates.py`, failing the build if a switchable Core automation
   has neither a Flow template (`Template_<registry name>`) nor a row on
   `docs/admin-guide/flow-templates.md` saying why it has none, or if a template ships active
   or not marked as a template.
   `scripts/ci/check-deploy-readiness.py` (unit tests in `scripts/ci/tests`) fails the build
   on deploy errors the org gate would otherwise only find after starting: a Core folder not
   named in `CORE_STAGED` in `scripts/org/deploy-packages.sh`, a custom object whose
   `enableSharing`, `enableBulkApi` and `enableStreamingApi` are not all equal, or a custom
   object without `nameField`, `label` or `pluralLabel`, or a permission set that grants
   Create on a platform event (`__e`) without Read. The rules are listed in its header.
18. A grep check that fails the build if any tracked file contains an em dash character.
19. `scripts/ci/check-public-terms.sh` ("Check no file names an internal document or a private
   org"), failing the build if a tracked file names an internal planning document or a private
   organization, so the public repository stays free of both.
20. Installs the Salesforce CLI and the `code-analyzer` plugin, then runs
   `sf code-analyzer run --workspace packages --rule-selector Recommended --severity-threshold 2`,
   then a second run with `--rule-selector "(pmd,eslint,regex,retire-js,flow,cpd):(AppExchange,Security)"`
   (every rule tagged AppExchange or Security, the rules an AppExchange security reviewer runs)
   and the same threshold. The second run happens even when the first failed. The Graph Engine
   (`sfge`) is left out of both by naming the other engines, because it needs its own set-up and
   crashes without it; `scripts/org/release-gate.sh` runs it once per version. The results are uploaded as
   a build artifact (`code-analyzer-results.html` and `.json`, `code-analyzer-appexchange.html`
   and `.json`) even if the job fails, so anyone can download and read them from the workflow
   run page.

If `packages/` has no Apex or JavaScript yet, Code Analyzer may report nothing to scan.
That is expected in the early scaffold and is not a failure.

### One command for every offline check

`bash scripts/ci/run-offline-checks.sh` runs every check that needs no org, in CI's order:
each `scripts/ci/*.py`, each `scripts/ci/check-*.sh`, the offline Apex compile check, the
OpenAPI check, the migration kit tests, the em dash scan, `npm run lint`,
`npm run prettier:verify`, `npm run lint:slds` and `npx sfdx-lwc-jest --silent`. It prints one
`PASS` or `FAIL` line per check and, for a failure only, the last 30 lines of that check's
output. The exit status is non-zero if anything failed. If `node_modules` is missing it tells
you to run `npm ci` and stops.

- `--fast` skips Jest, the `scripts/ci/tests` suite and Code Analyzer.
- `--analyzer` also runs `sf code-analyzer run --severity-threshold 2` (the Recommended,
  AppExchange and Security rules) on the Apex and JavaScript files changed against
  `origin/main`. It is slow, so it is off by default.

### Run the same checks locally, before you push

Every gate above except the org tests runs on a laptop, and all of them are fast. For a
feature pull request these, with Jest (`test:unit`), are the whole test duty: org tests run once
per integration batch, through the gate script described under "The org test gate":

```
npm run prettier:verify
npm run lint
npm run lint:slds
npm run test:unit
npm run check:namespace
npm run check:standard-objects
npm run check:object-allowlist
npm run check:custom-metadata
npm run check:metadata-lengths
npm run check:symlinks
npm run check:permission-sets
npm run check:help-links
npm run check:components-reachable
npm run check:record-pages-assigned
npm run check:openapi
npm run check:setting-defaults
npm run check:flow-templates
npm run check:tests-run-as
npm run check:test-relevance
npm run check:apex
npm run check:analyzer
```

`check:analyzer` is the one most easily forgotten, because it is the slowest and needs the
Salesforce CLI with the `code-analyzer` plugin. It is also the one that enforces a
non-negotiable: zero high or critical findings before merge. Skipping it locally means
finding out from a red build.

## Connecting a Dev Hub

Org tests run on your machine, so every contributor who runs them needs a Dev Hub of their own
(or access to one). This is the setup, once, by someone with administrator access to the org
being used as the Dev Hub.

A Dev Hub is not special. Any Salesforce org can be one, including a free Developer Edition,
and its edition does not constrain the scratch orgs it creates. Use a development org, never a
production org holding real constituent data: the CLI login grants full API access to
whatever org it names.

1. **Enable Dev Hub in the org.** Setup, then Quick Find, then Dev Hub, then switch Enable Dev
   Hub on. The switch cannot be turned off again, which is why this belongs in a development
   org. Nothing else on that page is needed yet: second generation packaging stays off until
   the namespace is settled.
2. **Install the Salesforce CLI locally**, if it is not already there: `npm install -g @salesforce/cli`, then `sf --version`.
3. **Log in to the org and mark it the default Dev Hub.** `sf org login web --alias devhub --set-default-dev-hub` opens a browser; sign in as the administrator of that org.
4. **Check it took.** `sf org list` shows `devhub` with a Dev Hub marker. `sf org display --target-org devhub` shows the username and instance you expect.
5. **Prove it can create a scratch org.** `scripts/org/create-scratch-org.sh platform-only smoke --days 1` creates the org, deploys Core and assigns the permission sets. If that fails, fix it here rather than in a test run. Delete it with `scripts/org/delete-scratch-org.sh smoke`.
6. **Create the test org**, which is the next section. The Dev Hub alone does not run any test: it is what lets you create the org that does. Expect to fix a few failures on the first run that reaches the Apex tests.

Never commit, paste into an issue or share an `sfdxAuthUrl` (from `sf org display --verbose`):
it carries a refresh token, and anyone holding it has API access to the org. To revoke a
login, revoke the connected app session in the org under Setup, Connected Apps OAuth Usage.

### The test org is one long lived org, not a new one per run

The gate script deploys into a single org that you name by alias and keeps using it. It does
not create or delete anything.

That is a deliberate trade, and it is worth being clear about what it costs. A fresh scratch
org per run is a clean room: what passes, passes against exactly what this repository
contains. A long lived org accumulates. Deleted metadata is not removed by a deploy, so a
class or field you deleted here still exists there; a test can pass because of something left
behind by an earlier run. When a result looks surprising, recreating the org is the first
thing to try, not the last.

Two consequences follow.

**It expires, and then every run fails at login.** The org is a scratch org, and Salesforce
caps those at 30 days. Every run prints the days remaining and warns from a week out;
`scripts/org/check-org-expiry.sh` does that and never fails a run on its own. Refreshing the
org means recreating it with `--replace`, because a new org has new credentials.

**One org means one shape.** The four shape definitions still exist and still matter, but a
run exercises whichever shape the org was created from. Use `person-accounts` unless you have
a reason not to: it is the closest an ordinary Dev Hub gets to the Agentforce Nonprofit orgs
customers run. Testing a second shape means a second org.

### Creating the Test Org

Do this on your own machine, after the Dev Hub steps above.

The default test org uses the alias `barn-pa`; the gate script runs against whatever alias you
give it.

1. **Create it**, 30 days, from the shape you want to test:
   `SF_TARGET_DEV_HUB=<devhub-alias> scripts/org/create-scratch-org.sh person-accounts barn-pa --days 30 --replace`
   This deploys Core, assigns the permission sets and seeds the sample data. Note the expiry
   date it prints.
2. **Run `scripts/org/run-org-tests.sh barn-pa --release`** on a pushed commit (see "The org
   test gate") to deploy the packages into the org and run the Apex tests there.
3. **Check the shape it reports.** The run prints what shape the org actually is, read from
   the org itself, before it deploys anything. Confirm it says the shape you meant to create.
   Nothing else in this repository records which definition the org came from, so that line
   in the build log is the record.

Refreshing it monthly is the same command: re-run step 1 with `--replace`. Anything typed into the org by hand is lost at that
point, which is the discipline the package needs anyway: what matters belongs in this
repository.

### The other test orgs

Every scratch org is created from the Dev Hub named by `SF_TARGET_DEV_HUB` (or the default Dev
Hub). The test orgs the scripts know by alias are `barn-pa` (Person Accounts), `barn-sales`
(Sales Cloud), `barn-platform` (Platform-only) and `barn-npsp` (NPSP), each created for 30 days,
plus `barn-ns`, a namespaced (`barn`) Sales Cloud org for pre-packaging tests. Even a
Platform-only scratch org keeps the standard objects, so no org run proves Core
without them. The static checks and review do that.

The gate script works against any of them:
`scripts/org/run-org-tests.sh <alias>` posts the same `Org tests (local)` status.

A person-accounts org needs the System Administrator profile to hold a person account record type, or the
tests that create real person accounts fail with `PersonAccountTestShape.NO_PERSON_TYPE_FOR_USER`.
`create-scratch-org.sh` does this for the `person-accounts` and `nonprofit-cloud`
shapes; for an org created before that, run `scripts/org/grant-person-record-type.sh <alias>`
once.

When several people or agents share these orgs, take turns: one deploy or test run per org at
a time. A deploy from one branch while another branch's tests run leaves the org holding a
mix of the two.

### The org test gate

A pull request that changes deployable source cannot merge into `main` until its Apex tests
have passed in an org on its exact head commit. The `main` ruleset requires three checks:
`Static checks`, `DCO sign-off check`, and the commit status `Org tests (local)`.

**Testing is done in batches**, optimized to go faster wherever prudent:

1. **A feature pull request gets no org gate.** It runs `Static checks` and `DCO sign-off check`
   on GitHub, and its author runs Jest and the `scripts/ci` checks locally before pushing (see
   "Run the same checks locally, before you push"). No full or light org run is done for it.
2. **The integrator builds one integration batch.** Every ready feature branch is merged into one
   `landing/batch-N` branch. Conflicts are resolved once there.
3. **The incremental org gate runs on the batch head**, on `barn-sales` only, from a clean
   detached worktree under that org's lock (see "The incremental gate" below).
4. **Failures are fixed on the batch branch**, and the gate reruns on the new head.
5. **The batch pull request is squash-merged only after the gate passes.** The feature pull
   requests it carried are then closed as landed.

**Increments are tested fast; each version is tested end to end.** The incremental tests are
as fast as possible, with an end-to-end test of the entire new version once a significant
version's development is done and integrated. So there are two gates, and both post the one
status the ruleset requires, `Org tests (local)`, from your machine, not from a GitHub runner:

| | Incremental gate | Release gate |
| --- | --- | --- |
| When | Every integration batch | Once a significant version's development is done and integrated |
| Command | `scripts/org/run-org-tests.sh barn-sales` | `scripts/org/run-org-tests.sh <alias> --release`, on `barn-sales` and `barn-pa` in parallel |
| Deploy | Staged; packages unchanged since the last deploy to that org are skipped | Every package, every stage |
| Tests | The changed and affected test classes, plus the `critical=true` classes (`RunSpecifiedTests`, chosen by `select-org-tests.py`) | Every test class in the commit's source |
| Coverage floor | No | Yes |
| Status description | Starts "Incremental:" | Starts "Release:" |
| Time (estimate) | About 10 to 15 minutes for a large batch (273 classes, about 8 minutes of tests) | About 24 minutes (both orgs at once) |

**The incremental gate uses `barn-sales`** because it is the faster gate (about 18 minutes for a
full run against about 24 on a person-accounts org), its Sales Cloud contacts shape is the one most installs
have, and it has DLRS installed for coexistence. `barn-pa` (Person Accounts shape) is covered by
the release gate.

**Accepted risk of the incremental gate.** The selection follows direct mentions of a
changed class or changed metadata and the `testFor` annotations only. It can miss a test that
reaches the changed code or metadata indirectly (a flow that fires on a standard object, a
field read only through describe), and it selects nothing for a changed label, layout or help
text. The `testFor` and `critical`
annotations (see "Relevant tests" below) narrow the gap; the release gate closes it before a
version ships.

**Both gates probe the Error Log after the deploy.** `scripts/org/probe-error-log.sh` publishes one
Info entry through `ErrorLogger`, waits up to two minutes for its `Error_Log__c` row and deletes it.
No row fails the gate before any test runs: Apex tests cannot see a platform event subscription
that stopped delivering, and a deploy can leave `ErrorLogEventTrigger` Running but
silent, so every entry is lost. The fix is to restart the
subscription (Setup, Platform Events, Error Log Event, Suspend then Resume, or deploy the trigger
Inactive and then Active); redeploying it unchanged, or even with a changed body, does not.

### The incremental gate

```
scripts/org/run-org-tests.sh barn-sales
```

It deploys the commit you have checked out with `scripts/org/deploy-packages.sh` (skipping the
packages that have not changed since the last deploy to that org, see "Skipping unchanged
packages" below), then runs `sf apex run test --test-level RunSpecifiedTests` over the test
classes `scripts/org/select-org-tests.py` picks for the Apex changed since the merge base with
`origin/main` (`RELEVANT_BASE` to change it; on an integration batch that is every change it
carries):

- every test class changed in that range;
- every test class whose `@IsTest(testFor=...)` names a changed class or trigger;
- every test class that mentions a changed class by name (comments ignored), which includes the
  users of a changed test utility such as `TestDataFactory`;
- every `critical=true` class, so a batch with no Apex change still runs the smoke tests;
- every test class that names changed metadata: a changed custom object, or
  anything under it, by its API name (on a standard object, the changed field's API name); a
  permission set, permission set group or custom permission by its name; a flow by its name
  and the custom object it starts on; a custom metadata record by its type (`Type__mdt`) and
  record name. A test utility that names the metadata (`TestUsers` names `BarnCRM_Admin`)
  counts as changed, so a change to an admin permission set selects every test that runs as
  that admin.

The vendored rollup engine's tests are never selected. No coverage is recorded and no floor is
checked. It posts `Org tests (local)` with a description such as "Incremental on barn-sales:
2984/2984 passed in 273 classes (no coverage floor)". Results go to `test-results/org-tests.json`,
as in the release gate, and a run that returns nothing is retried once the same way. Jest is not
part of the gate: the required `Static checks` job runs it on the same head. To see what a range
selects without an org: `python3 scripts/org/select-org-tests.py <base> [<head>]`.

**Why not `RunRelevantTests`.** The gate could deploy the changed Apex again with
the deploy-only `RunRelevantTests` level (Spring '26, beta) and let Salesforce choose the tests.
On a large batch that deploy carried 83 changed Apex files, about 60 of them test
classes, and ran only the 5 `critical=true` classes (153 tests): neither the test classes in the
payload nor the `testFor` annotations were honoured, and the gate passed without running the
changed tests. The choice is now made in the repository, where it can be read and tested
(`scripts/ci/tests/test_select_org_tests.py`), and the `testFor` annotations are still used.

`--full-deploy` deploys every package even when unchanged. There is no deploy-only mode for
screen-only changes: the incremental gate also runs the relevant Apex tests.

### The release gate (version end to end)

When a significant version's development is done and integrated:

1. **Run the release gate on every org shape in parallel:**

   ```
   scripts/org/release-gate.sh [--multi-currency <alias>]
   ```

   It first runs Code Analyzer over every package with the AppExchange selector and the Graph
   Engine (`sfge`, needs Java 11 or later), as the security review does, and stops on any High
   or Critical finding (`--analyzer-only` runs just that). Then it runs
   `run-org-tests.sh <alias> --release` on each org in `RELEASE_ORGS` (default `barn-sales`,
   `barn-pa`, `barn-platform` for Platform-only, `barn-npsp` for an NPSP-shaped org), each from
   its own detached worktree at HEAD under its own lock, with logs and results in
   `test-results/release-gate/`. `--multi-currency <alias>` adds a multi-currency org
   (`config/scratch-defs/multi-currency.json`), once per version. It never creates an org: an
   alias not authenticated on the machine stops it before any deploy, so until `barn-npsp`
   exists (it needs an NPSP org created, and `install-npsp.sh` needs verified package IDs) set
   `RELEASE_ORGS` to the orgs that do and name the missing shape in the release notes.
   Then run the OWASP ZAP baseline scan (passive only, Docker) on the test org's Site for the
   guest surfaces (Form Builder, Events public pages, Payments webhooks, Portal login):
   `scripts/org/zap-baseline.sh <site URL> [<form Id>] [<event Id>]`. A FAIL stops the version;
   each WARN is reviewed by a maintainer.

2. **Re-validate and deploy to a clean Nonprofit Cloud trial org** (production edition; the
   gotchas are Public visibility for custom settings and metadata, and a destructive pre-step
   for components deleted since its last deploy).
3. **Re-validate and deploy to a real-org sandbox.** Check-only first, and each deploy there
   needs the maintainer's approval.
4. **QA and UX testing** of the version.

`--release` is a flag on purpose, so nobody runs the long gate for an increment by accident.
Because both orgs post the same `Org tests (local)` context on the same commit, a passing run
never replaces a failure that the other org posted there: it prints "Held" and posts nothing, so
the failure stays visible until it is fixed (a new head) or that org's gate is rerun.

The release run always deploys every package (it implies `--full-deploy`), runs every
Apex test class in that commit's source (assigning no permission set to you first: see "Tests
run as a user they create" below), and
posts `Org tests (local)` on that commit: success only when every test passed and coverage is
over the floor, failure otherwise. Its description starts "Release:". It names the test classes rather than running
every test in the org, because the test org is shared: another branch's deploy can leave its
own test classes behind, and those would fail on code this commit does not contain. The
vendored rollup engine's own tests (531 methods, about 70 seconds) are left out: no BarnCRM
runtime path calls the engine, and they test the upstream
project. Its classes are still deployed.
The results are written to `test-results/org-tests.json`, which git ignores.

**Every release run checks code coverage.** The tests are enqueued with coverage on, so the org
records it, and the run is followed by polling its `AsyncApexJob` every `TEST_POLL_SECONDS`
(15) for up to `TEST_WAIT_MINUTES` (90). The results are then fetched without coverage, and
coverage is read separately from the org's per-class totals (`ApexCodeCoverageAggregate`
through the Tooling API, a few hundred rows). Only Apex in the commit's source counts: not test
classes, not the vendored engine, not whatever another branch left in the shared org. The run
fails, with every test passed, when:

- BarnCRM's total coverage is under `COVERAGE_TOTAL_FLOOR` (75%), or
- a class is under `COVERAGE_CLASS_FLOOR` (75%), unless it is listed in
  `scripts/org/coverage-floor-exceptions.txt`, in which case it may not fall below the figure
  recorded there. That list holds the classes that were under 75% when the floor came in
  (some had no coverage at all). Raise a figure when tests improve it, and remove the line
  once the class reaches 75%; the run says which ones have.

Per-class figures (covered lines, total lines, percent, floor, result) are written to
`test-results/coverage.tsv`, and the status description carries the total and the count of
classes under their floor, for example "Release: 2700/2700 passed on barn-pa, coverage 90%, 0
class(es) under floor". The org-wide figure (`ApexOrgWideCoverage`) is recorded in that file
for information only: it counts the vendored engine, whose tests the gate no longer runs, and
anything other branches left in the org, so it cannot judge one commit.

Four rules make the status worth trusting:

- **It belongs to one commit.** A new push has no status, so the pull request is blocked
  again until someone reruns the script. A pass on an earlier commit never carries over.
- **It refuses a dirty working tree.** The status is posted on `HEAD`, so the code tested
  has to be the code at `HEAD`. Commit or stash first.
- **It refuses an unpushed commit**, which GitHub could not attach a status to anyway. It
  checks before deploying, so you find out in a second rather than after the run.
- **A success never hides another org's failure.** Before posting success, the script reads the
  newest `Org tests (local)` status on the commit; if it is a failure or error whose description
  names a different org, it posts nothing and prints "Held". A failure always posts.

A pull request that changes nothing under `packages/`, `scripts/org/`, `config/`, or
`sfdx-project.json` (documentation, the workflow itself, a Dependabot bump of an action) has
nothing an org run could catch. The `Org tests not needed` job posts the status for it, so it
needs no org run. A pull request from a fork gets a read-only token and cannot post it that
way, so a maintainer runs the script for it, which is the right outcome for untested code from
outside anyway.

**Test classes run in parallel**, each in a transaction that rolls back, and each as a user it
creates for itself (see "Tests run as a user they create" below), not as the user who started
the run. That also keeps classes from colliding over what the platform keeps per user, which
makes tests fail now and then for no reason in their own code when every class runs as
the same person. Two such collisions exist: a permission set assignment to the running
user (one row per person and set, so a second insert is refused), and a saved file (it goes
into the user's private library, and a save is refused with `INVALID_CROSS_REFERENCE_KEY,
invalid cross reference id: []` while another transaction on that library rolls back). The
few tests marked `// runs-as: deploying user` still share the running user, so they must do
neither. The gate gives that user no BarnCRM permission set, so they must need none either: a
describe or field access check counts (a class that checks field access while parsing a
filter or an import row needs a `TestUsers` user). A test that saves
a receipt, letter or logo file runs as
`ReceiptTestDataFactory.issuer()`.

**A test run that returns no results is retried once.** When `sf apex run test` comes back
with no test results and its output names `UNKNOWN_EXCEPTION` or a platform or network error
(or is empty), the script waits `TEST_RETRY_WAIT_SECONDS` (300 by default) and runs the tests
once more. A run with any result, including real failures, is never retried. Deploy stages
that stall are resubmitted too: see "Stalled deploys" under "Deploys".

**Coverage is read separately because large runs overflow the sf CLI.** At about 2,200 tests
the Node process aborts with `JavaScript heap out of memory` when it reads results with the
per-test code coverage that `--code-coverage` pulls into the result: in a 2,805-test run,
coverage was 102 MB of the 313 MB result against 1.1 MB for the tests themselves. Fetching the
results without coverage and reading the per-class totals separately (above) removes that
payload, so the script does not need to raise the Node heap to 8 GB. If the CLI still
crashes, or returns empty or unreadable output, or the run
is still going after `TEST_WAIT_MINUTES`, the script prints "sf CLI crashed, rerun", exits 3,
does not retry, and posts no status.
When the org refuses the enqueue with `ALREADY_IN_PROCESS` ("Test already enqueued"), the
script says a test run is already in progress on that alias, to wait for it or abort it and
rerun, and exits 3 the same way. Rerun the gate.

**One test depends on Salesforce's own duplicate matching.**
`DuplicateServiceTest.theStandardRuleForPeopleFindsIdenticalTwinsOnce` asks the platform's
matching service about two identical contacts inserted in the same test. In a full parallel
run it has failed once with no pair found, and passed when its class was rerun alone. A
failure of that test alone, on a change that does not touch duplicates, is a reason to rerun
the gate, not to change the code.

**The org allows a fixed number of test classes per rolling 24 hours** (`DailyAsyncApexTests`
in `sf org list limits`). Several gate runs in a day can use it up, and then every run,
including the gate, fails at once with `UNKNOWN_EXCEPTION` before any test starts.
`--synchronous` runs of one class still work, one at a time for the whole org.

While you iterate, use `sf apex run test --class-names <Class> --target-org <alias>` for one
class, or the relevant-tests run above for a branch; the full run is the final run before
merge, not the inner loop.

**An org deployed by source is not an upgraded org until setup runs.** A source
deploy runs no install handler, and `run-org-tests.sh` passes `SOURCE_POST_INSTALL=0` on
purpose: the Apex tests assume an org that has never saved BarnCRM Settings, and a test org
marked as a new install has every feature off. So after a release gate, and before QA or UX
testing on the same org, run Core's setup once, then each module's setup that the org has
(`deploy-packages.sh` runs the same block when it is not told otherwise):

```
echo 'CorePostInstall.runAsSourceDeploy();' | sf apex run -o <alias>
for m in Rollups Giving Volunteers Programs LogicModels Funders Scholarships; do
  echo "new ${m}PostInstall().runSetup(UserInfo.getUserId());" | sf apex run -o <alias>
done
```

Until then shipped import template names keep their old casing, templates added by a later
version (Relationships, Affiliations) are missing, shipped templates keep the people mode they
were created with, so the upgrade scripts in the
Testing Guide (T-SET-22, T-IMP-22, T-IMP-01) cannot pass. The nightly run is scheduled by setup
only on a new install, or by adopting a schedule an earlier version had; an org with neither
shows **Schedule Nightly Jobs** on the Nightly Jobs panel (T-SET-25 steps 3 and 4), so step 1
of T-SET-25 needs an org that really was upgraded. The gate script does not run setup itself:
it marks the org as set up and changes org state (it renames templates and realigns their
people mode), which the next gate run's tests must not see. It is safe to run twice. Do the same
after deploying to any other org.

### Release destructive manifest

A source deploy adds and updates components but never deletes one. A class, label, field or
tab a release removes stays in every org that had it, keeps counting toward the org's Apex,
label and object limits, and can break a later compile (a long-lived test org can collect dozens of stale components).
So every release to a long-lived org (a test org, a sandbox, and every
organization's own org) carries a destructive manifest for what was removed since the version
that org has:

```
python3 scripts/org/build-destructive-manifest.py <org's version> <release> \
  --packages core,rollups --out release-<version>/destructive
```

- `<org's version>` and `<release>` are git refs (tags, branches or commits). `--packages` names
  the packages the org has. A component that moved to another package is not removed.
- Test orgs and long-lived orgs rarely sit on one version. Build the manifest from each version
  in use and keep the union of the members (a member an org never had is only a warning, which
  `--ignore-warnings` accepts).
- Before QA on an org, compare its `Setting_Definition__mdt` names with the repo's: a definition
  the repo lacks shows a setting that nothing reads. The
  Settings page already leaves out a definition whose field is missing.
- It writes `package.xml` (empty) and `destructiveChangesPost.xml`, and prints the count per
  type. A removed record type is printed instead (the Metadata API cannot delete one:
  deactivate and delete it in Setup), as is any removed file whose type the script does not
  map; either makes the exit status 1.
- Deploy it with the release: add `--post-destructive-changes <dir>/destructiveChangesPost.xml
  --ignore-warnings` to the release's `sf project deploy start` (the warnings are members an
  org never had).
- Deploy it first, on its own, when removed labels must free room before the release adds
  labels (the label limit is checked before the deletions run) or when a stale component would
  fail to compile against the release: `sf project deploy start --manifest <dir>/package.xml
  --post-destructive-changes <dir>/destructiveChangesPost.xml --ignore-warnings`. A removed
  class that an old class the release changes still calls cannot go first; it stays in the
  release deploy.
- Abort BarnCRM's scheduled jobs before a manifest deletes a schedulable class, and schedule
  them again after (`deploy-packages.sh` does this for its own deploys).
- Record the member count with the release.

**What a redeploy overwrites.** A source deploy replaces each shipped component whole, so an
administrator's edit to one is lost at the next release: an object's sharing setting (a change
to or from Private also starts a sharing recalculation), record pages, page layouts, list
views, permission sets and groups (record type access a set no longer names is removed),
picklist values on shipped fields, validation rules, labels, flow templates, and shipped
custom metadata records such as `Automation_Registry__mdt` and `Setting_Definition__mdt`.
Records, the settings saved in BarnCRM Settings, and components the organization made itself
are kept. The Admin Guide (Installing BarnCRM, Upgrading) tells administrators to clone a
shipped component rather than edit it.

### Package install and upgrade test

`scripts/org/package-upgrade-test.sh` installs real package versions into new scratch orgs,
one per org shape, and upgrades them: the test the source deploys above
cannot be. Package versions need the namespace, a Dev Hub and a steward entity first, and the
first run is a sandbox-only managed beta. Until the namespace is in
`sfdx-project.json` it exits 2 unless `--plan` is given.

**What one run does.** It reads the namespace, the packages and their dependency order from
`sfdx-project.json` (nothing is hard-coded), then:

1. Builds version N-1 from `--from` and version N from `--to`, each in a temporary detached
   worktree, with `sf package version create --code-coverage --installation-key-bypass
   --wait`, in dependency order. A file of existing `04t` ids (one `<package key> <04t>` per
   line, `#` comments allowed) skips the build for that side.
2. For each shape (`--shapes platform,sales,npsp,npc`, default all four, mapped to
   `config/scratch-defs/platform-only.json`, `sales-cloud.json`, `npsp.json` and
   `nonprofit-cloud.json`): creates a scratch org with `--no-namespace` (a subscriber org),
   installs NPSP for the `npsp` shape with `scripts/org/install-npsp.sh`, and installs N-1 in
   dependency order (`sf package install --wait --publish-wait --security-type AdminsOnly
   --no-prompt`).
3. Checks N-1 as the installing admin: the installed versions (`sf package installed list`),
   Org Checkup with no error finding (`health-check.apex`; Org Checkup is in Core, so it fails
   when Org Checkup did not run), and no Error Log
   row since the org was created.
4. Loads the sample data (`scripts/org/seed-sample-data.sh <alias> --namespace <ns>`) and
   records the counts of the records it writes (households and contacts, members,
   relationships, affiliations, gifts, allocations, funds, volunteer hours and jobs).
5. Upgrades every package to N in dependency order and checks again: versions are N, Health
   Check, Error Log, the counts unchanged, and the smoke assertions in
   `scripts/org/package-upgrade-test/smoke-<package>.apex` (a new person gets a named
   household; a gift moves Total Giving; approved volunteer hours post to the total), each run
   as the admin and rolled back with a savepoint.
6. With `--uninstall-check[=<key>]` (default `volunteers`; a module nothing chosen depends
   on): uninstalls it, checks it is gone, that none of its classes, objects or Core automation
   switches remain (`uninstall-check.apex`), and that Org Checkup and the
   Core smoke assertion still pass.
7. Deletes each org unless `--keep-orgs`, and writes the report.

After a failed step the rest of that shape is skipped and the next shape runs; the org is
still deleted.

**Managed or unlocked.** `--type` says how the packages are registered in the Dev Hub
(`sf package create` fixes that; the run checks it with `sf package list`). Default `managed`.

| | N-1 from a git ref | N-1 from a `04t` file | Post-install |
|---|---|---|---|
| `managed` | Refused: a managed beta cannot be upgraded (or installed in production). `--promote-from` promotes each N-1 version after it is built: **promotion is permanent and needs the maintainer's approval**, and N must then carry a higher major.minor.patch | The ids must be released (promoted) versions | Runs on its own: each package's `postInstallScript` |
| `unlocked` | Unpromoted versions install in scratch orgs | Any versions | A post-install script runs for managed packages only, so after every install and upgrade the script calls `<ns>.BarnInstallCheck.finishSetup('<Module>')` for each package as the admin itself (`setup-n1` and `setup-n` steps) |

`--plan` prints which path applies on its "N-1 path" line.

**Before it can run** (each is a MISSING line in the readiness list, which `--plan` prints and
a real run requires to be clean before it creates anything):

- The namespace registered and set in `sfdx-project.json`, at `--from` and `--to` too:
  build only from commits after it is set.
- A Dev Hub linked to that namespace, named with `--devhub` (the CLI default is never used),
  and every package created in it (`sf package create`) with its `0Ho` id in
  `packageAliases`.
- Each dependency with a `versionNumber` and each package's InstallHandler class named as its
  `postInstallScript`: both are in `sfdx-project.json` now and checked in CI (see "Creating
  package versions" below). For a managed upgrade, `ancestorVersion` (`"HIGHEST"`) or
  `ancestorId` on every package, which is added only after the first promoted version.
- The Apex the checks call from anonymous Apex is `global`: a subscriber org's anonymous Apex
  cannot see a package's `public` classes. The templates and `seed-sample-data.sh --namespace`
  call only Core's `BarnInstallCheck`: `runHealthCheck()` (a map of `findings`,
  `errors` and `errorFindings`), `loadSampleData()` and `finishSetup(packageKey)`, each
  delegating to the public service and allowed only to someone who may run setup. Its global
  signatures are permanent; keep it to these three. The readiness list fails only when a
  template names a class that is not in the source.
- **Confirmation before creating orgs.** A real run creates one org per shape and refuses
  without `--yes-create-orgs`, the record that you meant it. It prints the count first.
- **Limits.** One scratch org per shape counts against the Dev Hub's active and daily scratch
  org limits, and building from refs creates two versions per package (40 for all 20
  packages) against the daily package version limit. Check with `sf limits api display
  --target-org <devhub>` (`ActiveScratchOrgs`, `DailyScratchOrgs`, `Package2VersionCreates`),
  and narrow with `--packages` or `--shapes`. Builds with `--code-coverage` run every test and
  take long.
- The `npsp` shape needs verified NPSP ids in `scripts/org/install-npsp.sh`; the `npc` shape
  needs a Dev Hub entitled to Nonprofit Cloud (see [Scratch orgs](scratch-orgs.md)).

**Commands.**

```
# See what a run would do (no org, no Dev Hub, no files):
scripts/org/package-upgrade-test.sh --plan --from <ref> --to main --shapes platform,npc

# Managed, N-1 already released, N built from main, all four shapes:
scripts/org/package-upgrade-test.sh --devhub <devhub> --from released-n1.txt --to main \
  --yes-create-orgs --uninstall-check

# Unlocked, a few packages, one shape, keep the org for the manual checks (T-INST-05):
scripts/org/package-upgrade-test.sh --devhub <devhub> --type unlocked --from <ref> --to main \
  --packages giving,volunteers --shapes platform --keep-orgs --yes-create-orgs
```

`--packages` takes package keys (folder names under `packages/`) and adds what they need.

**Reading the report.** `--report <dir>` (default `test-results/package-upgrade/<run id>`,
ignored by git) gets `summary.md` and `summary.json`: one section per shape (plus `build`),
each step with PASS, FAIL or SKIP, its seconds and a detail (the `04t` id built, the
username created, the counts, or the first part of the error). `logs/<shape>-<step>.log` holds
the sf JSON of each step. Read the first FAIL in a shape: everything after it says SKIP.
Exit status 0 means every step passed, 1 means a step failed, 2 means it refused to start.
The script never prints an auth URL or token and never reads `sf org display --verbose`: from
`sf org create scratch --json` it keeps only the username.

**Checks by hand.** Install links, Module Manager's guided installs and the pages after an
upgrade are in the Testing Guide, [Installing](../testing-guide/installing.md), T-INST-05. The
plan mode itself is T-INST-04 and `scripts/ci/tests/test_package_upgrade_test.py`.

### Creating package versions

`create-versions.sh` (and the builds in `package-upgrade-test.sh`) run `sf package version
create` from a staged copy of the project with Apex indentation removed (see
the Apex budget note above), so a subscriber's org counts the stripped size. The repository is
not changed. `STRIP_APEX_INDENT=0` builds the source as written.

BarnCRM ships as 2GP managed packages under the namespace `barn`,
registered in a Partner Developer Edition org linked to the Dev Hub. Until
then `namespace` stays empty in `sfdx-project.json` and no package or version is created. The
rest of `sfdx-project.json` is ready, so setting the namespace and pasting the
package ids is all that is left:

- **Version numbers.** One number per package, and every package starts at `1.0.0.NEXT`
  (`versionName` `v1.0`) in `sfdx-project.json`. A package moves to its own number only once it
  ships a change the others do not. The public ledger is [Versions](../versions.md); the tagging
  and push rules are in "Tags, Version Ledger and Push Upgrades" below.
- **Dependencies** name `<that package's major.minor.patch>.LATEST`, so a build picks up the
  newest build of the package it needs. Raising a package's `versionNumber` means raising every
  pin on it; `check-namespace-readiness.py` fails until they match.
- **`postInstallScript`** names each package's InstallHandler class (`<Module>PostInstall`).
  The check fails when a package has an InstallHandler that is not named, or names a class that
  is not one.
- **`definitionFile`** gives every package's build org the Enterprise shape
  (`config/scratch-defs/sales-cloud.json`). In the default build org a dependency that runs a
  post-install script (Core) fails to install with "An unknown error occurred", so nothing that
  depends on it can be built. The staged copy carries the file.
- **`packageAliases`** is an empty placeholder. `sf package create` (once per
  package, in the Dev Hub) prints a `0Ho` id; paste it as `"<package name>": "0Ho..."`. It also
  rewrites `sfdx-project.json`, dropping every dependency, post-install script and version
  number: restore the file from git and paste only the ids. The ids
  are never invented: `create-versions.sh` refuses while one is missing and prints the
  `sf package create` command for it. Version aliases (`<name>@<version>-1`) are not kept here;
  the run writes the `04t` ids to a file instead.
- **`ancestorVersion`** is not set until the first version is promoted. From then on each
  package carries `"ancestorVersion": "HIGHEST"`, which a managed upgrade needs (the install and
  upgrade test checks it).
- **No component moves both ways between two installed packages in one version.** A subscriber
  upgrade cannot remove a component from one package while the other still holds it, so a
  two-way move deadlocks. Settle these before the first version: the classes Core hands to
  Admin and Data Management (`AutomationInventoryService`, `PicklistUsageService`) and Health
  Check (with `PersonLinkOrphanSelector`, `UserAccessSelector` and `healthCheckBadge`), which
  Admin and Data Management hands to Core. Once versions exist, a move goes one way per version.
- **Install tests run in an org without a namespace.** A scratch org created from a project
  whose `sfdx-project.json` names `barn` is a `barn` org and accepts what a subscriber org
  refuses. Create install test orgs from a checkout with the namespace empty and check
  `SELECT NamespacePrefix FROM Organization` returns null.
- **Packaged layouts never list the standard global actions** `LogACall`, `NewTask` or
  `NewEvent`: a subscriber org cannot resolve them and the install fails (Salesforce known
  issue). Add them after install from packaged Apex through the Metadata API instead.

**Less common metadata in 2GP managed packages.** The
Salesforce Metadata Coverage Report and the 2GP "Metadata Components and Attributes" page
refuse automated reads (HTTP 403), so every row below is **unverified** against the report and
rests on the packaging guide as last read by hand. Before the first `create-versions.sh` run,
open the Coverage Report for API 67.0 and tick each row; a type the report does not mark for
"Second-Generation Managed Packages" fails at version create, not at deploy.

| Type (shipped in) | Expected in 2GP managed | Notes to confirm |
|---|---|---|
| `Group` `Programs_Participants` (programs) | No (a version create refuses it: "These entities are not supported: [Group]") | Not shipped: `ProgramsSharing.applyPreset` creates the group from the install's job and the nightly Role Access Check; tests make their own (`ProgramsTestGroup`) |
| `Group` `Payments_Viewers` (payments) | No (as above) | Not shipped: `PaymentsSharing.repair` creates the group from the access sync at install and in the nightly Role Access Check; tests make their own (`PaymentsSharingTest`) |
| `PlatformEventSubscriberConfig` (core) | Yes | It names no running user (only the batch size), which is what lets it install |
| `Prompt` in-app guidance, 3 (core) | Yes | In-App Guidance prompts, not Prompt Builder templates; none of the GenAI types ship |
| `ExternalCredential` `Barn_Org_Connection` (core) | Yes | Principals and their credentials are set per org after install; check the principal-access permission set entries survive packaging |
| `CustomNotificationType`, 3 (two in core, one in scholarships) | Yes | |
| `ContentAsset`, 9 (8 packages) | Yes | Asset files; check the subscriber can still use them after an upgrade replaces the file |
| `GlobalValueSet` (projects) | Yes | Values added by a subscriber stay; values removed in an upgrade are not removed from the org |
| `ApexPage` `FormsPublic` (forms) | Yes | Its name gains the prefix (`barn__FormsPublic`): the admin guide's Site setup step must name the page as the org shows it |
| `RemoteSiteSetting`, 6 (addressverification, funders, payments) | Yes | Subscriber may deactivate; the callout then fails with the Error Log entry, not silently |
| `Queue` `Project_Requests` (projects) | No, like `Group` | Not shipped: the first install's job creates it (`ProjectRequestsQueue`); tests make their own (`ProjectsTestData.createRequestsQueue`) |

**The script.** `scripts/packaging/create-versions.sh` builds one version of each chosen package
in dependency order, read from `sfdx-project.json` through `package-upgrade-helper.py` (the
reader the install and upgrade test uses). It prints the Dev Hub's `Package2VersionCreates`
limit first, refuses (exit 2) while the namespace is empty, a `0Ho` id is missing or fewer
creates are left than it needs, and **never promotes**: promotion is permanent and the
maintainer's decision, one `sf package version promote` per version. It writes `<key> <04t id>` lines to
`test-results/package-versions/<run id>.txt`, the file `package-upgrade-test.sh --from/--to`
takes. A dependent build installs its dependencies in a temporary build org, and right after a
new dependency version is built that install sometimes fails with "An unknown error occurred";
the script retries that failure, and only that one, twice, five minutes apart. A run that still
stops resumes with `--start-at <key>`: the packages before it are not rebuilt, and the rest
depend on their newest builds.

```
# What would be built, in what order, with which commands (no org, no Dev Hub):
scripts/packaging/create-versions.sh --plan --devhub <devhub>

# Build Core and Giving (and Rollup Builder, which Giving needs):
scripts/packaging/create-versions.sh --devhub <devhub> --packages giving
```

`--no-code-coverage` skips the test run, but a version built that way can never be promoted.
`scripts/ci/tests/test_create_versions.py` runs the plan mode and the refusals.

### Tags, Version Ledger and Push Upgrades

**Tags.** Tag every published package version in git, on the commit it was built from, as
`<package-dir>-v<version>`, where `<package-dir>` is the folder under `packages/` and
`<version>` is the Salesforce version with its build number, for example `core-v1.0.0-1` or
`nonprofit-v1.0.0-3`. Push the tag with the branch. A version that is never published gets no
tag.

**Ledger.** Add a row to [Versions](../versions.md) in the same change that publishes a
version: package, version, kind (Beta or Released), date, and the install link once it exists.
Beta versions come before the first released version of a package.

**What may go in a push upgrade.** A push upgrade installs in a subscriber's org with no admin
present, so it carries only a patch version (the third number) that fixes a bug or a security
issue. It never adds or changes a feature. A version may be pushed only when it has:

- no new required field and no new validation rule on existing objects;
- no new permission requirement: no new custom permission that existing roles need, and no
  change to what a role can already do;
- no changed default setting, and no setting turned on or off (a new setting ships with the
  value that keeps today's behavior);
- a post-install script that is safe to run unattended and twice: it deletes nothing, changes no
  admin setting, and reports a problem to the Error Log instead of failing the install;
- no removed or renamed component that a subscriber's own customizations may use.

**Before pushing.**

1. Install the previous published version in a sandbox, add sample data, then upgrade it to the
   candidate with `scripts/org/package-upgrade-test.sh` (see "Package install and upgrade test").
2. Open the pages the fix touches, Org Checkup and the Error Log: nothing new.
3. Confirm the settings changed before the upgrade are unchanged after it.
4. Read the version's diff once against the list above.

**Announce first.** Tell subscribers what the patch changes, in plain words, at least seven days
before the push. A security fix may go sooner, with the announcement made at the same time. Put
the announcement in the [Version Notes](../version-notes.md) and in the [Versions](../versions.md) ledger.

### Global and namespace-accessible API

Once a managed version is promoted, a `global` signature can never be removed or changed, and
an `@NamespaceAccessible` one is what every other BarnCRM package compiles against: a module
installed at an older version breaks when Core drops one. So, from the first promoted version
on, the rule is **deprecate for one release, never remove**: mark the member `@Deprecated` (for `global`) or say so in its doc
comment, stop calling it, and keep it working. Keep the `global` surface small (today `BarnInstallCheck`,
the invocable actions, the REST resources, `InboundGift` and Rollup Builder's `RollupApi` and
`RollupInstantTrigger`).

`scripts/ci/check-api-surface.py` lists every `global` and `@NamespaceAccessible`
signature in packaged Apex in `scripts/ci/api-surface.txt`, one `<package>/<file> |
<signature>` line each (annotations, parameter names and bodies left out; a type is its
access, `virtual` or `abstract`, kind and name). It fails when a snapshot line no longer
matches the source (removed or changed), and when the source has a signature the snapshot
lacks. For an addition, run `python3 scripts/ci/check-api-surface.py --update` and commit the
snapshot with the change; it refuses while anything was removed. A removal the maintainer approves
before the first promoted version is made with `--reset`, which rewrites the snapshot from the
source, in the same pull request, so the reviewer sees each removed line. Integrators: after
merging branches that each added signatures, run `--update` once on the batch branch.

Add `@NamespaceAccessible` only where another package calls the member (adding is always
allowed later). `scripts/ci/check-unused-namespace-accessible.py` is the reverse check: it warns,
without failing, about each annotated class, member or constructor whose name appears nowhere in
another package (a module's `<module key>PostInstall` class, which `ModuleSetups` builds by
convention, and a class named in its own package's strings or custom metadata count as used).

### Tests survive an org's own customizations

BarnCRM installs as source with no namespace, so its tests are the org's local tests: they run
in a production install and in every later production deploy the organization makes, beside
the org's own validation rules, required fields, duplicate rules, flows and other packages'
triggers on Account and Contact. The shared test data
(`TestDataFactory` and the household, address and relationship factories built on it) handles
what a test can:

- **Duplicate rules:** `TestDataFactory.pastDuplicateRules(record)` saves past them.
- **Required fields:** the same call fills every custom field the org requires (not nillable,
  createable, no default) that the test left empty, with a plain sample value by type, through
  `TestDataFactory.fillOrgRequiredFields`. A value the test set is kept; standard fields and
  person account (`__pc`) fields are left to the test.
- **Access:** tests run as a user they create (below), so the org's profiles and permission
  sets do not decide the result.

**The rule:** a test class never inserts a bare `new Contact(...)` or `new Account(...)`. Build
the record through the factories (`HouseholdTestDataFactory.newContact`, `newHousehold`,
`RelationshipTestDataFactory`, `AddressTestDataFactory`, `AccountKindsTestData.organization`),
or wrap a record you build by hand, with the field values the test's assertions rely on, in
`TestDataFactory.person(new Contact(...))`, `TestDataFactory.organization(new Account(...))` or
`TestDataFactory.household(new Account(...))`. Each returns the same typed record, saved past
duplicate rules with the org's required fields filled. A bare `new Contact(Id = ...)` that
only updates a row is fine (it sets no required field).

`scripts/ci/check-test-data-factory.py` (part of `run-offline-checks.sh`) counts the bare
constructions in test classes, outside classes named `*TestData` or `*TestDataFactory`, and
fails when the count rises above its `BASELINE`. A construction that must stay raw (an
in-memory record never saved, a test of the factory, a test that must exercise a raw insert)
carries `// factory-ok: reason` on the line with `new Contact(` or `new Account(`; lower
`BASELINE` whenever the count falls (`--list` prints every counted line).

What no test can handle, so the install guide and pre-check report it instead: an active
validation rule (Apex cannot skip one), a required lookup field (no sample record to point
at), and an org's own record-triggered flow or trigger that fails.

### Tests run as a user they create

From API version 67.0 a query or DML statement with no access mode runs in user mode, and
that includes the plain `insert` and `[SELECT ...]` in a test class. A test that runs as
whoever deploys or runs it passes only where that person already holds the BarnCRM
permission sets. A check-only deploy to a real sandbox, as an administrator without them, fails
with errors such as "fields being inaccessible", "No such column", "Record Type ID: this ID value
isn't valid for the user" and "You need the Manage BarnCRM Settings permission". A subscriber
running the tests, or a different administrator, would see the same.

So every test is self-contained:

- Every `@IsTest` method and every `@TestSetup` method runs its body inside
  `System.runAs(TestUsers.admin())` in Core, and `System.runAs(TestUsers.adminWith('Giving_Admin'))`
  in Fundraising. `TestUsers` (Core, `@IsTest`, namespace accessible) creates a user
  on the test profile (`TestUsers.testProfileId()`, below) and assigns the packaged permission sets by their bare
  name, preferring the ones in this package's namespace. `withPermissionSets(names)` takes any
  other list. It keeps one user per list of sets per transaction, and finds the user a
  `@TestSetup` made again in every test method, so setup data and the test share an owner.
- Each test method is a transaction of its own, so a user made only inside test methods is
  inserted again, with its permission set assignments, in every one (about 330 ms each). A class whose test methods use
  a `TestUsers` user in more than one method creates it once in a `@TestSetup`; when there
  is no other setup, that is a method whose body is just the call, such as
  `TestUsers.admin();`, and it needs no `runAs`.
- A Core test whose code calls into whichever modules are installed (the sample data loader
  counts and removes each module's records) runs as `TestUsers.adminWithInstalledModules()`:
  BarnCRM Admin plus the admin permission set of each module the org has, and `admin()` in
  an org with Core alone.
- The test profile holds no BarnCRM permission: Minimum Access - Salesforce, or
  where profile names are translated or renamed the first Salesforce licence profile (a
  Salesforce Platform one in a Platform-only org) without Modify All Data or View Setup that
  reads no account or contact. An org that installed the managed packages "for admins
  only" gives the System Administrator profile every BarnCRM custom permission, so a user on
  the running user's profile could not prove a permission's absence there. A test that has
  something to prove about least privilege still builds its own user with
  `TestDataFactory.createUser` on the Standard User profile, inside the outer `runAs`.
- A packaged permission set loses its standard object permissions, standard field permissions
  and user permissions (Account, Contact, DuplicateRecordSet, View Setup, Assign Permission
  Sets, Run Reports), with no warning, and cannot be changed in the org that installed it. The
  source sets keep those entries for a source install. `TestStandardAccess` (generated, test
  only) mirrors them per set, and every `TestUsers` builder gives its user the entries of the
  sets it assigns from a permission set built in the test, once per distinct list per
  transaction. `TestUsers.grantStandardAccess(user, sets)` and `grantRoleStandardAccess(user,
  role)` do the same for a user assigned sets or a role by hand; `grantAccess(user, entries)`
  gives access no set declares (Case for the gift mirror tests, Customize Application for setup);
  `withCopyWithoutFields(name, set, fields)` gives a test-made copy of a set without some fields,
  for a test about missing field access, since a packaged set cannot be edited.
  `scripts/ci/check-test-standard-access.py` fails the build when the mirror and the
  permission set XML differ; `--print` writes the class to copy in.
- Test data the user's own access does not cover (tasks, files, users and assignments) is
  written `as system`, and a test reads it back `WITH SYSTEM_MODE`, unless the access is what
  the test proves.
- Minimum Access grants no standard field, and a real org's System Administrator profile may
  hide some (a sandbox of a production org had no field access to `Account.AnnualRevenue`,
  `Contact.Description` or `Contact.AssistantName`). So `TestUsers` also builds a permission
  set in the test, once per transaction, granting Read, and Edit where the field allows it, on
  every permissionable standard field of accounts and contacts (`STANDARD_FIELD_OBJECTS`), and
  assigns it to `admin()`, `adminWith`, `withPermissionSets` and `onRunningProfileWith` users
  and to `TestDataFactory.createUser` users. The `standardUser*` helpers, `minimumAccessUserWith`
  and `peopleReaderWith` never get it, because their tests prove least privilege.
- `onRunningProfileWith` keeps the running user's profile, for the few tests that need the
  org's own standard access (the Opportunity and Campaign mirror); it is never used for a test
  about a missing BarnCRM permission.
- No user is given the Household record type, and a plain `insert` under
  `System.runAs` checks the running user's record types, so it refuses a household with
  "Record Type ID: this ID value isn't valid for the user". Test data inserts households with
  `Database.insert(household, AccessLevel.SYSTEM_MODE)`; a test of what a person may create
  uses `HouseholdTestDataFactory.insertHouseholds` (BarnCRM's own `HouseholdWriter` path).
- Users and permission set assignments are setup objects. `TestUsers` writes them in a
  context of their own; a test that creates more people does the same with a nested
  `System.runAs(new User(Id = UserInfo.getUserId()))`.
- A test that touches no data and no permission dependent code (a parser, an in-memory
  calculation) may run as the deploying user, and says so with
  `// runs-as: deploying user (reason)` above the class, or inside one method.
  `scripts/ci/check-tests-run-as.py` fails the build on any other test method without
  `System.runAs`.

The gate is the proof that a branch is self-contained: it assigns no permission set, so it
runs the tests as whoever starts it, and that user should hold none of the BarnCRM or BarnCRM
Nonprofit permission sets. If you hold them in your
own org, remove them (or run as a user who lacks them), so the run shows what a subscriber's
administrator would see.

### Relevant tests

The incremental gate selects tests with `scripts/org/select-org-tests.py` (see "The incremental
gate" above). A name match finds the tests that call a changed class directly, but not a test
that reaches it through a trigger, the automation registry or `Type.forName`. Two class-level
`@IsTest` parameters (API 66.0, introduced for Salesforce's `RunRelevantTests` level, which the
gate no longer uses) close that gap, and every test class carries one:

- `@IsTest(testFor='ApexClass:HouseholdService, ApexClass:HouseholdMergeService')` runs the
  class whenever one of the named classes (or `ApexTrigger:Name`) changed. It adds to what the
  name match selects; it never narrows it. Name the classes the test exercises, not
  every class it touches on the way.
- `@IsTest(critical=true)` runs the class on every incremental gate, whatever changed.
  Five classes carry it, one smoke test for each core path: `SettingsControllerTest` (settings
  console save), `HouseholdServiceTest` (a new person gets a household), `GiftRealTimeRollupTest`
  (a saved gift moves its totals), `ImportProcessorBatchTest` (an import commit) and
  `FindControllerTest` (Record Finder and export). Together they take about 110 seconds of the full run's
  35 minutes. Add another only for a path that has to be proven on every change, since each one
  runs every time.

A test class with neither, because no Apex change should select it (a test of validation rules
or of a test utility), is listed in `scripts/ci/test-relevance-cross-cutting.txt` with its reason.
`scripts/ci/check-test-relevance.py` holds every new test class to this, and
fails when a `testFor` names a class or trigger that is not in `packages/`, so a rename cannot
leave a test pointing at nothing. Test utilities with no test method (`TestDataFactory`,
`TestUsers`) are skipped. The vendored rollup engine is outside the check.

### Deploys

Every org run (`scripts/org/run-org-tests.sh`) starts by printing how many days the org has
left and which shape it actually is (`scripts/org/report-org-shape.sh`, which asks the org for
the same five facts `OrgShapeDetector` reads, through the Tooling API so it works before the
packages deploy), then deploys the packages with `scripts/org/deploy-packages.sh`.

**What the org reports** when it is created as the setup steps above recommend: Enterprise
Edition, Person Accounts yes, Sales Cloud yes, NPSP no, Nonprofit Cloud no. So it is the
`person-accounts.json` shape, the closest an ordinary Dev Hub gets to the Agentforce Nonprofit
orgs customers run.

That is the good news and the caveat in one line. **The Platform-only shape is never
exercised by a person-accounts org**, and running on a Platform-only org is a requirement
rather than a preference. A person-accounts org has Sales Cloud and Person Accounts, so a Core
component that accidentally depends on either would deploy there and pass there, and fail at
the first customer who has neither. `scripts/ci/check-standard-objects.sh` is the only thing
standing between the package and that mistake, and it is a grep. Treat every green org test as
evidence about the shape of the org it ran in and no other.

The deploy goes in stages through `scripts/org/deploy-packages.sh`: Core (one stage per object under `packages/core/main/default/objects`, then
custom metadata, then labels, then static resources with custom permissions, then Apex, then
flows, then everything that wires the two together: permission sets and groups, layouts, flexipages,
applications, tabs, quick actions, Lightning components), then the modules, Rollup Builder and BarnCRM Nonprofit first (all left out by `--core-only`). A failed stage asks the
org for the component level report, by job id, in human form and then as JSON. Once Core's last
stage is in, the script runs `CorePostInstall.runAsSourceDeploy()` as anonymous Apex: the steps
Core's install handler runs, which a deployment never triggers (the automation hold on a fresh org,
the Automation switches, the import templates, the detected household membership, the account tab
sync, and the BarnCRM Admin permission set for the person deploying). It is safe on an
org that already has BarnCRM: an org with saved BarnCRM Settings or a household is treated as an
upgrade, so no setting or feature an administrator chose changes, and a second run
changes nothing. `run-org-tests.sh` sets `SOURCE_POST_INSTALL=0` to skip it, because the Apex
tests assume an org that has never saved BarnCRM Settings. After the last
stage the script runs
`RollupService.ensureDefaults()` as anonymous Apex, because a source deployment runs no
post-install script and would otherwise leave the org without the rollup definitions a real
install creates. It then runs `TabAccessService.requestSync()` the same way, so the
account tab the **Account tabs** setting chooses reaches role holders without waiting for the
nightly Role Access Check. Unless `--core-only` is given (and `SOURCE_POST_INSTALL` is not 0, which the test gate sets, because the Apex tests assume an org with no funds) it also runs each deployed module's `runSetup` (`RollupsPostInstall`, `GivingPostInstall`, `VolunteersPostInstall`, `MirrorPostInstall`), exactly the steps its install runs (Giving's among them create the starting General Fund when the org has no fund and no default fund set), each recording the module in the setup marker `Modules_Setup_Run__c` so Org Checkup offers no Finish Setup there. Unless `--core-only` is given it then queues `ModuleAccessSyncs.requestAll()`,
which gives every module's permission sets to the BarnCRM roles its catalog row names. Before the first stage the script fails if a folder under
`packages/core/main/default` is named by no stage, so a folder cannot be left out silently
(a stage list that omitted `flows` once left Core's flows undeployed).

That is not tidiness. A single request carrying every one of Core's components (982 at the
time this was tried) came back with `UNKNOWN_EXCEPTION`, zero components deployed, zero
component errors, and a Salesforce ErrorId. A failure with nothing attached to it tells you
nothing about which of 982 things caused it. In stages, the same failure names a stage. The order also
matches how the packages depend on each other: Fundraising depends on Core.

An `UNKNOWN_EXCEPTION` with zero component errors is a Salesforce side failure rather than
something wrong with a component. Quote the ErrorId to Salesforce support.

**Stalled deploys.** On a busy or degraded org, one stage per run (a different one each time)
can leave its DeployRequest in Status Pending with a null StartDate. A blocking `--wait 30`
then times out (`ClientTimeoutError`) and fails the gate; the org may also report "Too many
concurrent Apex compilations during resource mitigation". `sf project deploy cancel` reports
Canceled, but the tooling DeployRequest stays Pending. Resubmitting the same stage deploys
normally. So each stage is submitted with `--async` and followed with
`sf project deploy report` every `POLL_SECONDS` (5): a job still Pending with no start after `STALL_SECONDS` (300) is logged
as `STALLED DEPLOY`, cancelled (best effort) and resubmitted once. A second stall fails the
stage, naming both job ids. A job that has started is not a stall and keeps the 30 minute
limit (`DEPLOY_WAIT_MINUTES`). Component errors are reported as they are. The script
prints how many stalls it recovered before "Every stage deployed".

Two client side faults are handled too. A single report call can hang for minutes while its
deploy finished in seconds, so every report call is
abandoned after `REPORT_TIMEOUT_SECONDS` (60). A stage can fail on `Error (10): fetch
failed` while the org reports that deploy Succeeded, so a transient client error (fetch
failed, `ECONNRESET`, `ETIMEDOUT`, socket hang up, a 5xx) on a submit or a report is retried
after a short backoff and never taken as a result. After a submit error, the newest
DeployRequest created in the last minute is followed if there is one (the org lock means it
is ours), so a stage is never deployed twice; otherwise the stage is resubmitted, up to three
submits. Twenty unreadable reports in a row (`REPORT_FAILURE_LIMIT`) fail the stage.

**Resolved 2026-09-22: the cause was in our files, not the platform.** Custom metadata
records that wrote `xsi:type="xsd:string"` (and `xsd:boolean`, `xsd:double`) without
declaring the `xsd` prefix on the root element made the metadata API reject the record while
parsing, before any component is examined, and report `UNKNOWN_EXCEPTION` with zero
component errors. Deploying each custom metadata type on its own with the prefix declared
got past "Preparing" and reported ordinary component errors instead: labels over the 40
character limit, a label given as an attribute, and custom labels whose short descriptions ran
past 80 characters. `check-custom-metadata.py` and `check-labels.py` now fail on each
of these before a deploy is attempted. The lesson: a failure with no component errors
can still be a defect in a component, when the defect stops the file being read at all, so
look for a malformed file before suspecting request size or the platform.

**Why Core is several stages, and why objects can deploy one at a time.** An opaque `UNKNOWN_EXCEPTION` with zero components
and zero component errors does not retry away, and splitting a stage into same-size halves
only repeats the result. Deploying each object as its own stage names the object at fault:
one object's own real component errors (an invalid `length` on a `TextArea` field, and that
same field listed in a compact layout, which no text area field may be) were what the opaque
failure had been hiding. File counts also mislead: `labels/CustomLabels.labels-meta.xml` is
one file holding hundreds of individual label components, each its own component for deploy
purposes, so the config directories (custom metadata, labels, static resources, custom
permissions) are separate stages. Every `deploy_stage` call can also pause
(`STAGE_PAUSE_SECONDS`) after a successful deploy before the next stage starts, in case an
org's deploy engine needs a moment to accept the next request; the pause is off by default:
see "Faster deploys" below. `scripts/org/deploy-packages.sh` prints only the component
failures on a failed stage, and points at the resolution above.

**If a stage fails again, keep the pattern rather than guessing at a safe size.** Read
`scripts/org/deploy-packages.sh`'s own header, which is updated at each split with what the
run actually showed, split whichever stage actually failed the same way (narrower, on what
that stage carried, not a round number picked in advance, and never just another same-size,
same-content split of a stage that has already failed that way more than once), and update
both this section and that header with the new count before pushing. Guessing a threshold and
pre-splitting everything to be safe is not the goal: each split should answer a question the
previous failure actually raised.

**Faster deploys: the fast settings are the defaults.** The stages cost about 36 requests,
each followed by a 15 second pause: about 9 minutes of sleep per run before any submit or poll
time. Both faults that drove the splitting were traced to real defects (the Account to
`Import_Batch__c` order, now computed, and the unparseable custom metadata described above),
so neither the pause nor the per-object split is needed by default. The full gate with both
dropped takes about 12 minutes end to end, clean, so both are the defaults:

- `STAGE_PAUSE_SECONDS` defaults to 0: no pause between stages. Set it (for example to 15) to
  bring the pause back.
- `DATA_MODEL_STAGES` defaults to `combined`: every Core object in one request. If that request
  fails with component errors, the run stops as usual. If it fails with none (the opaque
  `UNKNOWN_EXCEPTION`), the script falls back to one object per stage in the same run.
  `DATA_MODEL_STAGES=per-object` always deploys one object per stage.
- `POLL_SECONDS` defaults to 5. At 15, a stage of a handful of
  components finished in a few seconds but was not seen as done until the first report, so
  each of the twelve stages cost at least about 17 seconds.
- `DEPLOY_SHOW_COMPONENTS` defaults to 0: a stage that succeeded is no longer followed by a
  second report call listing every deployed component (one more CLI round trip per stage and
  about 1 MB of log per run). Set it to 1 to bring the list back. A failed stage still prints
  its full report and its component failures.

- `CONFIG_STAGES` defaults to `combined`: Core's custom metadata,
  labels, static resources, custom permissions and notification types in one request, falling
  back to the three old stages only when it fails with no component error. `separate` always
  uses the three stages.
- `MODULE_STAGES` defaults to `combined`: Rollup Builder, BarnCRM Nonprofit and the other
  modules in one request, falling back to one module per stage, in dependency
  order, only when it fails with no component error. `separate` always deploys one per stage.

If the opaque fault comes back, run with `STAGE_PAUSE_SECONDS=15 DATA_MODEL_STAGES=per-object
CONFIG_STAGES=separate MODULE_STAGES=separate` and record in this section and the script header
what the run showed.

**Skipping unchanged packages.** A package whose source is identical to what the last successful
`deploy-packages.sh` run put in the same org is not deployed again. Its Apex still deploys
(`DEPLOY_APEX_ALWAYS=1`, the default), because the release gate's coverage check relies on the
deploy recompiling every class; the incremental gate checks no coverage and passes 0.

- **Where the record lives:** one JSON file per org, named by the org id, in
  `~/.local/state/barncrm/deploy-state/<org id>.json` (`DEPLOY_STATE_DIR` to change it). It is
  outside every repository and worktree, so every gate worktree on the machine shares it and a
  fresh worktree does not lose it. It holds the org id, the git tree id of each deployed
  package, a fingerprint of `sfdx-project.json`, `.forceignore` and `scripts/org`, and the id of
  the org's newest `DeployRequest` when the run finished.
- **Any doubt means a full deploy:** no record, an unreadable one, or one for another org id; a
  changed fingerprint; a `DeployRequest` in the org newer than the recorded one (anyone deployed
  anything since, from any machine or branch); uncommitted or untracked files under `packages/`
  or the deploy inputs; or `--full` (`DEPLOY_FULL=1`; `run-org-tests.sh --full-deploy`).
- **The record is deleted before the first stage** and written only after every stage deployed,
  so a run that fails partway leaves none. The incremental gate deploys nothing after the staged
  deploy (its tests run with `sf apex run test`), so the record the staged deploy wrote stands.
  `deploy-packages.sh <alias> --adopt <deploy id>` keeps a record valid after a deploy that
  resends Apex already in the org from the same commit, and only when nothing else deployed in
  between; no gate calls it now.
- **Not detected:** a change made by hand in Setup to packaged metadata. After one, run with
  `--full-deploy`, or delete the record.

`scripts/ci/tests/test_deploy_skip_unchanged.py` (run by `Static checks`) drives these rules
with a fake `sf`.

Only one deploy should run in an org at a time, because there is one org rather than one per
run. Cancelling a deploy partway through leaves the org holding half a package, and unlike a
scratch org that is thrown away, that state persists into the next run. The gate script takes
a lock per org for this reason, so a second run waits instead of overlapping.

### `org-tests-not-needed`

Runs on pull requests only. The `main` ruleset requires the `Org tests (local)` status on every
pull request, and `scripts/org/run-org-tests.sh` is what posts it. When a pull request changes
nothing under `packages/`, `scripts/org/`, `config/` or `sfdx-project.json`, this job posts the
status as a success. A pull request that does change deployable source gets nothing from this
job and stays blocked until someone runs the org tests on its head commit.

### `dco`

Checks that every commit being merged (or every pushed commit, on a push to `main`) has
a `Signed-off-by:` trailer. Merge commits are exempt. See "Signing off commits" below.

## Offline Apex checking

`scripts/ci/check-apex-offline.sh` gives feature agents compile-level feedback on Apex
without needing a scratch org or Dev Hub. It is not yet wired into `.github/workflows/ci.yml`.

It runs `CheckForIssues` from `apex-ls` (the nawforce/apex-dev-tools Apex language
server, `io.github.apex-dev-tools:apex-ls` on Maven Central) against the whole
`packages/` tree, using the repo's root `sfdx-project.json`. On first run it resolves the
jar and its dependencies from Maven Central via Maven and caches them under `.tools/`
(gitignored); later runs reuse the cache and need no network access. Requires Java 21+
and, for the first run only, Maven, both already present in the standard dev and CI
environment.

Run it from anywhere in the repo:

```
scripts/ci/check-apex-offline.sh
```

It exits non-zero if any errors are found, and prints each error with file, line, and
column. What it catches:

- Syntax errors.
- Type errors (incompatible assignment, incompatible return type, wrong argument types,
  and similar).
- References to unknown classes, methods, and variables.

What it does not catch:

- Unknown fields in SOQL queries (for example `[SELECT Missing__c FROM Thing__c]` where
  `Missing__c` does not exist passes with no error). `scripts/ci/check-field-references.py`
  covers this for BarnCRM's own objects (`static` job, check 6); fields on other objects
  still need a clean org, since the dev gate orgs keep removed fields.
- Anything that is only enforced at runtime (CRUD/FLS, governor limits, trigger order of
  execution, and so on).

## Detection-only exemptions

`scripts/ci/check-standard-objects.sh` fails the build when Core, Fundraising, Volunteers,
Programs, or Grants names a standard object the Platform-license floor does not have
(Opportunity, Campaign, Lead, Case), a Person Account field, or an Industries object.

Detecting that one of those exists is not the same as depending on it. Core has to tell an
administrator what is installed in their org: that is the Org Checkup,
and it is how household membership is proposed. Detection is done
with `Schema.getGlobalDescribe()` and field maps, against names held in String constants,
so nothing is bound at compile time and Core still deploys on an org where those objects
are absent. The grep cannot tell the difference, so it is told explicitly.

An Apex line (`*.cls` or `*.trigger`) carrying the comment

```
// detection-only: <reason>
```

is exempt from the check. Rules:

- The marker works only in Apex, and only on the line it is written on.
- Use it on constant declarations. A constant is inert; an expression is not.
- The reason is written for a reviewer, not for the script. Say what the constant detects
  and what reads it.
- Every exempted line is printed on every run, under the heading "Detection-only
  exemptions", whether the check passes or fails. The list is meant to be read: if it grows,
  something is wrong.
- The marker does not make a compile-time reference legal. `Opportunity.Name` with the
  marker appended still stops Core deploying on a Platform-only org, and no CI check will
  catch it before an org run does.

The marker appears on four constant declarations in `OrgShapeDetector` (the NPSP
namespace prefix, the Person Account indicator field, the Industries gift object, and the
standard Sales Cloud object) and nowhere else. Three of the four are printed as exemptions:
the NPSP prefix is not a name the grep looks for, and carries the marker only so that the
four detection constants read alike.

### Import template column headings

A shipped import template (`customMetadata/Import_Template_Default.*.md-meta.xml`) is exempt
as a whole file, and only that custom metadata type is. Its mapping document names the columns
of a file exported from another system, and a Data Loader export of NPSP or Nonprofit Cloud
heads its columns with that system's field paths, for example
`GiftTransaction.OriginalAmount` or `npe01__Opportunity__r.Campaign.Name`. The importer
compares those words with a file's header row as text; nothing resolves them against the
org's schema, so they bind nothing and cannot refuse a deployment. The script prints each such
file under "Import template column headings, not references" on every run. Test classes get
no such exemption: a test of a migration template reads the headings from the shipped
mapping rather than spelling them out.

The exemption is decided on the file's path, never on a line's content, so an Apex comment that
names such a path is still checked. It covers whole files, which is safe only while the type
has no MetadataRelationship field: a value in such a field is resolved against the org at
deploy time, so if the type ever gains one, revisit the exemption.

`check-namespace.sh` treats the same files the same way in its prefixed-component check,
because an NPSP export heads its columns with NPSP's own prefixed names (`npe01__`, `npsp__`).
It lists them and does not fail on them. Its pattern is anchored to the path part of each
`grep -rn` line, so a line in any other file that names such a path is still checked. Its
literal `barncrm__` check still covers them.

## Forks and Credentials

The workflow uses no repository secret and no org credential, so a fork can open a pull
request and get the same `Static checks` and `DCO sign-off check` as anyone else. Only the
`Org tests (local)` status needs someone to run the gate script on the pull request's head
commit with their own Dev Hub and org (see "Connecting a Dev Hub").

## Pinned Actions and Vendored Code

Every third-party action in `.github/workflows/` is pinned to a full commit SHA with the release tag in a trailing comment. Dependabot (`github-actions`, weekly) opens the pull requests that move the pins. Review the diff of each bump rather than merging it blind.

The one vendored third-party script, the QR code library (`BarnQrCode.js`, listed in `NOTICE`), is reviewed once a year for a newer release and known issues. The `retire-js` scan stays in the second Code Analyzer run (see "Severity threshold policy").

## Reading Code Analyzer results

Every `static` run uploads a `code-analyzer-results` artifact containing:

- `code-analyzer-results.html`: a readable report, open it in a browser.
- `code-analyzer-results.json`: the same findings in machine-readable form.
- `code-analyzer-appexchange.html` and `.json`: the AppExchange and Security rules run.

Download the artifact from the workflow run's Summary page under **Artifacts**. Each
finding lists a severity (1 Critical through 5 Info), the rule, the file and line, and a
description.

### Severity threshold policy

The `static` job runs both Code Analyzer runs with `--severity-threshold 2`, meaning either
(and the job) fails if any finding is severity 1 (Critical) or 2 (High). Lower-severity
findings are reported but do not fail the build. The policy is zero high or critical
findings on every pull request; do not raise the threshold to make a build pass, fix the
finding or, if it is a false positive, suppress that specific rule with a documented
reason.

## Signing off commits (DCO)

BarnCRM uses the Developer Certificate of Origin instead of a CLA. Every commit must
carry a `Signed-off-by:` trailer with your name and email, certifying you have the right
to submit the change under the project's license.

Sign off a single commit:

```
git commit -s -m "Your commit message"
```

Sign off every commit on an existing branch that is missing the trailer:

```
git rebase --signoff main
git push --force-with-lease
```

Git has no built-in setting that adds the trailer to every `git commit` automatically,
but you can get the same effect with a local alias so you never have to remember the
flag:

```
git config --global alias.ci "commit -s"
```

Then use `git ci` instead of `git commit`. If you prefer, a `prepare-commit-msg` hook
that appends the trailer works too; either is fine as long as every commit ends up
signed off before it reaches CI.

The `dco` CI job checks every commit in a pull request (or every pushed commit, on a
push to `main`) for the trailer and fails with a list of offending commits and a fix
hint if any are missing.

Merge commits are the one exception: the job passes `--no-merges`, so a commit that git
wrote to join two branches is not checked. A merge commit carries no authored content,
so there is nothing for anybody to certify the origin of; the certification belongs on
the commits the merge brings in, and every one of those is still checked. The Developer
Certificate of Origin's own tooling makes the same exemption. Signing a merge anyway,
with `git merge --signoff`, is harmless and costs nothing, so integrators who want an
unbroken chain of trailers can keep doing it.

## Working Notes for Contributors

- **Test orgs:** `barn-pa`, `barn-sales`, `barn-platform` and `barn-npsp` are the maintainer's
  test orgs on the maintainer's Dev Hub. A contributor who cannot reach
  them needs their own Dev Hub and org, as described earlier on this page. Scratch orgs
  expire, and recreating one from its definition is routine.
- **Never tested in an org:** Core installed without Fundraising (every gate run deploys all the
  packages) and the Platform-only shape. Even a Platform-only scratch org keeps the standard
  objects, so only the static checks (`check-standard-objects.sh`) and review cover it.
- **The gate:** run it from a clean, detached worktree at the pushed head. The script checks
  for a clean tree only when it starts.
- **Staging:** stage by explicit path. A synced checkout can create untracked copies named
  like `file 2.md`.

## Scratch org snapshots

Snapshots shorten recreating a test org from a full deploy (many minutes, and the stalled deploys
described above) to creating an org from saved state. They are a local convenience: nothing in
continuous integration creates or uses one.

**Dev Hub requirements.** The Dev Hub must have Scratch Org Snapshots turned on (Setup, Dev Hub,
enable scratch org snapshots; the orchestrator confirms the exact label). Snapshot count and the
snapshot's own lifetime are limited and set by Salesforce; check the current values with
`sf org list snapshot` and Salesforce's scratch org snapshot documentation before relying on a
snapshot older than a few weeks. The source org must be an active scratch org of that Dev Hub.
A snapshot cannot be created from an org that is not a scratch org.

**Commands.**

```bash
scripts/org/create-snapshot.sh barn-pa BarnPA              # snapshot an existing org (refreshes if BarnPA exists)
scripts/org/create-org-from-snapshot.sh person-accounts barn-pa --days 7 --replace
scripts/org/create-org-from-snapshot.sh platform-only barn-platform --days 7
sf org list snapshot                                      # status and names
```

**Recreating a test org.** Recreating a test org (`barn-pa`, `barn-sales`, `barn-platform`,
`barn-npsp`) when it expires is routine.

**When to refresh.** After any change under `packages/` that the next test run needs (a snapshot
does not track the repository), after the Dev Hub or the Salesforce release changes the shape,
and before the snapshot's own expiry. The script warns when `packages/` changed after the
snapshot date. Sample data is seeded into the source org before the snapshot, so it carries over.

**After creating an org from a snapshot,** run `scripts/org/run-org-tests.sh <alias> --release` once and
check the shape line it prints, as for any new org.
