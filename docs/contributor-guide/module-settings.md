# Module settings

How a module declares, reads and saves its settings and keeps its run state, in the settings
store (settings held as custom metadata).
Core names no module: everything below ships in the module's own package.

## 1. Declare

1. **One `Setting_Module__mdt` record**, DeveloperName the module's name (as on its BarnCRM
   Module record), file `customMetadata/Setting_Module.<Module>.md-meta.xml`:
   - `Settings_Object__c`: the group the module's Setting Definition rows name, a name and not
     an object (`Giving_Settings__c`).
   - `Key_Prefix__c`: the prefix of its state rows (`Giving`). Letters, digits, underscores;
     unique across modules.
2. **One `Setting_Definition__mdt` row per setting**, as today, with `Default_Value__c` a JSON
   literal: `true`, `30`, `"Contact"`. Checkbox, Number and Picklist rows must ship one. A value
   the module writes for itself, never shown on the console, is a `Hidden` row with its
   `Setting_Key__c`.
   A Checkbox row whose turning on needs a confirmation says why in `Turn_On_Confirmation__c`
   (at most 255 characters): the console asks with that text before turning it on, and while
   the setting is on the row says who turned it on and when (`SettingsService.turnedOnNote`).
3. **Keys are unique across packages.** The store names a value by the row's DeveloperName and
   every package shares one namespace, so two packages cannot ship the same DeveloperName, and
   group plus key cannot repeat. Prefer the module's name at the front of a new DeveloperName.

A module row's `Picklist_Values__c` is at most 255 characters: `ModuleSettings` reads module rows
through `SettingDefinitionSelector.getAllShortFields()`, which cuts long text to 255.

`check-setting-defaults.py` enforces 2 and 3, the 255 character limit and the registry's shape; `check-custom-metadata.py`
stops requiring a registered group's keys to be fields of an object.

Nothing else changes for a row to appear on BarnCRM Settings: the console's module sections
read and save a registered group through the store as soon as the registry record ships.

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

`SettingsState` (Core), synchronous, system mode, rows of `Nightly_Job__c` (Kind State):

- Key: `SettingsState.moduleKey(prefix, name)`, for example `Rollups.Last_Run_Started__c`.
- `put(Map<String, Object>)`, `get`, `text`, `flag`, `number`, `moment`.
- A run lock: `SettingsState.lockOrCreate(key)` takes `FOR UPDATE` on the row until the
  transaction ends and returns its value, creating it when missing. Create the row at install
  (`put` in the post-install class) so two first runs cannot each make one. A wait that times
  out throws `QueryException`: treat it as busy.
- A key with no row reads as nothing.
