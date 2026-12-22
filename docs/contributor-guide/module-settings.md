# Module settings

How a module registers itself, declares, reads and saves its settings and keeps its run state,
in the settings store (settings held as custom metadata).
Core names no module: everything below ships in the module's own package, as data. Core holds
no list of modules, logos, Settings sections or setting keys to edit.

## 0. Register

One `BarnCRM_Module__mdt` record (the module catalog) per module, in Core's
`customMetadata/BarnCRM_Module.<Module>.md-meta.xml`. Besides its name, editions, order,
`Package_Folder__c`, `Probe_Object__c`, tabs and `Extensions__c`, it carries:

| Field | What Core does with it |
|---|---|
| `Logo__c` | The content asset shown for the module in the Module Manager. |
| `Icon_Tab__c` | The tab whose icon the Module Manager shows when there is no logo. |
| `Access_Add_Ons__c` | `PermissionSet=Label;...`: the extra permissions the Access page lists, each with the module's one-sentence label. |
| `Access_By_Role__c`, `Access_By_Permission_Set__c` | What Core's access sync gives, and the module's admin set. |
| `Activity_Layouts__c` | Layouts that get Log a Call, New Task and New Event once installed. |

The record's DeveloperName is the module's name everywhere: `Module__c` on its rows, its run
state prefix (`SettingsState.moduleKey`), its catalog of help text.

The packages themselves are listed once, in `sfdx-project.json`: the deploy, install and CI
scripts read the list there, in dependency order.

## 1. Declare

1. **One `Setting_Definition__mdt` row per setting**, with `Default_Value__c` a JSON literal:
   `true`, `30`, `"Contact"`. Checkbox, Number and Picklist rows must ship one. A value the
   module writes for itself, never shown on the console, is a `Hidden` row with its
   `Setting_Key__c`.
   `Settings_Object__c` names the module's settings group, a name and not an object
   (`Giving_Settings__c`). Any group a row names (other than Core's `BarnCRM_Settings__c` and
   `Organization` for Setup values) is read and saved through the store: there is nothing else
   to register.
   A Checkbox row whose turning on needs a confirmation says why in `Turn_On_Confirmation__c`
   (at most 255 characters): the console asks with that text before turning it on, and while
   the setting is on the row says who turned it on and when (`SettingsService.turnedOnNote`).
2. **Each row says where it sits** (below).
3. **Keys are unique across packages.** The store names a value by the row's DeveloperName and
   every package shares one namespace, so two packages cannot ship the same DeveloperName, and
   group plus key cannot repeat. Prefer the module's name at the front of a new DeveloperName.

A module row's `Picklist_Values__c` is at most 255 characters: `ModuleSettings` reads module rows
through `SettingDefinitionSelector.getAllShortFields()`, which cuts long text to 255.

`check-setting-defaults.py` enforces 1 and 3 and the 255 character limit;
`check-custom-metadata.py` enforces 2.

### Where a row sits

| Field | Meaning |
|---|---|
| `Section__c` | The page (section) on BarnCRM Settings, in title case. Any name: a new name is a new page. |
| `Group__c` | The navigation group the page is listed under: Organization, People, Data, Fundraising, Programs, Activities or System. Blank means More. Rows of one page that set it agree. |
| `Box__c` | The box (sub-section) on the page, in title case. Blank means the box titled with the page. On a page where any row names a box other than a closed box (Limits and Retention, Thresholds and Retention, Request Due Dates, Limits), every row names one. |
| `Section_Icon__c` | The page's icon in the navigation (`utility:moneybag`). Set on one row of the page, normally its first. |
| `Section_Order__c` | The page's place in its group, lowest first (10, 20, 30). Set on the same row as the icon. |
| `Sort_Order__c` | The row's place on the page. Boxes show in the order of their first row. |
| `Help_Line__c` | One short sentence shown under the setting's name. The longer `Description__c` stays behind the info icon. |
| `Shown_When__c` | `DeveloperName=value`: the row shows only while that row holds the value (`true` for a ticked checkbox, otherwise the stored picklist value); several conditions separated by `\|` show it when any is met. Blank means always shown. The console reads it live, before saving; a row also hides while the row it names is hidden; a condition naming a row that is not installed is ignored. Hiding never changes the stored value. `check-custom-metadata.py` checks each named row ships and each value is one it can hold. |

Batch sizes, run limits and keep-for-days values go in the box `Limits and Retention`: it is
always last on its page and closed until opened, and search still finds and opens it. A page
may name its own box of that kind instead (`Thresholds and Retention`, `Request Due Dates`,
`Limits`); a new one is added to `CLOSED_BOXES` in `settingsGroups.js` and
`check-custom-metadata.py`.

