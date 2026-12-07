# Dynamic Apex conventions

How BarnCRM reaches an object, field or class that a subscriber org may not have. Every
rule here is one the code on `main` already follows; each names the class to copy. The
requirement is that Core runs on a Platform-only org, and that packages reach each other only
through the mechanisms below.

Why it matters: a static reference to something an org lacks is a compile error, and one
compile error refuses the whole package. Dynamic code compiles everywhere and asks the org
at runtime.

## 1. What must be dynamic

| Reached from | Target | Example |
| --- | --- | --- |
| Fundraising's gift mirror classes, string literals only | Campaign, Opportunity, Gift Transaction and its designations | `CampaignSyncService`, `OpportunityMirrorContext`, `GiftTransactionMirrorSchema` (which also checks the field types it relies on, and which tests point at stand-in objects of the same shape) |
| Core | Person Account fields (`PersonEmail`, `PersonMailingPostalCode`, `...__pc`) | `ImportMatcher`, `ImportRowProcessor.storedName` |
| Core | Fundraising behaviour (classes) | `ImportEntityProcessors`, `SampleDataModules`, `ModuleExtensions` |
| Core | Industries, NPSP, Sales Cloud detection | `OrgShapeDetector` |

The shape, from `CampaignSyncService`:

```apex
// detection-only: Campaign is resolved through describe so BarnCRM Nonprofit installs without it
private static final String CAMPAIGN_OBJECT = 'Campaign';

public static Schema.SObjectType campaignType() {
    if (!typeResolved) {
        resolvedType = NamespaceUtil.globalDescribe().get(CAMPAIGN_OBJECT);
        typeResolved = true;
    }
    return resolvedType; // null on a Platform-only org: the feature does nothing
}
```

Rules:

- The name is a `String` constant. Records are `SObject`, read with `get` and written with
  `put`. Never `Campaign`, `Account.PersonEmail` or `Receipt__c.Status__c` as tokens.
- Field names come from the org's own describe before use. `ImportRowProcessor.personFieldFor`
  returns `getDescribe().getName()` of a field it found, never a name it assembled.
- Absent means "feature off", not an error: return empty, `null`, or `available = false`
  (a result whose `available` is false), and let the caller say nothing rather than zero.
- When the logic is another package's rule, not one field comparison, do not re-derive it
  dynamically; call the package through a discovered class (section 3). Two copies of one
  rule drift apart.

## 2. How CI enforces it

| Gate | Catches | Misses |
| --- | --- | --- |
| `check-standard-objects.sh` (denylist) | Opportunity, Campaign, Lead, Case, `PersonAccount`, `IsPersonAccount`, `GiftTransaction`, `__dlm`, and the Nonprofit Cloud objects, in Core and every module; the same names in BarnCRM Nonprofit's object and field declarations (`packages/nonprofit/**/objects/`), outside their prose | Anything not on its list; the gift mirror and Nonprofit Cloud Apex of BarnCRM Nonprofit, which may name them as strings |
| `check-object-allowlist.py` (allowlist, every package including Mirror and the vendor tree) | Any standard object not listed, in `new X(`, `List<X>`, `X.SObjectType`, `FROM X` | Plain declarations (`Campaign c;`), field tokens (`Account.PersonEmail`) |
| `check-person-account-fields.py` (every package except the vendor tree) | A Person Account field (`IsPersonAccount`, `PersonEmail`, `Person...`, `__pc`, `__pr`) outside Apex strings and comments, in an `@salesforce/schema` import, a `field-name` attribute, or metadata outside its prose | Custom metadata records (data); a name held as text, which is the allowed seam |
| Offline Apex compile (`check:apex`) | Nothing about org shape: it compiles against a schema that has everything | |

A `String` constant naming a denied object is exempted by a trailing marker on that line
only (details in [ci.md](ci.md), "Detection-only exemptions"):

```apex
private static final String PERSON_ACCOUNT_FIELD = 'IsPersonAccount'; // detection-only: field map key
```

A static Person Account field token such as `Account.PersonEmail` fails
`check-person-account-fields.py`. Hold those names as strings, as `ImportMatcher` does; that
check has no exemption marker.

