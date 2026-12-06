# BarnCRM Integration Builder

## Purpose

Connects BarnCRM to other apps without Flow Builder, Apex or a paid integration service.

- **Connections**: a saved, checked sign-in to another app's REST API, its key held in an
  External Credential and a Named Credential and never returned.
- **Recipes** and **Runs**: a When and Then steps that find, write through a saved map and call
  apps, run as BarnCRM Automation or System. Two Flow actions run a recipe or apply a map.
- The **recipe clock**: Schedule and Record Change triggers, retries, pausing, the Integration
  User Run As and the nightly cleanup (Integration Builder Settings).
- The For Each, Wait and Change Data steps; versions, Roll Back, Export Recipe and the
  Templates tab, importing templates and recipe files that are never preloaded or kept.
- Webhooks in and Send to Webhook; the App Poll trigger; and a person's erasure run.

Setup and use: [Admin Guide, BarnCRM Integration Builder](../../docs/admin-guide/connector.md).

Beta, offered in both editions, not installed by default.

## Depends on

- BarnCRM Core (Saved Record Finder queries and Field Mapper maps, `Saved_Transform__c`)

## Contents

- `ConnectorConnections`: the connection rules: names `BarnConn_rest_*`, the four auth
  kinds (API key header, Bearer, Basic, Secret URL), URL and header checks, the refusal of any
  credential BarnCRM did not create, the BarnCRM Connections access set, the Job Run record
  on a key replaced, redacted error logs.
- `ConnectorOrg`: the seam over `ConnectApi.NamedCredentials` and the setup objects, faked in tests.
- `ConnectorConnectionsController` and `c/superConnector`, `c/connectorKeyForm`: the Super
  Integration Builder tab. `c/connectorRules` (framework-free) and `c/connectorText` hold the browser rules
  and texts.
- Recipes: `ConnectorRecipeDocument` (the document rules), `ConnectorRecipes`
  and `ConnectorRecipesController` (save, publish, Run As, test, run, retry), `ConnectorIdentity`
  (Recipe Access and the Publish access check), `ConnectorRunner` (the queued runner, started by
  the `Connector_Start__e` event so it runs as the Automated Process user, with checkpoints),
  `ConnectorStepRunner` (each step kind), `ConnectorMapRuntime` (applies a saved map),
  `ConnectorRunStore` (run state, without sharing, registered). Objects `Connector_Recipe__c`,
  `Connector_Run__c`. `c/connectorRecipes`, `c/connectorRecipeEditor`, `c/connectorRuns`,
  `c/connectorRecipeRules` (framework-free) and `c/connectorRecipeText`.
- Flow actions: `ConnectorRunRecipeAction` (Run a BarnCRM Integration Builder Recipe) and
  `ConnectorApplyMapAction` (Apply a Saved Map).
- Recipe clock: `ConnectorClock` (each lane's heartbeat Queueable, Pause All Recipes),
  `ConnectorTriggers` (schedule times and the Record Change poll), `ConnectorIntegrationUser`
  (the chosen user, its `PlatformEventSubscriberConfig` written through the org connection, the
  BarnCRM Connections move), `ConnectorClockChecks` (Org Checkup) and
  `ConnectorNightlyJobProvider` (the Integration Builder Cleanup step, registered on Core's Integration Builder
  catalog row). Platform events `Connector_Start__e` (BarnCRM Automation and System lane) and
  `Connector_Start_User__e` (Integration User lane, trigger `ConnectorStartUserTrigger`);
  protected hierarchy setting `Connector_Settings__c`. `c/connectorRecipeClock`.
- Steps and versions: `ConnectorControlSteps` (For Each items, Wait, Change
  Data), `ConnectorRecipeFiles` (Export Recipe and the import of templates and recipe files,
  storing nothing), field `Previous_JSON__c` for Roll Back. `c/connectorTemplates` (the
  Templates tab) and `c/connectorFileRules` (framework-free file checks).
- `ConnectorHealthCheckExtension` (Core's `HealthCheckExtension` seam),
  `ConnectorWhereUsedExtension` (Core's `WhereUsedExtension` seam), both registered in the
  module's catalog row, and
  `ConnectorPostInstall`.
- No app: tab `Super_Connector` joins BarnCRM Admin Console through the catalog
  row's `Admin_Tabs__c`;
  custom permission `Manage_BarnCRM_Connector`, permission sets `Connector_Admin` and
  `Connector_Viewer`, help texts `BarnHelp_Connector`.
