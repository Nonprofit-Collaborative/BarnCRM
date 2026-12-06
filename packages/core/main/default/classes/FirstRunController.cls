/**
 * First-run setup: the window in front of BarnCRM Home and BarnCRM Settings until it
 * is finished. It shows while no edition is saved; finishing saves one, so the window cannot
 * come back. An administrator picks the edition and the switches to turn on in one step (each
 * stays an ordinary setting, turned on or off again in BarnCRM Settings); anyone else is told
 * an administrator needs to finish. It installs no module.
 */
public with sharing class FirstRunController {
	private static final String ERROR_CONTEXT = 'FirstRunController';

	/** Whether the window shows, who may finish it, and what it offers. */
	public class FirstRunState {
		@AuraEnabled
		public Boolean needsSetup;
		@AuraEnabled
		public Boolean canFinish;
		@AuraEnabled
		public String recommendedSuite;
		@AuraEnabled
		public List<FeatureController.FeatureRow> features;
	}

	/** The window's state. Not cacheable: it changes the moment setup finishes. */
	@AuraEnabled
	public static FirstRunState getState() {
		try {
			return state();
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			throw UserErrors.message(BarnHelp.text('Core', 'Core_FirstRun_LoadError'));
		}
	}

	/**
	 * Saves the edition and turns on the ticked switches, in one transaction: if either fails,
	 * the thrown error rolls both back and the window stays. A switch already on stays on, and
	 * one that cannot be turned on yet (its row says why) is left off rather than failing the
	 * save.
	 */
	@AuraEnabled
	public static FirstRunState finish(String suite, List<String> featureKeys) {
		if (!BarnCRMPermissions.canManageSettings()) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_Settings_PermissionRequiredError'));
		}
		String chosen = knownSuite(suite);
		try {
			SetupAssistantService.ensureStarted();
			// The edition and the switches are store saves, setup operations: sent together
			// after the automation switch records turning switches on writes, which would be
			// refused after them (mixed DML). Each reads back at once.
			SettingsService.collectSaves();
			try {
				SettingsService.saveValues(new Map<String, Object>{ 'Suite__c' => chosen });
				FeatureSwitchService.turnOn(allowed(featureKeys));
				startJobs();
				SettingsService.sendCollected();
			} finally {
				SettingsService.stopCollecting();
			}
			// The step "Add the standard activity actions to BarnCRM layouts": queued, so
			// the layout deployment runs where no record was written. Never throws.
			LayoutActivityActions.startQuietly();
			// An install cannot remove profile grants (it runs as the install user), so
			// Finish Setup does, as the administrator. Never throws.
			ProfilePermissionCleanup.startQuietly();
			return state();
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			throw UserErrors.message(BarnHelp.text('Core', 'Core_FirstRun_SaveError'));
		}
	}

	/** The ticked keys that can be turned on now: a switch that waits is left out. */
	private static Set<String> allowed(List<String> featureKeys) {
		Set<String> keys = new Set<String>();
		for (String key : featureKeys == null ? new List<String>() : featureKeys) {
			if (FeatureSwitchService.blockedReason(key) == null) {
				keys.add(key);
			}
		}
		return keys;
	}

	/**
	 * Gives the account tab set to everyone holding a BarnCRM role, and schedules the nightly
	 * run, whose access step catches people given a role later. Neither step throws: the sync
	 * logs its own failure, and a run that cannot be scheduled is logged and listed by Org
	 * Checkup.
	 */
	private static void startJobs() {
		TabAccessService.requestSync();
		if (Test.isRunningTest() && !startNightlyInTests) {
			return;
		}
		try {
			NightlyJobs.start();
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
		}
	}

	/** Test seam: true lets a test see the nightly run started. */
	@TestVisible
	private static Boolean startNightlyInTests = false;

	private static FirstRunState state() {
		FirstRunState model = new FirstRunState();
		model.needsSetup = ModuleDetectionService.chosenSuite() == null;
		model.canFinish = BarnCRMPermissions.canManageSettings();
		if (model.needsSetup && model.canFinish) {
			model.recommendedSuite = SetupAssistantService.recommendedSuite();
			model.features = FeatureController.rows();
		} else {
			model.features = new List<FeatureController.FeatureRow>();
		}
		return model;
	}

	private static String knownSuite(String suite) {
		String chosen = suite == null ? '' : suite.trim();
		if (chosen != ModuleDetectionService.SUITE_STANDARD && chosen != ModuleDetectionService.SUITE_NONPROFIT) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SuiteChoice_UnknownSuiteError'));
		}
		return chosen;
	}
}
