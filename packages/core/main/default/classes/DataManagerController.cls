/**
 * The Data Manager tab's import mappings card (admin guide data-manager.md), the tools modules
 * add to it (`ToolLinkProvider`), and the backup runs its job history lists.
 *
 * Core's own tool cards are gated by custom permission imports in the browser, and its job
 * history reads the import, bulk update and bulk delete controllers directly. The mappings are
 * read in user mode, and only for a holder of Manage BarnCRM Settings, the permission the Import
 * tab itself requires.
 */
public with sharing class DataManagerController {
	private static final String PERMISSION = 'Manage_BarnCRM_Settings';
	/** Backup runs the job history lists, as many as Backup Sets shows. */
	private static final Integer BACKUP_RUNS_SHOWN = 20;

	@TestVisible
	private static Boolean permissionOverride;

	/** One import mapping, as the card lists it. */
	public class Mapping {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public String description;
		/** The object a one-object mapping loads; blank for a people mapping. */
		@AuraEnabled
		public String targetObject;
		@AuraEnabled
		public Boolean isRecurring;
		@AuraEnabled
		public String sourceName;
		@AuraEnabled
		public Date lastImportDate;
		/**
		 * What the mapping loads, as the Loads column says it: the object's label for a
		 * one-object mapping, Gifts for a people file with gift columns, else people and
		 * organizations. Never an API name.
		 */
		@AuraEnabled
		public String loads;
	}

	/** The row entity a gift file's columns name (Core stages it, a module loads it). */
	private static final String GIFT_ENTITY = 'Gift';

	/** The active import mappings, by name; none for a person who cannot import. */
	@AuraEnabled(cacheable=true)
	public static List<Mapping> getMappings() {
		List<Mapping> result = new List<Mapping>();
		if (!canImport()) {
			return result;
		}
		try {
			for (Import_Template__c template : ImportTemplateSelector.selectActive()) {
				if (ImportTemplateService.isHidden(template)) {
					continue;
				}
				Mapping mapping = new Mapping();
				mapping.id = template.Id;
				mapping.name = template.Name;
				mapping.description = template.Description__c;
				mapping.targetObject = template.Target_Object__c;
				mapping.isRecurring = template.Is_Recurring__c == true;
				mapping.sourceName = template.Source_Name__c;
				mapping.lastImportDate = template.Last_Import_Date__c;
				mapping.loads = loadsOf(template);
				result.add(mapping);
			}
			return result;
		} catch (Exception caught) {
			// Cacheable call: the platform refuses the Error Log insert, so nothing is logged.
			throw UserErrors.wrap(caught, 'DataManagerController.getMappings', false);
		}
	}

	/**
	 * The page state key that tells Find which bulk tool a card or the Bulk Update page opened
	 * it for: `c__tool` here, the namespace's own prefix inside a managed package.
	 */
	@AuraEnabled(cacheable=true)
	public static String findToolStateKey() {
		return NamespaceUtil.stateKey('tool');
	}

	/**
	 * The page state key that opens one of Data Manager's panels in place of the hub, for
	 * example Archived Records from Org Optimizer: `c__panel` here, the namespace's own prefix
	 * inside a managed package.
	 */
	@AuraEnabled(cacheable=true)
	public static String panelStateKey() {
		return NamespaceUtil.stateKey('panel');
	}

	/**
	 * The tools installed modules add to Data Manager for this person (`ToolLinkProvider`), each a
	 * tile that opens the tab the tool lives on.
	 */
	@AuraEnabled
	public static List<ToolLink> getToolLinks() {
		try {
			return ToolLink.forPage(ToolLink.DATA_MANAGER);
		} catch (Exception caught) {
			throw UserErrors.wrap(caught, 'DataManagerController.getToolLinks', true);
		}
	}

	/**
	 * The person's own backup runs, newest first, for the job history; null for someone who may
	 * not run backups (Manage BarnCRM Settings with Find and Export Records).
	 */
	@AuraEnabled
	public static List<DataJobs.Run> getBackupRuns() {
		try {
			if (
				!FeatureManagement.checkPermission(PERMISSION) ||
				!FeatureManagement.checkPermission('Find_And_Export_Records')
			) {
				return null;
			}
			return DataJobs.runs(DataJobs.OPERATION_BACKUP, BACKUP_RUNS_SHOWN);
		} catch (Exception caught) {
			throw UserErrors.wrap(caught, 'DataManagerController.getBackupRuns', true);
		}
	}

	/** Whether the Org Optimizer module is installed, so its card shows only when it opens. */
	@AuraEnabled(cacheable=true)
	public static Boolean orgOptimizerInstalled() {
		return ModuleDetectionService.isInstalled(ModuleDetectionService.MODULE_ORG_OPTIMIZER);
	}

	/**
	 * The Loads column for one mapping. A one-object mapping names its object by its plural
	 * label from describe (the API name only when the object is not in this org); a people
	 * file whose columns load gifts reads Gifts, as the import wizard's Gifts choice does.
	 */
	@TestVisible
	private static String loadsOf(Import_Template__c template) {
		if (ImportObjectSchema.loadsOneObject(template)) {
			Schema.SObjectType type = ImportObjectSchema.typeOf(template);
			return type == null
				? template.Target_Object__c
				: type.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural();
		}
		Boolean loadsGifts = ImportMapping.parse(template.Column_Mapping_JSON__c)
			.mappedEntities()
			.contains(GIFT_ENTITY);
		return loadsGifts ? System.Label.Core_Import_KindGiftsTitle : System.Label.Core_DataManager_LoadsPeople;
	}

	private static Boolean canImport() {
		if (permissionOverride != null) {
			return permissionOverride;
		}
		return FeatureManagement.checkPermission(PERMISSION);
	}
}
