/**
 * Which BarnCRM packages have run their setup steps, and Finish Setup for any that have not
 * (FS1).
 *
 * BarnCRM is installed as packages. Each package's post-install class runs its setup steps at
 * install and at every upgrade, and `scripts/org/deploy-packages.sh` runs the same steps in a
 * development org. Source copied into an org by hand runs none of them. So each post-install
 * class implements `ModuleSetup` and, at the end of its steps, adds its package's key to
 * `Modules_Setup_Run__c` (`markRan`). A package that is here, ships such a class and is not
 * listed is reported by Org Checkup and flagged on the Modules page, and Finish Setup runs that
 * class's steps, which are the install's own and safe to run twice.
 *
 * Found by convention, as `ModuleAccessSyncs` finds a module's sync, so Core names no module
 * class: the class named after the package's key (`Core`, or the module catalog's name)
 * followed by `PostInstall`. A package version from before FS1 has no class that implements
 * `ModuleSetup`, so it is never flagged; its next upgrade runs its steps and adds its key. That
 * is the backfill: an org that ran setup before this change keeps a clean report.
 *
 * An area whose install does nothing beyond the marker and its access sync ships no class of
 * its own (Payments, Portal Builder, Advanced Reporting, Migration Assistant): its package's
 * install handler calls `runDefault`, and Finish Setup runs the same two steps for any catalog
 * area that names permission sets and has no setup class.
 *
 * The marker holds one entry per package key.
 */
