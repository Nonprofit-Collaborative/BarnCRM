/**
 * Core's access sync for every module: gives each module's permission sets to the holders of the Core permission sets and of
 * the BarnCRM roles (permission set groups) its catalog row names (`ModuleExtensions`), a slice
 * at a time through `TabAccessService`, then runs the module's `ModuleAccessStep` when it
 * registers one. A settings save that turns a module on in the Module Manager, or turns
 * Governance Hub on, asks once the save is in effect (`SettingsService.afterSaved`); the Access
 * page and the nightly run's access step (`TabAccessService.step`) ask for every installed one. A
 * module's install asks through `setUp`, which first gives the installer the module's admin sets.
 *
 * It only gives, never takes away: a set may also be given by hand. It does nothing while the
 * module is turned off. A permission set assignment is a setup object write, so every pass is
 * queued and never shares a transaction with the record writes of an install or Turn on (mixed
 * DML). A request for several modules queues one job that walks them in turn (`AllJob`), so it
 * is safe inside another queued job, which may queue only one. Nothing here throws: a failure is
 * logged and the nightly run tries again.
 */
@NamespaceAccessible
public with sharing class ModuleAccessSyncs {
	/** The Core permission set whose holders, and the installer, get a module's admin sets. */
	private static final String CORE_ADMIN_SET = 'BarnCRM_Admin';

	/** Assignments one pass gives across every set, inside the 10,000 DML rows. */
	private static final Integer ROWS_PER_PASS = 9000;

	/** The most one pass gives for one set. */
	private static final Integer MOST_PER_SET = 5000;

	private static final String WALK_CONTEXT = 'ModuleAccessSyncs.walk';

	/** The name of the one-time job that carries a walk on past the chain depth limit. */
	private static final String RESTART_JOB_NAME = 'BarnCRM Module Access Sync';

	/**
	 * The chain depth a walk stops queuing at when the chain has no depth of its own: the lowest
	 * the platform sets on any org (five, in Developer Edition, trial and scratch orgs).
	 */
	private static final Integer LOWEST_CHAIN_DEPTH = 5;

	/** Set by a test: the depth of the running job in its chain. */
	@TestVisible
	private static Integer stackDepthForTest;

	/**
	 * Whether this job is as deep in its chain as the platform lets a chain go, so a job it
	 * queued would be refused with "Maximum stack depth has been reached".
	 */
	@TestVisible
	private static Boolean atChainDepthLimit() {
		// The platform throws when asked about the depth outside a queued job.
		Boolean queued = System.isQueueable();
		Integer depth = stackDepthForTest != null
			? stackDepthForTest
			: (queued ? AsyncInfo.getCurrentQueueableStackDepth() : null);
		if (depth == null) {
			return false;
		}
		Integer limitDepth = queued && AsyncInfo.hasMaxStackDepth()
			? AsyncInfo.getMaximumQueueableStackDepth()
			: LOWEST_CHAIN_DEPTH;
		return depth >= limitDepth;
	}

	/**
	 * Carries the rest of a walk on a minute from now in a one-time scheduled job, which starts a
	 * new chain. Returns the job's trigger Id.
	 */
	@TestVisible
	private static Id scheduleRestart(AllJob next) {
		Datetime runAt = System.now().addMinutes(1);
		return ScheduledJobSelector.schedule(
			RESTART_JOB_NAME + ' ' + runAt.getTime(),
			runAt.format('s m H d M \'?\' yyyy'),
			new WalkRestart(next)
		);
	}

	/**
	 * The one-time job that queues the rest of a walk in a new chain, then removes its own
	 * trigger so a spent job does not hold one of the org's 100 scheduled jobs.
	 */
	public with sharing class WalkRestart implements Schedulable {
		private final AllJob next;

		public WalkRestart(AllJob next) {
			this.next = next;
		}

		public void execute(SchedulableContext context) {
			try {
				AsyncStarter.queue(next, WALK_CONTEXT);
			} catch (Exception e) {
				ErrorLogger.log(e, WALK_CONTEXT);
			}
			if (context != null) {
				try {
					ScheduledJobSelector.abort(context.getTriggerId());
				} catch (Exception e) {
					ErrorLogger.log(e, WALK_CONTEXT);
				}
			}
		}
	}

	/** The module keys asked for this transaction, for tests. */
	@TestVisible
	private static List<String> requested = new List<String>();

	/** How many walks this transaction queued, for tests. */
	@TestVisible
	private static Integer walksQueued = 0;

	/** Queues the named module's sync, when its catalog row names sets. Never throws. */
	@NamespaceAccessible
	public static void requestFor(String moduleName) {
		if (String.isBlank(moduleName)) {
			return;
		}
		for (String key : ModuleExtensions.modulesWithAccess()) {
			if (key.equalsIgnoreCase(moduleName)) {
				requestWalk(false, new List<String>{ key }, null, null);
			}
		}
	}

	/**
	 * Queues the sync of every installed module whose catalog row names sets, as one job that
	 * walks them in turn. Never throws.
	 */
	public static void requestAll() {
		requestAll(false);
	}

	/**
	 * As `requestAll`, with the account tab sync first when `withTabs` is true: what the nightly
	 * access step queues, as its one job. Never throws.
	 */
	public static void requestAll(Boolean withTabs) {
		requestWalk(withTabs, installedWithAccess(), null, null);
	}

	/**
	 * Queues one job that runs the account tab sync when `withTabs` is true, then each named
	 * module's sync in turn, giving `installerId` the admin sets of the module `installerKey`
	 * first. Queues nothing when there is nothing to do. Never throws.
	 */
	public static void requestWalk(Boolean withTabs, List<String> moduleKeys, String installerKey, Id installerId) {
		if (!withTabs && moduleKeys.isEmpty()) {
			return;
		}
		requested.addAll(moduleKeys);
		walksQueued++;
		try {
			AsyncStarter.queue(new AllJob(withTabs, moduleKeys, 0, installerKey, installerId), WALK_CONTEXT);
		} catch (Exception e) {
			ErrorLogger.log(e, WALK_CONTEXT);
		}
	}

	/**
	 * The installed modules whose catalog row names sets, in catalog order: a module whose
	 * package is not in this org has no sets to give.
	 */
	@TestVisible
	private static List<String> installedWithAccess() {
		List<String> keys = new List<String>();
		for (String key : ModuleExtensions.modulesWithAccess()) {
			if (ModuleDetectionService.isInstalled(key)) {
				keys.add(key);
			}
		}
		return keys;
	}

	/**
	 * What a module's install runs: gives the installer the module's admin sets (those its
	 * catalog row gives BarnCRM Admin holders), unless they hold them already, then queues the
	 * sync, which then skips the installer. With no installer, only the sync. The Core tools
	 * that serve this module and are on (Payments for a module that charges,
	 * `FeatureSwitchService.catalogRowsServing`) are synced in the same job, since they show from
	 * this install on. Never throws.
	 *
	 * @param moduleKey the module's catalog key, for example `Programs`
	 * @param installerId the person to give the admin sets, or null for nobody
	 */
	@NamespaceAccessible
	public static void setUp(String moduleKey, Id installerId) {
		if (String.isBlank(moduleKey)) {
			return;
		}
		List<String> companions = new List<String>();
		try {
			companions = FeatureSwitchService.catalogRowsServing(moduleKey);
		} catch (Exception e) {
			ErrorLogger.log(e, WALK_CONTEXT);
		}
		if (installerId == null && companions.isEmpty()) {
			requestFor(moduleKey);
			return;
		}
		List<String> keys = new List<String>{ moduleKey };
		keys.addAll(companions);
		requestWalk(false, keys, installerId == null ? null : moduleKey, installerId);
	}

	/**
	 * One slice of each of the module's sets now, then its own step. Returns true when more is
	 * left. Nothing while the module is turned off, or while a Core tool's switch is off.
	 */
	@NamespaceAccessible
	public static Boolean syncOnce(String moduleKey) {
		String key = moduleKey.toLowerCase();
		if (ModuleManagerService.turnedOff().contains(key) || FeatureSwitchService.catalogRowsOff().contains(key)) {
			return false;
		}
		Map<String, List<String>> bySet = ModuleExtensions.setsByPermissionSet(moduleKey);
		Map<String, List<String>> byRole = ModuleExtensions.setsByRole(moduleKey);
		Integer slice = Math.min(MOST_PER_SET, ROWS_PER_PASS / Math.max(1, bySet.size() + byRole.size()));
		String context = moduleKey + 'AccessSync';
		Boolean more = false;
		for (String setName : bySet.keySet()) {
			Boolean left = TabAccessService.giveToHolders(setName, bySet.get(setName), slice, context);
			more = more || left;
		}
		for (String setName : byRole.keySet()) {
			Boolean left = TabAccessService.giveToGroupHolders(setName, byRole.get(setName), slice, context);
			more = more || left;
		}
		try {
			ModuleAccessStep step = (ModuleAccessStep) ModuleExtensions.forModule(ModuleAccessStep.class, moduleKey);
			if (step != null) {
				step.afterSync();
			}
		} catch (Exception e) {
			ErrorLogger.log(e, context);
		}
		return more;
	}

	/** The module's admin sets: those its catalog row gives BarnCRM Admin holders. */
	@NamespaceAccessible
	public static List<String> adminSets(String moduleKey) {
		List<String> sets = new List<String>();
		Map<String, List<String>> bySet = ModuleExtensions.setsByPermissionSet(moduleKey);
		for (String setName : bySet.keySet()) {
			if (bySet.get(setName).contains(CORE_ADMIN_SET)) {
				sets.add(setName);
			}
		}
		return sets;
	}

	/** Gives the installer each admin set they do not hold yet, in system mode. Never throws. */
	private static void giveInstaller(String moduleKey, Id installerId) {
		String context = moduleKey + 'PostInstall.grantInstallerAccess';
		for (String setName : adminSets(moduleKey)) {
			try {
				PermissionSet permissionSet = SetupObjectSelector.permissionSet(setName);
				if (
					permissionSet == null ||
					[
						SELECT COUNT()
						FROM PermissionSetAssignment
						WHERE AssigneeId = :installerId AND PermissionSetId = :permissionSet.Id
						WITH SYSTEM_MODE
					] > 0
				) {
					continue;
				}
				Database.SaveResult saved = Database.insert(
					new PermissionSetAssignment(AssigneeId = installerId, PermissionSetId = permissionSet.Id),
					false,
					AccessLevel.SYSTEM_MODE
				);
				// A duplicate means another job gave it a moment before: what was wanted.
				for (Database.Error error : saved.getErrors()) {
					if (error.getStatusCode() != StatusCode.DUPLICATE_VALUE) {
						ErrorLogger.logMessage(error.getMessage(), context, ErrorLogger.SEVERITY_WARNING);
					}
				}
			} catch (Exception e) {
				ErrorLogger.log(e, context);
			}
		}
	}

	/**
	 * One queued pass for a module, giving the installer first when there is one: a walk of that
	 * one module (`AllJob`), which queues itself again while more is left.
	 */
	@NamespaceAccessible
	public with sharing class Job implements Queueable {
		private final String moduleKey;
		private final Id installerId;

		@NamespaceAccessible
		public Job(String moduleKey, Id installerId) {
			this.moduleKey = moduleKey;
			this.installerId = installerId;
		}

		@NamespaceAccessible
		public void execute(QueueableContext jobContext) {
			new AllJob(false, new List<String>{ moduleKey }, 0, moduleKey, installerId).execute(jobContext);
		}
	}

	/**
	 * One step of a walk (`requestWalk`): a slice of the account tab sets while they are asked
	 * for and left, otherwise a slice of the next module's sets. One step a job keeps each job
	 * inside the DML rows a slice is sized for. It queues the job for what is left, at most one,
	 * so the walk is safe to start from inside another queued job, such as the nightly run's.
	 */
	public with sharing class AllJob implements Queueable {
		private final Boolean withTabs;
		private final List<String> moduleKeys;
		private final Integer position;
		private final String installerKey;
		private final Id installerId;

		/** The job for what was left after this one ran, for the tests: a test cannot chain jobs. */
		@TestVisible
		private AllJob following;

		/** Starts at `position` in `moduleKeys` (never null), after the tabs when `withTabs`. */
		public AllJob(
			Boolean withTabs,
			List<String> moduleKeys,
			Integer position,
			String installerKey,
			Id installerId
		) {
			this.withTabs = withTabs;
			this.moduleKeys = moduleKeys;
			this.position = position;
			this.installerKey = installerKey;
			this.installerId = installerId;
		}

		public void execute(QueueableContext jobContext) {
			try {
				following = step();
				// A test cannot chain one queued job from another. Past the chain depth limit the
				// rest starts a new chain from a scheduled job instead.
				if (following != null && !Test.isRunningTest()) {
					if (atChainDepthLimit()) {
						scheduleRestart(following);
					} else {
						System.enqueueJob(following);
					}
				}
			} catch (Exception e) {
				ErrorLogger.log(e, WALK_CONTEXT);
			}
		}

		/** Runs one step and answers the job for what is left, or null when nothing is. */
		private AllJob step() {
			Boolean tabsLeft = withTabs && TabAccessService.syncNow();
			Integer at = position;
			Id installer = installerId;
			if (!withTabs && at < moduleKeys.size()) {
				String moduleKey = moduleKeys[at];
				if (installer != null && moduleKey.equalsIgnoreCase(installerKey)) {
					giveInstaller(moduleKey, installer);
					installer = null;
				}
				if (!syncOnce(moduleKey)) {
					at++;
				}
			}
			return tabsLeft || at < moduleKeys.size()
				? new AllJob(tabsLeft, moduleKeys, at, installerKey, installer)
				: null;
		}
	}
}