A link to Settings may name a page or a box (`c__section=Households`): the console opens the
page the box is on and scrolls to it. A Getting Started step's target is checked the same way
(`SettingSections.isKnown`).

A tool with a tab of its own has one home: its tab. Its Settings page shows its settings and a
Component row with no `Component__c`, whose `Navigation_Target__c` (a tab, or an object for its
object tab) and `Navigation_Label__c` make the Open button.

### Converting a row written without its place

A row that names only `Section__c` still shows (in More, in a box titled with its page). To
place it:

1. Keep `Section__c`. If it names a box rather than a page (`Households`, `Relationships`), set
   `Section__c` to the page (`People and Households`) and `Box__c` to the box it named.
2. Add `Group__c`: the group of the page (Fundraising for Fundraising, Data for Rollups and
   Import, System for Access, Automation, Org Checkup and Error Log; see a row already on the page).
3. Add `Box__c`: the box the row belongs in on that page. Leave it blank on a page with no
   boxes. Use `Limits and Retention` for a batch size, run limit or keep-for-days value.
4. A row that starts a new page also sets `Section_Icon__c` and `Section_Order__c`.
5. Nothing in Core changes: no JavaScript map and no `SettingSections` constant.

```xml
<values>
  <field>Group__c</field>
  <value xsi:type="xsd:string">Fundraising</value>
</values>
<values>
  <field>Box__c</field>
  <value xsi:type="xsd:string">Gift Entry and Online Giving</value>
</values>
```

Nothing else changes for a row to appear on BarnCRM Settings: the console reads and saves the
group through the store as soon as the row ships.

## 2. Read

`ModuleSettings` (Core, `@NamespaceAccessible`), by DeveloperName. Each answers the org's
Setting Value, else the default, and never throws:

| Getter | Returns |
|---|---|
| `flag(name)` | Boolean, false when nothing is set |
| `number(name)` | Decimal; the default when the saved one is not a number or is outside the row's Min and Max |
| `integerValue(name)` | Integer from `number` |
| `text(name)` | trimmed String, null when blank |
| `dateValue(name)` | Date from `yyyy-MM-dd` text |
| `datetimeValue(name)` | Datetime from ISO 8601 text |
| `value(name)` | the raw parsed value (Boolean, Integer, Decimal, String) |

`SettingsService.flag/number/text/getValue(group, key)` read a registered group by key. Prefer
the typed readers: they apply the row's `Default_Value__c`, so the reader keeps no default of
its own (`getValue` returns only what the org saved). Core's own settings are read by key with
`SettingsService.coreValue`, `coreText`, `coreFlag` and `coreNumber`. A formula, validation
rule or flow cannot read custom metadata records an org creates, so logic that needs a setting
lives in Apex.

## 3. Save

- From the console: nothing to do. A save that touches Core and modules is one deployment.
- From the module's own page: `ModuleSettings.save(Map<String, Object> valuesByName)` (console
  rows) or `ModuleSettings.saveSystem(...)` (Hidden rows too). Both validate as the console
  does, need Manage BarnCRM Settings, deploy once, write the Setting Change rows when the
  deployment succeeds, and return the deployment Id (null in a test). Return that Id to the
  page and follow it with `waitForSave(deploymentId)` from `c/settingSaveOutcome`: it resolves to
  Succeeded, Failed (with Salesforce's reason) or Pending.
- Values saved are read back in the same transaction; other transactions see them once the
  deployment ends. Never save from a trigger or a scheduled job: that is run state.
- Tests: `ModuleSettings.setForTest(name, value)` (Core: `SettingsService.setForTest(key,
  value)`) puts a value in the store as if deployed, for one transaction: a value set in
  `@TestSetup` does not reach the test methods, so set it in a `static { }` block or in each
  method. A save in a test applies at once and runs the callback (no metadata is deployed).
  Put run state with `SettingsState.put`, whose rows outlast `@TestSetup`. Core tests use
  `TestDataFactory.putSettings` and `putSetting`, which send a run-state key to
  `SettingsState` and every other key to `setForTest`.

## 4. Run state

`SettingsState` (Core), synchronous, system mode, rows of `BarnCRM_State__c` (Kind State):

- Key: `SettingsState.moduleKey(prefix, name)`, for example `Rollups.Last_Run_Started__c`.
- `put(Map<String, Object>)`, `get`, `text`, `flag`, `number`, `moment`.
- A run lock: `SettingsState.lockOrCreate(key)` takes `FOR UPDATE` on the row until the
  transaction ends and returns its value, creating it when missing. Create the row at install
  (`put` in the post-install class) so two first runs cannot each make one. A wait that times
  out throws `QueryException`: treat it as busy.
- A key with no row reads as nothing.
