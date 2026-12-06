/**
 * The other products BarnCRM recognizes, and whether each is in this org: Org Checkup names an
 * installed one that overlaps a BarnCRM module, and the Migration Assistant offers the kits that
 * move one into BarnCRM.
 *
 * Core never depends on any of them. The catalog is `Integration_App__mdt`, shipped records that
 * name each product's own objects as strings, and a product counts as installed when the org's
 * describe has one of those objects. Nothing here references another product's schema or class,
 * so Core deploys and runs on an org with none of them. The names are data
 * a row can change without code. A packaged object is written `namespace.Object__c` in the row,
 * with a dot where the platform has two underscores. Only an installed product is ever named.
 *
 * The global describe is read once per transaction.
 */
@NamespaceAccessible
public with sharing class IntegrationAppService {
	/** Stands in for the shipped catalog in tests. */
	@TestVisible
	private static List<Integration_App__mdt> catalogOverride;

	/** Stands in for the org's object names, lower case, in tests. */
	@TestVisible
	private static Set<String> objectNamesOverride;

	private static Set<String> objectNames;

	/** An installed product that overlaps a BarnCRM module, as Org Checkup names it. */
	public class Overlap {
		public String name;
		public String relatedModule;
	}

	/**
	 * A kit a product offers, as the Migration Assistant tab lists it.
	 */
	@NamespaceAccessible
	public class KitRef {
		@AuraEnabled
		public String key;
		@AuraEnabled
		public String label;
		@AuraEnabled
		public String description;
	}

	/** The kit row as a `KitRef`, for the Migration Assistant tab. */
	@NamespaceAccessible
	public static KitRef kitRef(Migration_Kit__mdt kit) {
		KitRef ref = new KitRef();
		ref.key = kit.DeveloperName;
		ref.label = kit.MasterLabel;
		ref.description = kit.Description__c;
		return ref;
	}

	/**
	 * Every shipped kit, lowest Sort Order first, with the fields the Migration Assistant runs
	 * it from. A query, not getAll(): getAll() cuts long text to 255 characters.
	 */
	@NamespaceAccessible
	public static List<Migration_Kit__mdt> kits() {
		return [
			SELECT
				DeveloperName,
				MasterLabel,
				Source_App__c,
				Description__c,
				Steps_JSON__c,
				Retire_Checklist_JSON__c,
				Extension_Class__c,
				Sort_Order__c
			FROM Migration_Kit__mdt
			WITH SYSTEM_MODE
			ORDER BY Sort_Order__c, DeveloperName
		];
	}

	/** The module catalog key of the Migration package, which runs the kits. */
	@TestVisible
	private static final String MIGRATION_MODULE = 'Migration';

	/** Stands in for whether the Migration package is installed, in tests. */
	@TestVisible
	public static Boolean migrationInstalledOverride;

	/**
	 * Test seam for the Migration package's tests, where `@TestVisible` does not reach: the
	 * catalog rows and the org's object names, lower case, that detection reads.
	 */
	@TestVisible
	@NamespaceAccessible
	public static void useCatalogForTest(List<Integration_App__mdt> rows, Set<String> objectNames) {
		if (Test.isRunningTest()) {
			catalogOverride = rows;
			objectNamesOverride = objectNames;
		}
	}

	/** The keys of the catalog's products detected in this org. */
	@NamespaceAccessible
	public static Set<String> detectedKeys() {
		Set<String> keys = new Set<String>();
		for (Integration_App__mdt row : catalog()) {
			if (isDetected(row)) {
				keys.add(row.DeveloperName);
			}
		}
		return keys;
	}

	/**
	 * The installed products that overlap a BarnCRM module (a row with a Related Module), by
	 * name. A product that is not installed is never named.
	 */
	public static List<Overlap> installedOverlaps() {
		List<Overlap> found = new List<Overlap>();
		for (Integration_App__mdt row : catalog()) {
			if (String.isBlank(row.Related_Module__c) || !isDetected(row)) {
				continue;
			}
			Overlap overlap = new Overlap();
			overlap.name = String.isBlank(row.MasterLabel) ? row.DeveloperName : row.MasterLabel;
			overlap.relatedModule = row.Related_Module__c;
			found.add(overlap);
		}
		return found;
	}

	/** Whether the Migration package (the Migration Assistant tab) is installed. */
	public static Boolean migrationInstalled() {
		if (migrationInstalledOverride != null) {
			return migrationInstalledOverride;
		}
		return ModuleDetectionService.isInstalled(MIGRATION_MODULE);
	}

	/** True when the org has any one of the objects the row names. */
	private static Boolean isDetected(Integration_App__mdt row) {
		if (row == null || String.isBlank(row.Detection_Objects__c)) {
			return false;
		}
		Set<String> present = presentObjects();
		for (String entry : row.Detection_Objects__c.split(';')) {
			String apiName = entry.trim().replace('.', '__').toLowerCase();
			if (String.isNotBlank(apiName) && present.contains(apiName)) {
				return true;
			}
		}
		return false;
	}

	private static Set<String> presentObjects() {
		if (objectNamesOverride != null) {
			return objectNamesOverride;
		}
		if (objectNames == null) {
			objectNames = NamespaceUtil.globalDescribe().keySet();
		}
		return objectNames;
	}

	/** The shipped catalog, by label. */
	private static List<Integration_App__mdt> catalog() {
		if (catalogOverride != null) {
			return catalogOverride;
		}
		return [
			SELECT DeveloperName, MasterLabel, Related_Module__c, Detection_Objects__c
			FROM Integration_App__mdt
			WITH SYSTEM_MODE
			ORDER BY MasterLabel
		];
	}
}
