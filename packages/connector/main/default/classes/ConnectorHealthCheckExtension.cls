/**
 * BarnCRM Integration Builder's checks in Org Checkup (through Core's extension seam). Core finds this class by name
 * (the module catalog's `Extensions__c`). Asked only while the module is on, of a viewer
 * who may manage settings:
 * - connections whose callouts are still off in Setup (warning);
 * - connections missing from the "BarnCRM Connections" permission set (warning);
 * - keys replaced in the last 7 days (info, F11), so a key swapped to another account shows;
 * - the "BarnCRM Connections" set giving access to anything but connection principals (warning,
 *   F12);
 * - recipes that run as System, with who chose it and when (info);
 * - Active BarnCRM Automation recipes while Recipe Access was never saved (warning);
 * - the clock checks (`ConnectorClockChecks`).
 *
 * The Site webhooks arrive on (an active Site, and its guest user's `Integration_Builder_Webhook_Guest`) is
 * Core's one check for every public feature: this class tells Core, through
 * `PublicSiteExtension`, while a recipe receives webhooks (`ConnectorWebhooks.receivesWebhooks`).
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core resolves it
 * with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class ConnectorHealthCheckExtension implements HealthCheckExtension, PublicSiteExtension {
	private static final String MODULE = ConnectorConnections.MODULE;
	private static final Integer REPLACED_DAYS = 7;

	@NamespaceAccessible
	public ConnectorHealthCheckExtension() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	/** The webhook receiver's guest permission set, for Core's Site check. */
	public String guestPermissionSet() {
		return ConnectorWebhooks.GUEST_SET;
	}

	/** True while a published recipe receives webhooks. */
	public Boolean servesPublicPages() {
		return ConnectorWebhooks.receivesWebhooks();
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		if (
			!HealthCheckService.canManageSettings() || ModuleManagerService.turnedOff().contains(MODULE.toLowerCase())
		) {
			return found;
		}
		try {
			List<String> calloutsOff = new List<String>();
			List<String> accessMissing = new List<String>();
			for (ConnectorConnections.Connection row : ConnectorConnections.page().connections) {
				if (!row.calloutsEnabled) {
					calloutsOff.add(row.label);
				}
				if (!row.accessGranted) {
					accessMissing.add(row.label);
				}
			}
			if (!calloutsOff.isEmpty()) {
				found.add(
					finding(
						'connector_callouts_off',
						BarnHelp.text('Connector', 'Connector_Health_CalloutsOff_Title'),
						BarnHelp.text(
							'Connector',
							'Connector_Health_CalloutsOff_Detail',
							new List<Object>{ joined(calloutsOff) }
						),
						HealthCheckService.SEVERITY_WARNING
					)
				);
			}
			if (!accessMissing.isEmpty()) {
				found.add(
					finding(
						'connector_access_missing',
						BarnHelp.text('Connector', 'Connector_Health_AccessMissing_Title'),
						BarnHelp.text(
							'Connector',
							'Connector_Health_AccessMissing_Detail',
							new List<Object>{ joined(accessMissing) }
						),
						HealthCheckService.SEVERITY_WARNING
					)
				);
			}
			List<String> replaced = ConnectorConnections.keysReplacedSince(REPLACED_DAYS);
			if (!replaced.isEmpty()) {
				found.add(
					finding(
						'connector_keys_replaced',
						BarnHelp.text('Connector', 'Connector_Health_KeysReplaced_Title'),
						BarnHelp.text(
							'Connector',
							'Connector_Health_KeysReplaced_Detail',
							new List<Object>{ joined(replaced) }
						),
						HealthCheckService.SEVERITY_INFO
					)
				);
			}
			if (accessSetHoldsMore()) {
				found.add(
					finding(
						'connector_access_set_extra',
						BarnHelp.text('Connector', 'Connector_Health_AccessSetExtra_Title'),
						BarnHelp.text('Connector', 'Connector_Health_AccessSetExtra_Detail'),
						HealthCheckService.SEVERITY_WARNING
					)
				);
			}
			found.addAll(recipeFindings());
			found.addAll(ConnectorClockChecks.findings());
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed('connector', e));
		}
		return found;
	}

	/**
	 * Every recipe that runs as System, with who chose it and when (info), and
	 * Active BarnCRM Automation recipes while Recipe Access has never been saved (warning).
	 */
	@TestVisible
	private static List<HealthCheckService.Finding> recipeFindings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		List<String> systemRecipes = new List<String>();
		Integer automationActive = 0;
		for (Integration_Builder_Recipe__c recipe : [
			SELECT Name, Status__c, Run_As__c, Run_As_Chosen_By__r.Name, Run_As_Chosen_At__c
			FROM Integration_Builder_Recipe__c
			WHERE Run_As__c = :ConnectorRecipes.RUN_AS_SYSTEM OR Status__c = :ConnectorRunStore.ACTIVE
			WITH SYSTEM_MODE
			ORDER BY Name
			LIMIT 500
		]) {
			if (recipe.Run_As__c == ConnectorRecipes.RUN_AS_SYSTEM) {
				systemRecipes.add(
					BarnHelp.text(
						'Connector',
						'Connector_Health_SystemRecipe',
						new List<Object>{
							recipe.Name,
							recipe.Run_As_Chosen_By__r?.Name,
							recipe.Run_As_Chosen_At__c?.format()
						}
					)
				);
			} else if (recipe.Run_As__c == ConnectorRecipes.RUN_AS_AUTOMATION) {
				automationActive++;
			}
		}
		if (!systemRecipes.isEmpty()) {
			found.add(
				finding(
					'connector_system_recipes',
					BarnHelp.text('Connector', 'Connector_Health_SystemRecipes_Title'),
					BarnHelp.text(
						'Connector',
						'Connector_Health_SystemRecipes_Detail',
						new List<Object>{ String.join(systemRecipes, '; ') }
					),
					HealthCheckService.SEVERITY_INFO
				)
			);
		}
		if (automationActive > 0 && !ConnectorIdentity.accessSaved()) {
			found.add(
				finding(
					'connector_recipe_access_unsaved',
					BarnHelp.text('Connector', 'Connector_Health_RecipeAccess_Title'),
					BarnHelp.text('Connector', 'Connector_Health_RecipeAccess_Detail'),
					HealthCheckService.SEVERITY_WARNING
				)
			);
		}
		return found;
	}

	/**
	 * Whether "BarnCRM Connections" grants anything besides `BarnConn_` principal access: a
	 * system permission (Modify All Data, Author Apex, any other), an object, field or tab
	 * setting, or another setup entity (a class, a page, another credential). The set goes to
	 * every Connector admin and recipe identity, so anything more reaches them all (F12).
	 */
	@TestVisible
	private static Boolean accessSetHoldsMore() {
		PermissionSet target = ConnectorConnections.accessSet();
		if (target == null) {
			return false;
		}
		Set<Id> entities = ConnectorConnections.store().grantedEntities(target.Id);
		entities.removeAll(ConnectorConnections.principalIds());
		Id setId = target.Id;
		return !entities.isEmpty() ||
			holdsSystemPermission(setId) ||
			[SELECT COUNT() FROM ObjectPermissions WHERE ParentId = :setId WITH SYSTEM_MODE] > 0 ||
			[SELECT COUNT() FROM FieldPermissions WHERE ParentId = :setId WITH SYSTEM_MODE] > 0 ||
			[SELECT COUNT() FROM PermissionSetTabSetting WHERE ParentId = :setId WITH SYSTEM_MODE] > 0;
	}

	/** Whether any of the set's system permission columns (every `Permissions...` box) is ticked. */
	private static Boolean holdsSystemPermission(Id setId) {
		List<String> boxes = new List<String>();
		for (Schema.SObjectField field : Schema.SObjectType.PermissionSet.fields.getMap().values()) {
			Schema.DescribeFieldResult described = field.getDescribe();
			if (described.getName().startsWith('Permissions') && described.getType() == Schema.DisplayType.BOOLEAN) {
				boxes.add(described.getName());
			}
		}
		if (boxes.isEmpty()) {
			return false;
		}
		SObject row = Database.queryWithBinds(
			'SELECT ' + String.join(boxes, ', ') + ' FROM PermissionSet WHERE Id = :setId',
			new Map<String, Object>{ 'setId' => setId },
			AccessLevel.SYSTEM_MODE
		)[0];
		for (String box : boxes) {
			if (row.get(box) == true) {
				return true;
			}
		}
		return false;
	}

	private static String joined(List<String> labels) {
		return String.join(labels, ', ');
	}

	private static HealthCheckService.Finding finding(String key, String title, String detail, String severity) {
		return new HealthCheckService.Finding(key, title, detail, severity, HealthCheckService.CATEGORY_SETTINGS);
	}
}
