/**
 * Keeps System recipes a full administrator's choice however a recipe is saved, run by the Core trigger dispatcher through the registry row
 * `Connector_Recipe_Guard`, which always runs. BarnCRM Integration Builder Admin may edit recipes
 * through the API as well as the page, so a save that makes a recipe System, or changes the
 * published or previous definition of a System recipe, is refused in plain words unless the
 * person is a full administrator. Drafts, settings and the runner's own writes are not checked.
 */
@NamespaceAccessible
public with sharing class ConnectorRecipeGuard extends TriggerHandler {
	@NamespaceAccessible
	public ConnectorRecipeGuard() {
		return;
	}

	public override String getName() {
		return 'ConnectorRecipeGuard';
	}

	public override void beforeInsert() {
		refuse(newRecords(), null);
	}

	public override void beforeUpdate() {
		refuse(newRecords(), oldRecordsById());
	}

	private static void refuse(List<SObject> rows, Map<Id, SObject> before) {
		List<Integration_Builder_Recipe__c> changed = new List<Integration_Builder_Recipe__c>();
		for (SObject raw : rows) {
			Integration_Builder_Recipe__c row = (Integration_Builder_Recipe__c) raw;
			Integration_Builder_Recipe__c old = before == null
				? null
				: (Integration_Builder_Recipe__c) before.get(row.Id);
			if (
				row.Run_As__c == ConnectorRecipes.RUN_AS_SYSTEM &&
				(old == null ||
				old.Run_As__c != row.Run_As__c ||
				differs(old.Definition_JSON__c, row.Definition_JSON__c) ||
				differs(old.Previous_JSON__c, row.Previous_JSON__c))
			) {
				changed.add(row);
			}
		}
		if (changed.isEmpty() || ConnectorConnections.isFullAdmin()) {
			return;
		}
		String message = BarnHelp.text('Connector', 'Connector_Error_NeedsFullAdmin');
		for (Integration_Builder_Recipe__c row : changed) {
			row.addError(message);
		}
	}

	/** Apex `!=` ignores letter case, which a definition does not. */
	private static Boolean differs(String before, String after) {
		return before == null ? after != null : !before.equals(after);
	}
}