## 3. Discovering a class in another package (`Type.forName`)

Core defines an interface; a dependent package implements it under a known class name; Core
looks the class up at runtime. `ModuleExtensions` finds every seam a module registers in its
catalog row (Org Checkup, Setup Assistant, Where Used, the record glance card and the rest),
and the callers cast what it returns; `ImportEntityProcessors` and `SampleDataModules` share
the same shape, and `TriggerDispatcher` uses it for registry handlers.

```apex
private static HealthCheckExtension resolve() {
    String prefix = NamespaceUtil.prefix();
    Type found = Type.forName(String.isBlank(prefix) ? null : prefix.removeEnd('__'), CLASS_NAME);
    if (found == null) {
        found = Type.forName(CLASS_NAME); // no namespace: today, and unmanaged deploys
    }
    if (found == null) {
        return null; // package not installed: the ordinary case
    }
    Object candidate;
    try {
        candidate = found.newInstance();
    } catch (Exception cannotBuild) {
        ErrorLogger.log(cannotBuild, 'ModuleExtensions');
        return null;
    }
    return candidate instanceof HealthCheckExtension ? (HealthCheckExtension) candidate : null;
}
```

Rules:

- **Namespace first, then none.** A class name is not an API name: it takes no `__` suffix.
- **Look up once per transaction** (`looked` flag in `ImportEntityProcessors.find`).
- **A class that cannot be built, or is the wrong shape, is absent, and is logged.** A class
  that is not found at all is the ordinary case and is not logged. The caller must not fail
  over a module it can do without.
- **Isolate the call.** `HealthCheckService.run()` turns an extension that throws into one
  `check_failed_...` finding; the rest of the report stands.
- **Only names the package owns reach `Type.forName`**: a constant, a registry row, or an
  allowlisted map (`ReceiptRendererFactory.PERMITTED_RENDERERS`). Never user input.
- **Test seams:** `ModuleExtensions.stubForTest` and `catalogOverride` for the catalog seams,
  and `@TestVisible` overrides (`processorOverride`, `moduleOverride`) for the others, let Core
  test installed, absent and throwing without the
  other package.

### What the implementing class needs

- `public` (not `global`), `@NamespaceAccessible`, a public no-argument
  constructor, and the interface. See `GivingHealthCheckExtension`, `GiftImportProcessor`,
  `GivingSampleData`.
- Every Core member a dependent package calls is `@NamespaceAccessible`: the class, the
  method, the inner class and its constructor. Annotate what is reached, not ahead of need
  (`HealthCheckService` header lists exactly which members). This holds for a module's tests
  too: a shared `@IsTest` factory (`TestDataFactory`, `GivingTestDataFactory`) is
  `@IsTest @NamespaceAccessible public`, with each method a module test calls annotated.
- `@TestVisible` does not cross a package boundary. A module test sets Core's test state
  through an `@NamespaceAccessible` seam that does nothing outside a test
  (`if (Test.isRunningTest())`): `TriggerHandler.setTestRecords`,
  `NightlyJobs.overrideJobsForTest`, and `JobNotifier.sentNotices()` to read what was sent.
- `check-cross-package-visibility.py` enforces both, over production and test classes.

### `@AuraEnabled` members cannot also be `@NamespaceAccessible`

The platform rejects both on one field or method (compile error; an `@AuraEnabled` method
another package calls gets a plain annotated wrapper, `SettingsController.save`), and whether
another package can read an `@AuraEnabled` field of an annotated inner class is unproven
until a namespaced build. So another package reads such a field through an
`@NamespaceAccessible` getter
(`Finding.getKey()`, `ImportMapping.getColumns()`, `ModuleStatus.getName()`), and writes one
only through an annotated constructor or method (`RollupsHealthCheckExtension` builds the
detail before the `Finding`). A field that is not `@AuraEnabled` is annotated directly
(`JobNotifier.Notice`). A test may instead read the way Lightning does, through JSON
(`GivingHealthCheckExtensionTest`):

```apex
private static Map<String, Object> asMap(HealthCheckService.Finding finding) {
    return (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(finding));
}
```

### Components and labels across packages

