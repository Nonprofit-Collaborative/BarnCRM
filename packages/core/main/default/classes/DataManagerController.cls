/**
 * The Data Manager tab's import mappings card (admin guide data-manager.md), the tools modules
 * add to it (`ToolLinkProvider`), and the backup runs and job runs Job History lists.
 *
 * Core's own tool cards are gated by custom permission imports in the browser, and Job History
 * reads the import, bulk update and bulk delete controllers directly. The mappings are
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
	 * The page state key that tells Find which bulk tool a card or the Bulk Editor page opened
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

	/** One job run (merge, migration, household adoption, key replacement, long run) as Job History lists it. */
	public class JobRun {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		/** The Kind's API value, which the list filters by. */
		@AuraEnabled
		public String kind;
		@AuraEnabled
		public String kindLabel;
		/** What the run was of: a merge's record name; null when there is none to show. */
		@AuraEnabled
		public String detail;
		@AuraEnabled
		public String status;
		@AuraEnabled
		public Boolean running;
		@AuraEnabled
		public Datetime startedAt;
		@AuraEnabled
		public Integer processed;
		@AuraEnabled
		public Integer errors;
	}

	/**
	 * The newest job runs the person may read, at most `JOB_RUNS_SHOWN` of each kind, newest
	 * first, for Job History; null for someone who may not read job runs. Read in user mode, with
	 * only the fields the person may read, so each audience sees its own kinds as the record page
	 * shows them. The fields are named by token, so the query and the reads carry whatever prefix
	 * the org's copy of the package has.
	 */
	@AuraEnabled
	public static List<JobRun> getJobRuns() {
		try {
			if (!Merge_Journal__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).isAccessible()) {
				return null;
			}
			Set<Schema.SObjectField> readable = new Set<Schema.SObjectField>();
			List<String> selected = new List<String>{ 'Id', 'Name', 'CreatedDate' };
			for (Schema.SObjectField field : JOB_RUN_FIELDS) {
				Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
				if (fieldDescribe.isAccessible()) {
					readable.add(field);
					selected.add(fieldDescribe.getName());
				}
			}
			Map<String, String> kindLabels = picklistLabels(Merge_Journal__c.Kind__c);
			Map<String, String> statusLabels = picklistLabels(Merge_Journal__c.Status__c);
			Map<String, Integer> perKind = new Map<String, Integer>();
			List<JobRun> result = new List<JobRun>();
			List<Merge_Journal__c> rows = Database.queryWithBinds(
				'SELECT ' +
					String.join(selected, ', ') +
					' FROM Merge_Journal__c ORDER BY CreatedDate DESC LIMIT :howMany',
				new Map<String, Object>{ 'howMany' => JOB_RUNS_READ },
				AccessLevel.USER_MODE
			);
			for (Merge_Journal__c row : rows) {
				String kind = (String) valueOf(row, readable, Merge_Journal__c.Kind__c);
				Integer seen = perKind.containsKey(kind) ? perKind.get(kind) : 0;
				if (seen >= JOB_RUNS_SHOWN) {
					continue;
				}
				perKind.put(kind, seen + 1);
				result.add(jobRunOf(row, readable, kindLabels, statusLabels));
			}
			return result;
		} catch (Exception caught) {
			throw UserErrors.wrap(caught, 'DataManagerController.getJobRuns', true);
		}
	}

	/** Job runs Job History lists of each kind, as many as it lists of each data job kind. */
	@TestVisible
	private static final Integer JOB_RUNS_SHOWN = 10;
	/** The newest job runs read to find them. */
	private static final Integer JOB_RUNS_READ = 500;
	/** The fields a job run row shows, each read only when the person may read it. */
	private static final List<Schema.SObjectField> JOB_RUN_FIELDS = new List<Schema.SObjectField>{
		Merge_Journal__c.Kind__c,
		Merge_Journal__c.Status__c,
		Merge_Journal__c.Started__c,
		Merge_Journal__c.Processed__c,
		Merge_Journal__c.Errors__c,
		Merge_Journal__c.Merged_Name__c
	};
	/** The statuses of a run still going, which the list keeps reading until they end. */
	private static final Set<String> RUNNING_STATUSES = new Set<String>{ 'Running', 'In Progress', 'Queued' };

	private static JobRun jobRunOf(
		Merge_Journal__c row,
		Set<Schema.SObjectField> readable,
		Map<String, String> kindLabels,
		Map<String, String> statusLabels
	) {
		String kind = (String) valueOf(row, readable, Merge_Journal__c.Kind__c);
		String status = (String) valueOf(row, readable, Merge_Journal__c.Status__c);
		Datetime started = (Datetime) valueOf(row, readable, Merge_Journal__c.Started__c);
		Decimal processed = (Decimal) valueOf(row, readable, Merge_Journal__c.Processed__c);
		Decimal errors = (Decimal) valueOf(row, readable, Merge_Journal__c.Errors__c);
		JobRun view = new JobRun();
		view.id = row.Id;
		view.name = row.Name;
		view.kind = kind;
		view.kindLabel = kindLabels.containsKey(kind) ? kindLabels.get(kind) : kind;
		view.detail = (String) valueOf(row, readable, Merge_Journal__c.Merged_Name__c);
		view.status = statusLabels.containsKey(status) ? statusLabels.get(status) : status;
		view.running = RUNNING_STATUSES.contains(status);
		view.startedAt = started == null ? row.CreatedDate : started;
		view.processed = processed == null ? null : processed.intValue();
		view.errors = errors == null ? null : errors.intValue();
		return view;
	}

	/** A field's value when the person could read it, else null. */
	private static Object valueOf(Merge_Journal__c row, Set<Schema.SObjectField> readable, Schema.SObjectField field) {
		return readable.contains(field) ? row.get(field) : null;
	}

	/** A picklist's labels by API value, in the person's language. */
	private static Map<String, String> picklistLabels(Schema.SObjectField field) {
		Map<String, String> labels = new Map<String, String>();
		for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
			labels.put(entry.getValue(), entry.getLabel());
		}
		return labels;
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