@NamespaceAccessible
public with sharing class ModuleSetups {
	/** The suffix after the package key that names its post-install class. */
	public static final String CLASS_SUFFIX = 'PostInstall';

	/** Core's key, which the module catalog does not list. */
	@NamespaceAccessible
	public static final String CORE = 'Core';

	/** The Org Checkup fix key of Finish Setup. */
	public static final String FIX_KEY = 'finishModuleSetup';

	private static final String MARKER_KEY = 'Modules_Setup_Run__c';
	/** The Error Log context of a setup step that failed; the Hub counts it as an install problem. */
	public static final String CONTEXT = 'ModuleSetups';

	/** Injected by Core's tests by package key, since no module is there to resolve. */
	@TestVisible
	private static Map<String, ModuleSetup> overrides = new Map<String, ModuleSetup>();

	/** Set by Core's tests to see no setup class beyond those injected. */
	@TestVisible
	private static Boolean noneForTest = false;

	/**
	 * Org Checkup asks only when a test does: Core's own post-install class is always here and
	 * a test org has run no setup, so every other test's report would carry the finding.
	 */
	@TestVisible
	private static Boolean checkInTests = false;

	/**
	 * Records that a package's setup steps have run. Bookkeeping, with no audit row. Never
	 * throws: an install must not fail over its marker.
	 */
	@NamespaceAccessible
	public static void markRan(String moduleKey) {
		try {
			if (String.isBlank(moduleKey)) {
				return;
			}
			String key = moduleKey.trim();
			List<String> entries = stored();
			for (String entry : entries) {
				if (entry.equalsIgnoreCase(key)) {
					return;
				}
			}
			entries.add(key);
			SettingsService.saveBookkeeping(new Map<String, Object>{ MARKER_KEY => String.join(entries, ',') });
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT);
		}
	}

	/**
	 * The install steps of an area with no setup class of its own: marks it as run, then gives
	 * the installer its admin sets and BarnCRM's roles its sets (queued). Never throws.
	 *
	 * @param moduleKey the area's catalog key, for example `Reporting`
	 * @param installerId the person to give the admin sets, or null for nobody
	 */
	@NamespaceAccessible
	public static void runDefault(String moduleKey, Id installerId) {
		markRan(moduleKey);
		ModuleAccessSyncs.setUp(moduleKey, installerId);
	}

	/** `runDefault` as a setup, for Finish Setup. */
	private class DefaultSetup implements ModuleSetup {
		private final String moduleKey;

		public DefaultSetup(String moduleKey) {
			this.moduleKey = moduleKey;
		}

		public void runSetup(Id installerId) {
			runDefault(moduleKey, installerId);
		}
	}

	/**
	 * The keys of the packages whose setup has run, lower case.
	 */
	@NamespaceAccessible
	public static Set<String> ran() {
		Set<String> keys = new Set<String>();
		for (String entry : stored()) {
			keys.add(entry.toLowerCase());
		}
		return keys;
	}

	private static List<String> stored() {
		List<String> keys = new List<String>();
		String value = SettingsState.text(MARKER_KEY);
		for (String part : String.isBlank(value) ? new List<String>() : value.split(',')) {
			if (String.isNotBlank(part)) {
				// A marker written with a revision ("Giving:2") still counts as that key.
				keys.add(part.trim().substringBefore(':'));
			}
		}
		return keys;
	}

	/**
	 * True when a package that is here never ran its setup: it ships setup steps and its key is
	 * not in `ranKeys` (from `ran()`).
	 */
	public static Boolean isPending(String moduleKey, Set<String> ranKeys) {
		return String.isNotBlank(moduleKey) &&
			!ranKeys.contains(moduleKey.toLowerCase()) &&
			setupFor(moduleKey) != null;
	}

	/** The packages here whose setup never ran, Core first, in the Module Manager's order. */
	public static List<ModuleDetectionService.ModuleInfo> pending() {
		List<ModuleDetectionService.ModuleInfo> found = new List<ModuleDetectionService.ModuleInfo>();
		Set<String> ranKeys = ran();
		for (ModuleDetectionService.ModuleInfo info : ModuleDetectionService.getModules()) {
			if (info.present == true && isPending(info.name, ranKeys)) {
				found.add(info);
			}
		}
		return found;
	}

	/** The names shown of those packages: what the Org Checkup finding and its fix name. */
	public static List<String> pendingLabels() {
		List<String> labels = new List<String>();
		for (ModuleDetectionService.ModuleInfo info : pending()) {
			labels.add(info.label);
		}
		return labels;
	}

	/**
	 * Finish Setup: runs the setup steps of each named package that is here, Core first, as its
	 * install would, with the person pressing it standing in for the installer, then marks it.
	 * Safe to run twice. A name that is not a package here with setup steps is refused before
	 * anything runs. The caller checks Manage BarnCRM Settings.
	 *
	 * @param moduleKeys package keys, such as Core or Giving
	 * @return the names shown of the packages whose steps ran
	 */
	public static List<String> finish(List<String> moduleKeys) {
		Set<String> wanted = new Set<String>();
		for (String key : moduleKeys == null ? new List<String>() : moduleKeys) {
			if (String.isNotBlank(key)) {
				wanted.add(key.trim());
			}
		}
		List<ModuleDetectionService.ModuleInfo> toRun = new List<ModuleDetectionService.ModuleInfo>();
		for (ModuleDetectionService.ModuleInfo info : ModuleDetectionService.getModules()) {
			if (info.present == true && wanted.contains(info.name) && setupFor(info.name) != null) {
				wanted.remove(info.name);
				toRun.add(info);
			}
		}
		if (!wanted.isEmpty() || toRun.isEmpty()) {
			throw new ModuleManagerService.ModuleManagerException(
				BarnHelp.text('Core', 'Core_ModuleManager_UnknownModuleError')
			);
		}
		List<String> done = new List<String>();
		// Every package's settings go in one store deployment, sent last: a store save is a setup
		// operation, so a record a later package wrote after it would be refused (mixed DML).
		// Each package is marked once the settings are in effect, so a refused save leaves it here.
		SettingsService.collectSaves();
		try {
			for (ModuleDetectionService.ModuleInfo info : toRun) {
				setupFor(info.name).runSetup(UserInfo.getUserId());
				SettingsService.markRanWhenSaved(info.name);
				done.add(info.label);
			}
			try {
				SettingsService.sendCollected();
			} catch (Exception refused) {
				// The records stay written; the packages waiting on the save stay pending.
				ErrorLogger.log(refused, CONTEXT);
			}
		} finally {
			SettingsService.stopCollecting();
		}
		return done;
	}

	/** Finish Setup from Org Checkup: the packages named as the finding shows them. */
	public static List<String> finishByLabel(List<String> labels) {
		List<String> keys = new List<String>();
		for (ModuleDetectionService.ModuleInfo info : pending()) {
			if (labels != null && labels.contains(info.label)) {
				keys.add(info.name);
			}
		}
		return finish(keys);
	}

	/**
	 * The package's setup, or null when this version of it ships none Core can run. An area
	 * with no class of its own whose catalog row names permission sets gets `runDefault`.
	 */
	private static ModuleSetup setupFor(String moduleKey) {
		if (overrides.containsKey(moduleKey)) {
			return overrides.get(moduleKey);
		}
		if (noneForTest == true) {
			return null;
		}
		try {
			Type setupType = NamespaceUtil.resolveType(moduleKey + CLASS_SUFFIX);
			if (setupType == null) {
				return ModuleExtensions.modulesWithAccess().contains(moduleKey) ? new DefaultSetup(moduleKey) : null;
			}
			Object candidate = setupType.newInstance();
			return candidate instanceof ModuleSetup ? (ModuleSetup) candidate : null;
		} catch (Exception cannotBuild) {
			ErrorLogger.log(cannotBuild, CONTEXT);
			return null;
		}
	}

	/**
	 * The Org Checkup finding: packages here whose setup never ran, with Finish Setup as its
	 * fix. Asked only for a viewer who may manage settings, who alone can press it.
	 */
	public class SetupCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			if (Test.isRunningTest() && checkInTests != true) {
				return null;
			}
			List<String> names = pendingLabels();
			if (names.isEmpty()) {
				return null;
			}
			List<Object> values = new List<Object>{ String.valueOf(names.size()), String.join(names, ', ') };
			return new HealthCheckService.Finding(
					'module_setup_not_run',
					HealthCheckService.forCount(
						names.size(),
						System.Label.Core_ModuleSetup_FindingTitleOne,
						System.Label.Core_ModuleSetup_FindingTitle,
						values
					),
					String.format(BarnHelp.text('Core', 'Core_ModuleSetup_FindingDetail'), values),
					HealthCheckService.SEVERITY_WARNING,
					HealthCheckService.CATEGORY_SETTINGS
				)
				.withScope(names)
				.withFix(System.Label.Core_ModuleSetup_FinishButton, HealthCheckService.FIX_ACTION_PREFIX + FIX_KEY);
		}
	}
}
