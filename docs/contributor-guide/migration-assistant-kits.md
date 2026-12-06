# Migration Assistant Kits

How to add a kit to the Migration Assistant, which moves data from another app in the same org
into BarnCRM. For what administrators see, see the admin guide's
[Migration Assistant](../admin-guide/migration-assistant.md).

A kit is data plus, only when needed, one small class. It needs no change to Core or to the
Admin and Data Management package, and the module that ships it does not depend on that
package.

1. Add a **Migration Kit** custom metadata record (`Migration_Kit__mdt`) to the module that owns
   the destination records (BarnCRM Nonprofit when the source is a standard object such as Opportunity):
   - **Source App**: the DeveloperName of the product's **Integration App** record. Add that
     record in Core first if it is missing, with Detection Objects.
   - **Steps**: a JSON array, in run order. A loading step:

     ```json
     {
       "key": "jobs",
       "label": "Volunteer Jobs",
       "kind": "import",
       "source": "ns.Job__c",
       "fields": ["Name", "ns.Description__c", "ns.Campaign__r.Name"],
       "filters": [{ "field": "ns.Inactive__c", "value": false }],
       "templateKey": "migration_example_jobs"
     }
     ```

     Write a packaged name with a dot where the platform has two underscores, as Integration App
     records do. A filter may add `"op": "notEquals"` (with `"value": null`, the field is not
     blank). When a column holds the Id of a record an earlier loading step moved (a job's
     campaign, say), add `"links": [{"column": "ns.Campaign__c", "step": "campaigns"}]`: staging
     puts the BarnCRM record that step made in its place, so the template maps that column by
     record Id. The earlier step's template must keep one row per `Id` (`"uniqueBy": ["Id"]`).
     A step done in another tool:
     `{"key": "copy", "label": "Copy Rollups", "kind": "tool", "tab": "Rollup_Builder", "toolLabel": "Open Rollup Builder"}`.
   - **Retire Checklist**: a JSON array of `{"key": "...", "text": "..."}`, one per automation of
     the old app to switch off, saying where.
2. For each loading step, ship an **Import Template Default** record with that Template Key whose
   column names are the step's field paths exactly as written in `fields` (and `Id`). Map them to
   BarnCRM fields as for any file. The template's matching, file values and row rules all apply.
3. Only if rows need reshaping (one source record to several rows) or a step needs its own
   check, set **Extension Class** to a class implementing `MigrationKitExtension` (Core):
   `rows(stepKey, rows)` receives the rows the Assistant read for a page of source records (one
   map of column to value per record) and returns the rows to stage, or null to keep them;
   `verify(stepKey)` returns a source count and a done count, or null. A kit's Apex test reads
   its step definition with Core's `MigrationKitSteps.step(kitKey, stepKey)`. For a loading
   step, a check the extension returns replaces the comparison of the row counts (reshaped rows
   need not match the source count); a rejected row still stops **Verified**.
4. Document the kit in its module's admin guide and add test rows to the Testing Guide.