A module component nests or imports a Core component only when Core exposes it
(`isExposed` true; a flexipage also needs the page's target); otherwise the module keeps its
own copy (`rollupTabLabel`, a copy of `workspaceTabs`' `labelTab`). Another package's label
is used only when it is `<protected>false</protected>`. LWC never writes a literal `c__`
page state key: the key comes from Apex (`NamespaceUtil.stateKey`) or is matched by its
`__name` suffix. `check-namespace-readiness.py` enforces all three, with no exceptions in its
`DEFERRED`. A link to a console section takes the tab name and the section key from
`SettingsController.getSettingsLink()`.

## 4. The namespace is empty today

`sfdx-project.json` has no namespace yet. Never write a prefix; `check-namespace.sh`
fails the build. Never assume there is none either:

- Packaged API names in dynamic code go through `NamespaceUtil.qualify(...)`
  (`ImportEntityProcessors`, for a field it looks up by name). Values matched on are data and
  are never qualified.
- Names from metadata rows, which carry no prefix, resolve with
  `SettingsService.typeByName`, which tries the exact name and then the part after a
  namespace.
- Class lookups use `NamespaceUtil.prefix()` without the trailing `__` (section 3).
- A shipped setup object found by Name or DeveloperName (permission set, permission set
  group, custom permission, public group, static resource, email template) is looked up only
  through `SetupObjectSelector`, which adds `NamespacePrefix` (`NamespaceUtil.namespacePrefix()`,
  null with no namespace), so a subscriber's object of the same name is never picked. Email
  templates fall back to the org's own, since a setting may name one.
- A field named in code or data is found with `NamespaceUtil.field(type or field map, name)`
  (its label with `NamespaceUtil.fieldLabel`), never `fields.getMap().get('Amount__c')`: the
  map is keyed by the full name, so the literal misses once the namespace exists. An object
  named by a row or query is described with `NamespaceUtil.describe(name)` (null when absent),
  never `Schema.describeSObjects` with an unprefixed name, which throws.
- `SObject.getPopulatedFieldsAsMap()` is keyed by the full, case-sensitive API name, so a
  value read by name goes through `NamespaceUtil.populated(record or map, 'Contact__c')`
  (`populatedKey` for the key), never `values.get('Contact__c')`. The same holds for JSON
  built to deserialize into a record, event or metadata row: packaged keys are
  `NamespaceUtil.qualify('Field__c')` and the type is `String.valueOf(X__c.SObjectType)`.
- A relationship name from describe (`getRelationshipName()`, child relationships) carries the
  prefix; a saved path or query names it without, so lookups try
  `NamespaceUtil.qualify(name)` first, then the name as written (`QueryFieldCatalog`,
  `FindRelatedRecords`, `WhereUsedService`).
- Describe names returned to callers (`getName()`, `String.valueOf(type)`) carry the prefix.
  A test asserting one compares with `NamespaceUtil.qualify('X__c')`, and a test granting
  `FieldPermissions` or `ObjectPermissions` names the object and field the same way.
- An object named by a row is compared by type (`SettingsService.typeByName(row) == type`),
  never by `String.valueOf(type).equalsIgnoreCase(row)`: the describe's name carries the prefix.
  A relationship name written in a path or filter (`Gift__r`) is compared with a describe's
  `getRelationshipName()` through `RollupPath.sameName` (Rollup Builder) or the same rule: equal
  as written or once qualified.
- JSON deserialized into an SObject drops an unprefixed key silently. Tests can also build such
  records with typed fields (`new Contact(Total_Giving__c = 450)`) and read populated maps by
  `Contact.RFM_Score__c.getDescribe().getName()`.
- Lightning components never build these names; Apex returns them. A component opens a
  packaged tab through `c/barnTabs` (`tabPageReference('Record_Finder')`), which asks
  `NamespaceUtil.tabApiNames` once per page; objects and fields come from `@salesforce/schema`
  imports (`ERROR_LOG.objectApiName`, `FUND_NAME.fieldApiName`); Apex returns DTOs with
  unprefixed property names, never SObjects, to Lightning. `check-namespace-readiness.py`
  (rule 4) fails a literal packaged name in navigation, LDS field paths and
  `field-name`/`object-api-name` attributes.
- A GraphQL query (`lightning/graphql`) interpolates the same schema imports into `gql` and
  reads each node by them.
- Visualforce and Site links: `FormsPublic.page` loads its Lightning Out app from the namespace
  `FormPublicController.lightningNamespace` gives (`c` with none), and Apex builds a public
  link from `FormsSites.pagePath()` (`Page.FormsPublic`), never a literal `/FormsPublic`.
  Every module reads the Site addresses from Core's `PublicSites` (`active`, `activeSiteUrls`;
  a test sets them with `PublicSites.setSitesForTest`), never from Site itself, and tells Core's
  one Site check its guest permission set and whether it serves public pages now through a
  `PublicSiteExtension` named in its catalog row.
- Apex REST addresses: a managed package's `@RestResource` is served at
  `/services/apexrest/<namespace>/<urlMapping>`. An address Apex shows (a webhook receiver) or
  calls is built with `NamespaceUtil.restPath('barncrm/...')`, never a literal
  `/services/apexrest/...`. A call to another org whose install may differ tries the other form
  on a 404. Receivers read `requestURI` by its tail
  (`endsWith`, `substringAfter('/barncrm/...')`), which holds with or without the namespace.
- Keys Salesforce builds carry the full name: an aggregate query aliases every grouped custom
  field (`SELECT Contact__c contactId ... GROUP BY Contact__c`, read as `row.get('contactId')`),
  and `getPopulatedFieldsAsMap()` keys a packaged field as `ns__Field__c`, so a map handed to
  logic that reads unprefixed names is re-keyed first.
- A setup object BarnCRM makes at run time (the Integration Builder's Connections permission set) has no
  `NamespacePrefix` in a subscriber org but the namespace in the namespace's own org, where
  Salesforce prefixes everything made; a lookup of the org's own accepts both. Checks that list
  only what the organization made keep `NamespacePrefix = null` and take a `@TestVisible`
  override a test sets from a record it made (`OrgOptimizerSetupChecks.orgMadeNamespace`,
  `ImportNewFieldController.orgMadeNamespace`).
- A cursor's query (`Database.getCursorWithBinds`, `getPaginationCursor`) and a SOSL
  `RETURNING` clause name packaged objects and fields in full: `String.valueOf(X__c.SObjectType)`,
  `String.valueOf(X__c.Field__c)`, `NamespaceUtil.qualify('Rel__r')` (`ImportRowSelector`,
  `ConnectorRunStore.runsNaming`). Namespaced test runs failed with a Salesforce
  System Error on `getNumRecords` and with fixed search results matching nothing.
- A name a caller passes to a check of protected or known fields may be unprefixed (a setting, a
  saved choice): `DataProtectedFields.isProtected` resolves it with `NamespaceUtil.field` after the
  exact full name. A filter field of the object itself is kept by describe's name
  (`RollupFilterParser.textEqualities`), so a query selecting it twice is never built.

## 5. Describe once, never in a loop

Describe calls are cached per transaction in a static map and read outside row loops.

```apex
// ImportRowProcessor
private static Map<Schema.SObjectType, Map<String, Schema.SObjectField>> fieldMaps = new Map<Schema.SObjectType, Map<String, Schema.SObjectField>>();

private static Map<String, Schema.SObjectField> fieldsOf(Schema.SObjectType type) {
    if (!fieldMaps.containsKey(type)) {
        fieldMaps.put(type, type.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap());
    }
    return fieldMaps.get(type);
}
```

- The global describe comes from `NamespaceUtil.globalDescribe()`, never from
  `Schema.getGlobalDescribe()` directly: it is read once per transaction and running user
  (about 10 ms of CPU each time in an org with a thousand objects) and every class shares it.
  Callers read the map and never change it. Derived answers are still kept per question:
  `OrgShapeDetector` (`cachedShape`), `CampaignSyncService.campaignType()` (`typeResolved`).
- `getDescribe(SObjectDescribeOptions.DEFERRED)` for object describes; field describes are
  taken only for the fields used.
- Derived answers are cached too (`ImportRowProcessor.storedNames`,
  `SettingsService.cachedFields`).
- Field map keys are lower case: `fields.get(name.toLowerCase())`.

## 6. CRUD, FLS and sharing in dynamic code

Default: `with sharing` and user mode, as for all Apex.

| Mode | When | Example |
| --- | --- | --- |
| User mode (`AccessLevel.USER_MODE`, `WITH USER_MODE`) | Every read that reaches a user, and every write of data the package does not own | `CampaignSyncSelector`, `CampaignSyncService` writes |
| System mode, `without sharing` | Only the designated writers, for package-owned data | `SettingsWriter`, `HouseholdWriter`, `ErrorLogWriter` |
| System mode read reaching a user | Only the one existing exception | `HealthCheckGivingSelector`, gated inside itself by `canManageSettings()` |

A new `without sharing` or `SYSTEM_MODE` read that reaches a user needs a written design
decision in its pull request; the existing exception does not cover it.

### Check before a user-mode query

A user-mode query naming a field the user cannot read throws, and fails the whole chunk or
check. So check the object **and every field the query names** first:

```apex
// The Receipt__c count, read dynamically because Receipt__c belongs to Fundraising
DescribeSObjectResult receipt = receiptType.getDescribe(SObjectDescribeOptions.DEFERRED);
if (!receipt.isAccessible()) {
    return result;
}
if (!isReadable(fields, statusField) || !isReadable(fields, reasonField)) {
    return result;
}
```

`ErrorLogCountSelector.isReadable` records why the field check matters: checking the object
alone turned missing field access into a failed Org Checkup.

- For writes, check `isCreateable()` on insert and `isUpdateable()` on update, per field
  (`ImportRowProcessor`).
- **Name what was skipped.** A field left out for access is reported by its label, never
  dropped silently: `ImportMatcher.unreadableFields()` feeds the import run log
  (`Core_Import_LogMatchFieldNoAccess`), and `ImportRowProcessor.noAccessNote` does the same
  for writes.
- What a person cannot see is told to them as nothing, never as a fault
  (`ErrorLogCountSelector`). Where a zero would read as "none failed", say "unknown"
  instead (a result whose `available` is false).

## 7. Dynamic SOQL

- **Bind every value.** Use `Database.queryWithBinds` or `Database.countQueryWithBinds` with
  an explicit `AccessLevel`:

  ```apex
  Database.queryWithBinds(
      'SELECT ' + CAMPAIGN_FIELDS + ' FROM ' + String.escapeSingleQuotes(campaignObject) +
      ' WHERE Id IN :campaignIds',
      new Map<String, Object>{ 'campaignIds' => campaignIds },
      AccessLevel.USER_MODE
  );
  ```

- **Identifiers come from describe or constants**, never from user text. Binds cannot carry an identifier, so an object name may be wrapped in
  `String.escapeSingleQuotes` as defence in depth (`CampaignSyncSelector`, `ImportUndoBatch`).
- **`String.escapeSingleQuotes` on a value only where a bind is impossible**, such as a filter
  string handed to the rollup engine (`RollupFilterParser`). On a bind it corrupts the value
  (`UserSelector.searchActive`: it "would lose every O'Brien").
- **Escape LIKE wildcards** in a bound search term (`\`, `%`, `_`) with `SoqlText.escapeLike`,
  as `UserSelector.searchActive` does.
- **Keep the query string testable.** Build it in a separate `@TestVisible` method, so a test
  in an org without the other package still asserts what Core would ask.

### Cap every count and read

- Never an uncapped `COUNT()` over data that grows. Read `cap + 1` and report "more than cap"
  (`ErrorLogCountSelector.countNewUpTo`, `HealthCheckHouseholdChecks.countCap`,
  `HealthCheckGivingChecks`).
- A bulk lookup carries a row cap and notes when it was hit (`ImportMatcher.rowCap`,
  `noteCutOff`), and slices large key sets (`MAX_KEYS_PER_QUERY`).
- **Query-row headroom:** before a read that can spend many rows, size it from what is left:

  ```apex
  // ErrorDigestService: two reads spend up to the cap each; keep a margin for the rest.
  Integer room = (Limits.getLimitQueryRows() - Limits.getQueryRows() - QUERY_ROW_MARGIN) / 2;
  ```

### Walking a large record set in a job

Pick the reader by what the job does with the rows:

- **A batch class:** `Database.getQueryLocatorWithBinds` with an explicit `AccessLevel` in
  `start` (`FindExportBatch`, `RollupFullRecalcBatch`). Nothing else is needed.
- **A queueable chain that walks one fixed set** (each link takes the next slice of what matched
  when the run started): an Apex cursor, `Database.getCursorWithBinds(soql, binds, accessLevel)`,
  opened by the first link and carried in the job's state with the next position
  (`BigObjectArchiveJob`). The query runs once, not once per link.
  - Order the query by `Id` and keep the last Id fetched. If a fetch fails (the platform no
    longer holds the cursor), open it once more with `Id > :lastId` and go on; a second failure
    ends the run with its reason.
  - Advance the position by the count asked for, not the rows returned: rows deleted since the
    cursor opened come back as gaps. Go on while `position < cursor.getNumRecords()`, so an
    empty fetch is not the end.
  - Rows a link fetched but did not use are kept in state for the next link, never fetched again.
  - Fetched rows count toward the query row limit, and a transaction allows only a few fetch
    calls: one fetch per link. Tests that run several links in one transaction keep the link
    count small (a `@TestVisible` page size).
- **A queueable that drains a queue** (pending rows it marks done, such as payment events or
  form submissions): re-query each link, oldest first. A cursor would miss rows that arrive
  while the chain runs.
- **Paging that must see each link's current data** (the row is chosen by a condition that the
  run itself or a person may change between links, such as `ProjectRevenue`'s "no row for the
  month yet"): keep the `Id > :lastId` re-query.

## 8. Trigger paths: headroom and bulk logging

A trigger handler shares its transaction with every other automation, and a large Apex
insert runs it once per 200 records.

- **Check headroom before the work, skip and log once if there is none.**
  `CampaignSyncService.hasHeadroom` checks queries, DML statements and DML rows against
  what one copy costs plus `SAFETY_MARGIN`; a save too large to copy is left for Sync all
  appeals with one Warning per transaction.
- **Seams for the limits:** `@TestVisible simulatedQueriesUsed` and
  `simulatedDmlStatementsUsed` let a test show a nearly spent transaction.
- **One log write per call.** Queue messages and write them with
  `ErrorLogger.logMessages(messages, recordIds, context, severity)`, one statement however
  many records failed (`CampaignSyncService.flushLog`). For a partial save, hand its results
  to `ErrorLogger.logFailures(results, recordIds, context, severity)`; for caught exceptions
  each about its own record, `ErrorLogger.logEach(exceptions, recordIds, context)`. Never call
  `logMessage` or `log` inside a loop. `ErrorLogWriter` keeps two DML statements and two
  immediate publishes for the caller and writes to the debug log instead once only those are left.
- **Once-per-transaction warnings** use a static flag (`noAccessLogged`, `noHeadroomLogged`),
  so edits do not flood the log.
- **Partial success on writes to objects the package does not own**, so a refused Campaign
  never refuses the appeal.
- **Save a record once when two handlers write it.** Every update is a full trigger run on
  the records it touches. A handler can hand a write to
  `TriggerDispatcher.afterHandlers(Deferred)`, which runs it once every handler of the same
  trigger run has run (at once outside a trigger run), so a later handler writing the same
  records can carry it instead. `HouseholdService.seedPrimaryContactsOfNewHouseholds`
  does this: the address propagation's billing write carries a new household's Primary
  Contact, and whatever nothing carried is saved at the end.

## 9. Testing dynamic code

- **Both branches assert.** A test that depends on a feature asserts the absent branch too,
  not a bare `return`. `CampaignSyncServiceTest`:

  ```apex
  if (!CampaignSyncService.isAvailable()) {
      Assert.isNull(saved.Campaign_Id__c, 'Without Campaign the sync does nothing.');
      return;
  }
  Assert.isNotNull(saved.Campaign_Id__c, 'The Campaign is linked in the same save (R-CS3).');
  ```

  Where the absent branch has nothing to assert, the skip must be the first statement and
  the present branch must assert something real (`ImportPersonAccountTest`, guarded by
  `orgHasPersonAccounts()`).
- **Force the other shape with seams**, not with the org: `OrgShapeDetector.overrideShape`,
  `CustomPermissionSelector.holdersOverride`, the resolver overrides in section 3,
  `CampaignSyncService.unavailableForTest` (Campaign absent: `CampaignSyncUnavailableTest`),
  `HealthCheckOrgShapeChecks.giftSyncInstalledOverride`.
- **Test orgs:** every test org (see [Environment](environment.md#test-org-shapes-and-snapshots))
  has the Sales Cloud objects. Every feature-present branch runs on them; no feature-absent
  branch does.
- **Known gap:** no org run proves the Platform-only shape, because even a Platform-only
  scratch org keeps the standard objects ([CI](ci.md#the-test-org)). Absent-object paths are covered only by the seams above and by the static gates in
  section 2. A manual check on a real Platform-license org is still to do.
- **Opportunity absent:** `OpportunityMirrorService.unavailableForTest` hides Opportunity and
  its contact roles; `OpportunityMirrorUnavailableTest` runs that path. Each Mirror test that
  stops where Opportunity is absent first asserts the absent case through its class's
  `assertNothingMirrored()` (for the page `assertRefusedAsUnavailable`, for Org Checkup
  `assertNothingReported`).

## 10. Trigger Framework

Every package's automation runs through Core's dispatcher, so a module adds automation to any
object without editing another feature's trigger, and every automation can be switched off in
the app.

- **One trigger per object, one line in it:** `TriggerDispatcher.run('Contact');`, declared for
  every context the object needs. The dispatcher reads `Automation_Registry__mdt` for that
  object in `Execution_Order__c` order and builds each `Handler_Class__c` by name (section 3). A
  module ships its handler class and its registry record. A handler that cannot be built is
  skipped with an Error Log warning. `TriggerDispatcher.run(handler, context)` runs one handler
  with no registry row, for tests and a module's own trigger entry point.
- **A handler extends `TriggerHandler`** and overrides only the contexts it needs:
  `beforeInsert()`, `afterInsert()`, `beforeUpdate()`, `afterUpdate()`, `beforeDelete()`,
  `afterDelete()`, `afterUndelete()`. The methods take no arguments. `getName()` returns the
  automation's stable name (the class name without a namespace by default).
- **Records come only from the accessors** `newRecords()`, `newRecordsById()`, `oldRecords()` and
  `oldRecordsById()`, never `Trigger.new` and its companions (`check-trigger-handler-records.py`).
  When a handler fails on several records, the dispatcher rolls back to a savepoint and runs the
  handlers again over halves of the records until the failure is pinned on single records, which
  are refused with a message while the rest save; only the accessors see the half being run. So
  a handler must be safe to run again over records it already worked on, as a partial save's
  retry also requires.
- **Before running a handler** the dispatcher checks the transaction bypass
  (`AutomationControl.bypass(name)`), the org pause and the BarnCRM Automation Control setting,
  and the automation's own switch (`Automation_Setting__c`). A registry row with
  `Always_Runs__c` skips all three: it enforces a rule, and its failure refuses every record in
  front of it.
- **Failures** go to the Error Log first, through the `Error_Log_Event__e` platform event
  published immediately (`ErrorLogWriter`), so the entry survives the rollback it describes.
- **Recursion:** `claimRunFor(phase, recordIds)` returns the records this handler has not yet
  processed in the transaction. The guard is per record, so a 400-record load (two trigger
  chunks) still processes all 400.
- **Static state** carried from a before event to an after event is added to by record Id,
  never replaced (`check-trigger-static-state.py`).
- **Tests driving a handler outside a trigger** set the stand-ins `testNew`, `testNewMap`,
  `testOld` and `testOldMap` (`@TestVisible`), or `TriggerHandler.setTestRecords(newRecords,
  oldRecordsById)` from a module's test.
- **New automations run at once:** an automation with no `Automation_Setting__c` row runs, and
  `AutomationControl.ensureDefaults()` creates missing rows from the registry without touching
  existing ones. Each package's install handler calls `ensureDefaultsDuringInstall`.
