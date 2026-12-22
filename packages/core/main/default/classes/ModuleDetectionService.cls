/**
 * Which BarnCRM packages are in this org, and what their objects are called.
 *
 * Core never references another package's schema statically:
 * every name below is a describe probe held as a string, and every caller has to cope with
 * the answer "not installed". A module is present when its probe object exists, or when it
 * has shipped Setting Definition rows naming itself, which is how a module that
 * Core knows nothing else about announces itself to the settings console.
 */
public with sharing class ModuleDetectionService {
	// detection-only: Giving package is optional
	private static final String GIVING_FUND_OBJECT = 'Fund__c';
	// detection-only: Giving package is optional
	private static final String GIVING_APPEAL_OBJECT = 'Appeal__c';
	// detection-only: the Import framework ships later in Core
	private static final String IMPORT_BATCH_OBJECT = 'Data_Job__c';

	private static final String MODULE_CORE = 'Core';
	private static final String MODULE_GIVING = 'Giving';

	/** Each module's own README, which says what the module is without assuming a suite. */
	private static final String DOCS_BASE = 'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/packages/';

	/**
	 * The two editions a catalog row's `Editions__c` names: what an organization installs. The
	 * Standard Edition's modules are always offered; the Nonprofit Edition's while Show
	 * Nonprofit Modules is ticked.
	 */
	public static final String EDITION_STANDARD = 'Standard';
	public static final String EDITION_NONPROFIT = 'Nonprofit';

	/** Whether modules only the Nonprofit Edition offers are listed: one reversible yes or no. */
	public static final String KEY_SHOW_NONPROFIT_MODULES = 'Show_Nonprofit_Modules__c';

	/** Salesforce's installer for one package version, relative to the org's own domain. */
	private static final String INSTALL_PATH = '/packaging/installPackage.apexp?p0=';

	/** A Lightning app by its developer name, relative to the org's own domain. */
	private static final String APP_PATH = '/lightning/app/';

	/** The catalog name of the optional tools Core points to when they are installed. */
	public static final String MODULE_ORG_OPTIMIZER = 'OrgOptimizer';

	/** Stands in for whether a module is installed, by catalog name, in Core's tests. */
	@TestVisible
	private static Map<String, Boolean> installedOverride = new Map<String, Boolean>();

	/**
	 * True when the module with this catalog name is installed here: a module announces itself
	 * with the Setting Definition rows it ships (`Module__c`). A Core feature's catalog name
	 * counts only while the feature is on.
	 */
	public static Boolean isInstalled(String moduleName) {
		if (installedOverride.containsKey(moduleName)) {
			return installedOverride.get(moduleName);
		}
		String key = moduleName.toLowerCase();
		return announcedModules().contains(key) && !FeatureSwitchService.catalogRowsOff().contains(key);
	}

	/**
	 * True when any of these modules (catalog names) is installed here, for a Core switch that
	 * serves only them (`FeatureSwitchService.isShown`). Only module rows count: a Core feature's
	 * row is never one of them, so the answer never asks a switch and cannot loop back to one.
	 */
	public static Boolean anyModulePresent(List<String> moduleNames) {
		Set<String> announced = null;
		for (String name : moduleNames == null ? new List<String>() : moduleNames) {
			if (installedOverride.containsKey(name)) {
				if (installedOverride.get(name)) {
					return true;
				}
				continue;
			}
			if (announced == null) {
				announced = announcedModules();
			}
			BarnCRM_Module__mdt row = catalogRow(name);
			Boolean here = row == null
				? announced.contains(name.toLowerCase())
				: !isCoreFeature(row) && isPresent(row, announced);
			if (here) {
				return true;
			}
		}
		return false;
	}

	/**
	 * Stands in for the shipped module catalog (`BarnCRM_Module__mdt`) in tests. The catalog
	 * says which editions offer each module and where its installer is; Core never installs
	 * anything, it only links to Salesforce's installer.
	 */
	@TestVisible
	private static List<BarnCRM_Module__mdt> catalogOverride;

	/** Stands in for the Giving probe in tests, whose answer otherwise depends on the org. */
	@TestVisible
	private static Boolean givingPresentOverride;

	/** One row of the module list Module Manager and the home page show. */
	public class ModuleInfo {
		@AuraEnabled
		public String name;
		/** The name shown to administrators, such as BarnCRM Giving (the catalog's label). */
		@AuraEnabled
		public String label;
		@AuraEnabled
		public Boolean present;
		/** The module's own app, where its Settings tab lives, or null when it has none yet. */
		@AuraEnabled
		public String appUrl;
		@AuraEnabled
		public String docsUrl;
		/** Salesforce's installer for this module, or null when it is here or not published. */
		@AuraEnabled
		public String installUrl;
		/**
		 * For a module that is not here, the modules its package needs that are not here
		 * either, by name shown, in install order (`Requires__c`); otherwise null.
		 */
		@AuraEnabled
		public String installFirst;
		/**
		 * True when only the Nonprofit Edition offers this module: the catalog names editions and
		 * the Standard edition (`Standard`) is not among them. False for Core and for a module
		 * both editions offer.
		 */
		@AuraEnabled
		public Boolean nonprofitOnly;
		/** True when the catalog marks the module as in beta (`Beta__c`); false for Core. */
		@AuraEnabled
		public Boolean beta;
		/** The content asset that is the module's logo (`Logo__c`), or null. */
		@AuraEnabled
		public String logo;
		/** The tab whose icon stands in for the logo (`Icon_Tab__c`), or null. */
		@AuraEnabled
		public String iconTab;
		/**
		 * For a module that is here, its everyday tabs (`Staff_Tabs__c`, for its app or BarnCRM
		 * Console) and its admin tabs (`Admin_Tabs__c`, for BarnCRM Admin Console), by label and comma
		 * separated, so an administrator can add them in App Manager after a package install;
		 * otherwise null.
		 */
		@AuraEnabled
		public String staffTabs;
		@AuraEnabled
		public String adminTabs;
	}

	/**
	 * True when the Giving package is installed. The package announcing itself with its own
	 * Setting Definition rows is the primary signal: it survives a namespace and
	 * cannot be imitated by an org's own object. The describe probe is the fallback, and is
	 * only trusted when both objects are there, so that an org with its own `Fund__c` and no
	 * appeal object is not mistaken for Giving.
	 */
	public static Boolean isGivingPresent() {
		return givingPresent(announcedModules());
	}

	/** The same, for a caller that has already read the announced modules. */
	private static Boolean givingPresent(Set<String> announced) {
		if (givingPresentOverride != null) {
			return givingPresentOverride;
		}
		if (announced.contains(MODULE_GIVING.toLowerCase())) {
			return true;
		}
		return objectExists(GIVING_FUND_OBJECT) && objectExists(GIVING_APPEAL_OBJECT);
	}

	/** True when the Import framework's staging object is in this org, so the Import tab is worth linking to. */
	public static Boolean isImportPresent() {
		return objectExists(IMPORT_BATCH_OBJECT);
	}

	/**
	 * Whether the modules only the Nonprofit Edition offers are listed where they are not
	 * installed (Home, Module Manager). Saved org-wide, asked in Getting Started's first step and
	 * changed in Module Manager; shown unless an administrator unticked it. It installs, removes
	 * and turns off nothing.
	 */
	public static Boolean showNonprofitModules() {
		return SettingsService.coreFlag(KEY_SHOW_NONPROFIT_MODULES);
	}

	/** The edition whose modules are offered: the Nonprofit Edition's while they are shown. */
	private static String offeredEdition() {
		return showNonprofitModules() ? EDITION_NONPROFIT : EDITION_STANDARD;
	}

	/** Salesforce's installer for a published version, or null when none is published. */
	private static String installUrl(String versionId) {
		if (String.isBlank(versionId) || !versionId.trim().startsWith('04t')) {
			return null;
		}
		return INSTALL_PATH + versionId.trim();
	}

	/**
	 * The published version Id for each package folder: the first valid one among the catalog
	 * rows that share the folder, so setting it on any one row of a package is enough. A folder
	 * with no valid Id is left out.
	 */
	private static Map<String, String> versionIdsByFolder(List<BarnCRM_Module__mdt> rows) {
		Map<String, String> byFolder = new Map<String, String>();
		for (BarnCRM_Module__mdt row : rows) {
			if (String.isBlank(row.Package_Folder__c) || byFolder.containsKey(row.Package_Folder__c)) {
				continue;
			}
			if (installUrl(row.Install_Version_Id__c) != null) {
				byFolder.put(row.Package_Folder__c, row.Install_Version_Id__c);
			}
		}
		return byFolder;
	}

	/**
	 * The BarnCRM packages this org is offered, each saying whether it is here: Core, then
	 * every module the catalog says the Standard Edition offers, the Nonprofit Edition's too
	 * while Show Nonprofit Modules is ticked, and any module that is already installed whatever
	 * the edition. A Core feature's row (folder `core`) is not a package, so it is left out.
	 */
	public static List<ModuleInfo> getModules() {
		Set<String> announced = announcedModules();
		String edition = offeredEdition();
		List<ModuleInfo> offered = new List<ModuleInfo>{
			module(new BarnCRM_Module__mdt(DeveloperName = MODULE_CORE, Package_Folder__c = 'core'), true, null, null)
		};
		List<BarnCRM_Module__mdt> rows = new List<BarnCRM_Module__mdt>();
		for (BarnCRM_Module__mdt row : catalog()) {
			if (!isCoreFeature(row)) {
				rows.add(row);
			}
		}
		Map<String, Boolean> presentByName = new Map<String, Boolean>();
		Map<String, String> labelByName = new Map<String, String>();
		for (BarnCRM_Module__mdt row : rows) {
			presentByName.put(row.DeveloperName, isPresent(row, announced));
			labelByName.put(row.DeveloperName, labelOf(row));
		}
		List<BarnCRM_Module__mdt> hereRows = new List<BarnCRM_Module__mdt>();
		for (BarnCRM_Module__mdt row : rows) {
			if (presentByName.get(row.DeveloperName)) {
				hereRows.add(row);
			}
		}
		Map<String, String> appIds = appIds(hereRows);
		Map<String, String> tabLabels = tabLabels(hereRows);
		Map<String, String> versionIds = versionIdsByFolder(rows);
		for (BarnCRM_Module__mdt row : rows) {
			Boolean present = presentByName.get(row.DeveloperName);
			if (present || offeredIn(row, edition)) {
				ModuleInfo info = module(row, present, appIds, versionIds);
				info.installFirst = present ? null : missing(row, presentByName, labelByName);
				info.staffTabs = present ? labelsOf(row.Staff_Tabs__c, tabLabels) : null;
				info.adminTabs = present ? labelsOf(row.Admin_Tabs__c, tabLabels) : null;
				offered.add(info);
			}
		}
		return offered;
	}

	/**
	 * The modules a module's package needs that are not here, by name shown and in the order
	 * `Requires__c` lists them, or null when none is missing. A key the catalog does not know
	 * is shown as it is written.
	 */
	private static String missing(
		BarnCRM_Module__mdt row,
		Map<String, Boolean> presentByName,
		Map<String, String> labelByName
	) {
		List<String> names = new List<String>();
		String required = row.Requires__c == null ? '' : row.Requires__c;
		for (String part : required.split(';')) {
			String key = part.trim();
			if (String.isBlank(key) || presentByName.get(key) == true) {
				continue;
			}
			names.add(labelByName.containsKey(key) ? labelByName.get(key) : key);
		}
		return names.isEmpty() ? null : String.join(names, ', ');
	}

	private static String labelOf(BarnCRM_Module__mdt row) {
		return String.isBlank(row.MasterLabel) ? row.DeveloperName : row.MasterLabel;
	}

	/**
	 * True when the module announced itself with Setting Definition rows, when the catalog
	 * names an object of its own that this package has, or, for Giving, when its probe says so.
	 */
	private static Boolean isPresent(BarnCRM_Module__mdt row, Set<String> announced) {
		String name = row.DeveloperName;
		if (isCoreFeature(row)) {
			return !FeatureSwitchService.catalogRowsOff().contains(name.toLowerCase());
		}
		if (announced.contains(name.toLowerCase())) {
			return true;
		}
		if (name == MODULE_GIVING && givingPresent(announced)) {
			return true;
		}
		return String.isNotBlank(row.Probe_Object__c) && objectExists(row.Probe_Object__c.trim());
	}

	/** True for the row of a Core feature (folder `core`), which is here while the feature is on. */
	private static Boolean isCoreFeature(BarnCRM_Module__mdt row) {
		return 'core'.equalsIgnoreCase(row.Package_Folder__c);
	}

	/** The catalog rows of the modules installed here, and of the Core features on, in catalog order. */
	public static List<BarnCRM_Module__mdt> installedCatalog() {
		Set<String> announced = announcedModules();
		List<BarnCRM_Module__mdt> here = new List<BarnCRM_Module__mdt>();
		for (BarnCRM_Module__mdt row : catalog()) {
			if (isPresent(row, announced)) {
				here.add(row);
			}
		}
		return here;
	}

	/**
	 * The catalog names of every area shipped in the same package as this one, itself first:
	 * uninstalling the package removes all of them together. Just itself for a Core feature,
	 * which no uninstall removes on its own.
	 */
	public static List<String> samePackage(String moduleName) {
		List<String> names = new List<String>{ moduleName };
		BarnCRM_Module__mdt own = catalogRow(moduleName);
		if (own == null || isCoreFeature(own) || String.isBlank(own.Package_Folder__c)) {
			return names;
		}
		for (BarnCRM_Module__mdt row : catalog()) {
			if (row.DeveloperName != moduleName && own.Package_Folder__c.equalsIgnoreCase(row.Package_Folder__c)) {
				names.add(row.DeveloperName);
			}
		}
		return names;
	}

	/** True when the catalog says an edition whose modules are offered here offers it. */
	public static Boolean isOffered(String moduleName) {
		return offeredIn(catalogRow(moduleName), offeredEdition());
	}

	/**
	 * True when the catalog row lists the given edition among those that offer it. A Core
	 * feature's row is never offered as a module: it comes with Core and is turned on in Settings.
	 */
	@TestVisible
	private static Boolean offeredIn(BarnCRM_Module__mdt row, String edition) {
		if (row == null || isCoreFeature(row) || String.isBlank(row.Editions__c) || String.isBlank(edition)) {
			return false;
		}
		for (String part : row.Editions__c.split(';')) {
			if (part.trim().equalsIgnoreCase(edition)) {
				return true;
			}
		}
		return false;
	}

	/**
	 * True when the catalog names at least one edition for the module and the Standard edition
	 * is not among them, so only the Nonprofit Edition offers it. Data driven: no module name.
	 */
	@TestVisible
	private static Boolean isNonprofitOnly(BarnCRM_Module__mdt row) {
		return row != null && String.isNotBlank(row.Editions__c) && !offeredIn(row, EDITION_STANDARD);
	}

	/** The shipped module catalog, lowest Sort Order first. */
	private static List<BarnCRM_Module__mdt> catalog() {
		List<BarnCRM_Module__mdt> rows = catalogOverride != null
			? catalogOverride
			: BarnCRM_Module__mdt.getAll().values();
		List<BarnCRM_Module__mdt> sorted = new List<BarnCRM_Module__mdt>();
		for (BarnCRM_Module__mdt row : rows) {
			Integer at = sorted.size();
			while (at > 0 && orderOf(sorted[at - 1]) > orderOf(row)) {
				at--;
			}
			if (at == sorted.size()) {
				sorted.add(row);
			} else {
				sorted.add(at, row);
			}
		}
		return sorted;
	}

	private static Decimal orderOf(BarnCRM_Module__mdt row) {
		return row.Sort_Order__c == null ? 1000 : row.Sort_Order__c;
	}

	private static BarnCRM_Module__mdt catalogRow(String name) {
		for (BarnCRM_Module__mdt row : catalog()) {
			if (row.DeveloperName == name) {
				return row;
			}
		}
		return null;
	}

	/**
	 * The first tab the catalog lists for this module in the admin apps, unprefixed, or null
	 * when it lists none: how Core opens a module's page without naming it.
	 */
	public static String firstAdminTab(String moduleName) {
		BarnCRM_Module__mdt row = catalogRow(moduleName);
		List<String> names = row == null ? new List<String>() : tabNames(row.Admin_Tabs__c);
		return names.isEmpty() ? null : names[0];
	}

	/** The modules that have shipped settings console rows naming themselves. */
	private static Set<String> announcedModules() {
		Set<String> names = new Set<String>();
		try {
			for (Setting_Definition__mdt definition : SettingDefinitionSelector.getAll()) {
				if (String.isNotBlank(definition.Module__c)) {
					names.add(definition.Module__c.trim().toLowerCase());
				}
			}
		} catch (Exception e) {
			ErrorLogger.log(e, 'BarnCRM module detection');
		}
		return names;
	}

	private static ModuleInfo module(
		BarnCRM_Module__mdt row,
		Boolean present,
		Map<String, String> appIds,
		Map<String, String> versionIds
	) {
		ModuleInfo info = new ModuleInfo();
		info.name = row.DeveloperName;
		info.label = labelOf(row);
		info.present = present;
		info.nonprofitOnly = isNonprofitOnly(row);
		info.beta = row.Beta__c == true;
		info.logo = String.isBlank(row.Logo__c) ? null : row.Logo__c.trim();
		info.iconTab = String.isBlank(row.Icon_Tab__c) ? null : row.Icon_Tab__c.trim();
		info.docsUrl = DOCS_BASE + row.Package_Folder__c + '/README.md';
		String versionId = versionIds != null && versionIds.containsKey(row.Package_Folder__c)
			? versionIds.get(row.Package_Folder__c)
			: row.Install_Version_Id__c;
		info.installUrl = present ? null : installUrl(versionId);
		info.appUrl = present && String.isNotBlank(row.App_Name__c) ? appUrl(row.App_Name__c.trim(), appIds) : null;
		return info;
	}

	/**
	 * The app's address by Id, which opens it however it is packaged; by name only when the
	 * app is not found (not installed, or not visible to the user). Lightning addresses an
	 * unmanaged app as `c__Name`, a managed one as `namespace__Name`.
	 */
	private static String appUrl(String appName, Map<String, String> appIds) {
		String appId = appIds == null ? null : appIds.get(appName);
		if (String.isNotBlank(appId)) {
			return APP_PATH + appId;
		}
		String prefix = NamespaceUtil.prefix();
		return APP_PATH + (String.isBlank(prefix) ? 'c__' : prefix) + appName;
	}

	/**
	 * Stands in for the app list in tests, by app developer name: the DurableId `AppDefinition`
	 * gives it. An empty map means no app is found.
	 */
	@TestVisible
	private static Map<String, String> appIdsOverride;

	/**
	 * The DurableIds Lightning addresses the apps these catalog rows name by, by
	 * developer name, from one `AppDefinition` query. Only an app in this package's namespace counts (none today), so another package's
	 * app with the same developer name is not picked up.
	 */
	private static Map<String, String> appIds(List<BarnCRM_Module__mdt> rows) {
		Map<String, String> found = new Map<String, String>();
		Set<String> names = new Set<String>();
		for (BarnCRM_Module__mdt row : rows) {
			if (String.isNotBlank(row.App_Name__c)) {
				names.add(row.App_Name__c.trim());
			}
		}
		if (names.isEmpty()) {
			return found;
		}
		if (appIdsOverride != null) {
			return appIdsOverride;
		}
		String namespace = NamespaceUtil.prefix().removeEnd('__');
		try {
			for (AppDefinition item : [
				SELECT DurableId, DeveloperName, NamespacePrefix
				FROM AppDefinition
				WHERE DeveloperName IN :names
				WITH USER_MODE
			]) {
				if ((item.NamespacePrefix == null ? '' : item.NamespacePrefix) == namespace) {
					found.put(item.DeveloperName, item.DurableId);
				}
			}
		} catch (Exception e) {
			ErrorLogger.log(e, 'BarnCRM module app links');
		}
		return found;
	}

	/** The entries in a catalog field, each `Name` or `Name:Label`, in the order written. */
	private static List<String> tabEntries(String field) {
		List<String> entries = new List<String>();
		for (String part : (field == null ? '' : field).split(';')) {
			if (String.isNotBlank(part)) {
				entries.add(part.trim());
			}
		}
		return entries;
	}

	/** The tab names in a catalog field, unprefixed, in the order written. */
	private static List<String> tabNames(String field) {
		List<String> names = new List<String>();
		for (String entry : tabEntries(field)) {
			names.add(entry.substringBefore(':').trim());
		}
		return names;
	}

	/**
	 * The tabs' labels, comma separated, or null when the field names none: the label an
	 * entry carries, else its object's, else its name with spaces.
	 */
	private static String labelsOf(String field, Map<String, String> tabLabels) {
		List<String> labels = new List<String>();
		for (String entry : tabEntries(field)) {
			String name = entry.substringBefore(':').trim();
			String written = entry.substringAfter(':').trim();
			labels.add(
				String.isNotBlank(written)
					? written
					: tabLabels.containsKey(name) ? tabLabels.get(name) : name.removeEnd('__c').replace('_', ' ')
			);
		}
		return labels.isEmpty() ? null : String.join(labels, ', ');
	}

	/** Stands in for the tab labels in tests, by unprefixed tab name. */
	@TestVisible
	private static Map<String, String> tabLabelsOverride;

	/**
	 * The labels of the object tabs these catalog rows name, by unprefixed name: an object
	 * tab is labelled with its object's plural label. A page tab, or an object not here, is
	 * left out, and its name stands in for its label (page tabs are named after their label).
	 */
	private static Map<String, String> tabLabels(List<BarnCRM_Module__mdt> rows) {
		if (tabLabelsOverride != null) {
			return tabLabelsOverride;
		}
		Map<String, String> found = new Map<String, String>();
		for (BarnCRM_Module__mdt row : rows) {
			List<String> names = tabNames(row.Staff_Tabs__c);
			names.addAll(tabNames(row.Admin_Tabs__c));
			for (String name : names) {
				Schema.SObjectType type = name.endsWith('__c') ? NamespaceUtil.packagedObjectType(name) : null;
				if (type != null) {
					found.put(name, type.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural());
				}
			}
		}
		return found;
	}

	private static Boolean objectExists(String objectName) {
		return resolveObject(objectName) != null;
	}

	/**
	 * The API name a BarnCRM object has in this org, with whatever prefix the package carries, or null when the package's object is not here. Another package's object
	 * with the same name, such as another package's `Fund__c`, does not count.
	 */
	public static String resolveObject(String unqualifiedName) {
		Schema.SObjectType type = NamespaceUtil.packagedObjectType(unqualifiedName);
		return type == null ? null : type.getDescribe(SObjectDescribeOptions.DEFERRED).getName();
	}
}
