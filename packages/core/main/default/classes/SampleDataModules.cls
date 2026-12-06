/**
 * The module sample data sets installed in this org, in load order.
 *
 * Core names each module's implementation as a string and resolves it with `Type.forName`,
 * which is the package's cross-package mechanism for calling into a package Core cannot compile
 * against. A module that is not installed simply does not resolve, and every caller here
 * copes with the empty list.
 *
 * Loading is one module at a time on purpose. Core's stage batch finishes by starting the
 * first module, and each module's own load finishes by calling `startAfter` with its name,
 * which starts the module after it (the order of MODULE_CLASS_NAMES below; Logic Models
 * follows Programs because its models name the Programs sample programs), so a module never
 * needs to know which modules come after it. A module runs its stages through
 * SampleDataStageBatch (see SampleDataStages), because a queueable chain stops after five
 * jobs in Developer Edition, trial and scratch orgs.
 */
@NamespaceAccessible
public with sharing class SampleDataModules {
	/**
	 * Module sample data sets in load order: a JSON static resource of this name that Core
	 * loads (SampleDataFile), or a class of this name that is public, `@NamespaceAccessible`,
	 * has a no-argument constructor, and implements SampleDataModule.
	 */
	private static final List<String> MODULE_CLASS_NAMES = new List<String>{
		'CoreSampleData',
		'GivingSampleData',
		'VolunteersSampleData',
		'ProgramsSampleData',
		'LogicModelsSampleData',
		'FundersSampleData',
		'EventsSampleData',
		'MembershipsSampleData',
		'ScholarshipsSampleData',
		'ProjectsSampleData',
		'CorporateHubSampleData',
		'FormsSampleData',
		'PortalSampleData'
	};

	/**
	 * Sample sets of a Core feature, by set, with the feature (`FeatureSwitchService`) that
	 * must be on for the set to load: a feature that is off has no tabs to show its records.
	 */
	private static final Map<String, String> FEATURE_OF_SET = new Map<String, String>{
		'CorporateHubSampleData' => FeatureSwitchService.GOVERNANCE_HUB
	};

	/** Injected by the tests, which have no other package to resolve a real module from. */
	@NamespaceAccessible
	@TestVisible
	public static List<SampleDataModule> moduleOverride;

	/** One module sample set's own number, as the status card shows it. */
	@NamespaceAccessible
	public class ModuleCount {
		/** The module's stable name, for example 'Giving'. */
		@AuraEnabled
		public String name;
		/** The module's own wording for what the number counts, for example 'Gifts'. */
		@AuraEnabled
		public String label;
		@AuraEnabled
		public Integer recordCount;
	}

	/** Each class looked up so far this transaction, null when it is not installed. */
	private static Map<String, SampleDataModule> found = new Map<String, SampleDataModule>();

	/**
	 * Every module sample data set this org actually has, in load order, that loads now. A Core
	 * feature's set (`FEATURE_OF_SET`) loads only while its feature is on, so turning the feature
	 * on is what lets its sample records load.
	 */
	public static List<SampleDataModule> installed() {
		return sets(false);
	}

	/**
	 * Every module sample data set this org actually has, in load order, a Core feature's set
	 * included while its feature is off: what the removal and the counts walk, so sample records
	 * loaded while a feature was on are still counted and removed after it is turned off.
	 */
	@TestVisible
	private static List<SampleDataModule> present() {
		return sets(true);
	}

	private static List<SampleDataModule> sets(Boolean includeFeaturesOff) {
		if (moduleOverride != null) {
			return moduleOverride;
		}
		List<SampleDataModule> modules = new List<SampleDataModule>();
		if (!found.keySet().containsAll(MODULE_CLASS_NAMES)) {
			// One query for every module's file, not one per module.
			SampleDataFile.preload(MODULE_CLASS_NAMES);
		}
		for (String className : MODULE_CLASS_NAMES) {
			if (
				!includeFeaturesOff &&
				FEATURE_OF_SET.containsKey(className) &&
				!FeatureSwitchService.isOn(FEATURE_OF_SET.get(className))
			) {
				continue;
			}
			if (!found.containsKey(className)) {
				found.put(className, resolve(className));
			}
			SampleDataModule module = found.get(className);
			if (module != null) {
				modules.add(module);
			}
		}
		return modules;
	}

	/** Starts the first installed module's load, if there is one. */
	public static void startFirst() {
		start(0);
	}

	/**
	 * Starts the module that loads after the named one. Called by a module's own last job,
	 * so the chain carries on without Core knowing which modules exist.
	 */
	@NamespaceAccessible
	public static void startAfter(String moduleName) {
		List<SampleDataModule> modules = installed();
		for (Integer index = 0; index < modules.size(); index++) {
			if (modules[index].moduleName() == moduleName) {
				start(index + 1);
				return;
			}
		}
	}

	/**
	 * Starts the removal with the last installed module, or with Core's own when there is none.
	 * Modules go in the reverse of their load order, and Core's records last, because a
	 * module's records point at the ones loaded before them. A Core feature's set is removed
	 * whether the feature is on or off.
	 */
	@NamespaceAccessible
	public static void startRemoval() {
		removeFrom(present().size() - 1);
	}

	/**
	 * Starts the removal of the module before the named one, or Core's own once none is left.
	 * Called by a module removal's own last stage, so Core does not need to know which modules
	 * exist.
	 */
	@NamespaceAccessible
	public static void removeAfter(String moduleName) {
		List<SampleDataModule> modules = present();
		for (Integer index = 0; index < modules.size(); index++) {
			if (modules[index].moduleName() == moduleName) {
				removeFrom(index - 1);
				return;
			}
		}
	}

	private static void removeFrom(Integer index) {
		if (index < 0) {
			// Core's own records go last.
			SampleDataRemoveBatch.startRemoval(new SampleDataRemoveStages());
			return;
		}
		present()[index].enqueueRemove();
	}

	/**
	 * One count per installed module, for the status card. A Core feature's set that is off is
	 * counted only while it still has records.
	 */
	@NamespaceAccessible
	public static List<ModuleCount> counts() {
		Set<String> loading = new Set<String>();
		for (SampleDataModule module : installed()) {
			loading.add(module.moduleName());
		}
		List<ModuleCount> counts = new List<ModuleCount>();
		for (SampleDataModule module : present()) {
			ModuleCount count = new ModuleCount();
			count.name = module.moduleName();
			count.label = module.countLabel();
			count.recordCount = module.countLoaded();
			if (loading.contains(count.name) || (count.recordCount != null && count.recordCount > 0)) {
				counts.add(count);
			}
		}
		return counts;
	}

	/**
	 * True while any installed module still has sample records, for example ones its removal
	 * kept because the organization's own records point at them, or a Core feature's set loaded
	 * before the feature was turned off.
	 */
	public static Boolean anyHasSampleRecords() {
		for (SampleDataModule module : present()) {
			if (module.hasSampleRecords() == true) {
				return true;
			}
		}
		return false;
	}

	/** Starts the module at this place in the load order, or ends the load when none is left. */
	private static void start(Integer index) {
		List<SampleDataModule> modules = installed();
		if (index >= modules.size()) {
			// The load has ended. Start the Rollup Queue for any totals of the people and gifts
			// it saved that are still pending; it starts nothing when none are, and
			// there is none without the Rollup Builder module.
			RollupEngineExtension engine = RollupEngineExtensions.find();
			if (engine != null) {
				engine.startQueuedRecalculation();
			}
			SampleDataLoader.notifyLoadFinished();
			return;
		}
		if (index < 0) {
			return;
		}
		modules[index].enqueueLoad();
	}

	/**
	 * One module class as an instance, or null when the package is not installed, the class
	 * is not reachable, or it does not implement the interface. A module that is not installed
	 * is not an error: an org without Giving is the ordinary case. One that cannot be built,
	 * or is the wrong shape, is logged, because it means a package shipped a broken module.
	 */
	@TestVisible
	private static SampleDataModule resolve(String className) {
		SampleDataModule module = (SampleDataModule) NamespaceUtil.build(
			className,
			SampleDataModule.class,
			'SampleDataModules.resolve'
		);
		// A module that ships its set as JSON has a static resource of that name instead,
		// which Core loads itself.
		return module != null ? module : SampleDataFile.find(className);
	}
}
