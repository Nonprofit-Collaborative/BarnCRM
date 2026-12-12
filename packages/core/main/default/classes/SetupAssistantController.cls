/**
 * Getting Started's Apex surface: what the steps show, and what they save. Everything a step
 * needs to render is in one call, so the checklist opens on the step Maria stopped at without
 * a chain of round trips. A step's fields, Core's or a module's, are saved by one method that
 * accepts only the keys that step declares.
 *
 * Every method that changes something checks the `Manage_BarnCRM_Settings` custom
 * permission first, logs what went wrong, and returns a message Maria can act on.
 */
public with sharing class SetupAssistantController {
	private static final String ERROR_CONTEXT = 'Getting Started';

	/**
	 * The Hidden setting the settings save check writes. Its value is only the moment of the
	 * last check: what matters is whether Salesforce accepted the save.
	 */
	@TestVisible
	private static final String SAVE_CHECK_KEY = 'Getting_Started_Save_Check__c';

	/** Everything Getting Started needs to draw itself. */
	public class SetupState {
		@AuraEnabled
		public Boolean canEdit;
		@AuraEnabled
		public List<SetupAssistantService.Step> steps;
		@AuraEnabled
		public Integer stepsCompleted;
		@AuraEnabled
		public Integer stepsTotal;
		@AuraEnabled
		public Boolean isComplete;
		@AuraEnabled
		public Integer elapsedMinutes;
		@AuraEnabled
		public StartModel start;
		@AuraEnabled
		public HouseholdsModel households;
		@AuraEnabled
		public List<AccessService.Role> roles;
		@AuraEnabled
		public Boolean importAvailable;
	}

	/** What Turn On BarnCRM asks: whether the nonprofit modules show, and the switches to turn on. */
	public class StartModel {
		@AuraEnabled
		public Boolean showNonprofitModules;
		@AuraEnabled
		public List<FeatureController.FeatureRow> features;
	}

	/** What the Households step shows: what detection found, and the way of belonging in force. */
	public class HouseholdsModel {
		@AuraEnabled
		public String detectedShape;
		@AuraEnabled
		public String membershipMode;
		/** A plain notice for each other rollup tool in the org, DLRS or Rollup Helper. */
		@AuraEnabled
		public List<String> otherRollupTools;
	}

	/** The settings save check: refused at once, or the deployment the page follows. */
	public class SaveCheck {
		@AuraEnabled
		public Boolean refused;
		@AuraEnabled
		public String deploymentId;
	}

	@AuraEnabled
	public static SetupState getState() {
		try {
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_LoadErrorMessage'));
		}
	}

	/** Marks a step done. Turn On BarnCRM is done only by its own button (`startBarnCRM`). */
	@AuraEnabled
	public static SetupState completeStep(String stepKey) {
		requireEdit();
		if (stepKey != null && stepKey.trim() == SetupAssistantService.STEP_START) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_StartFirstError'));
		}
		try {
			SetupAssistantService.markComplete(stepKey);
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_LoadErrorMessage'));
		}
	}

	@AuraEnabled
	public static SetupState skipStep(String stepKey) {
		requireEdit();
		if (stepKey != null && stepKey.trim() == SetupAssistantService.STEP_START) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_SkipStartError'));
		}
		try {
			SetupAssistantService.markSkipped(stepKey);
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_LoadErrorMessage'));
		}
	}

	@AuraEnabled
	public static SetupState reset() {
		requireEdit();
		try {
			SetupAssistantService.reset();
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_LoadErrorMessage'));
		}
	}

	/**
	 * Step one, Turn On BarnCRM: saves whether the nonprofit modules show, turns on the ticked
	 * switches, starts the nightly run and records the step, in one transaction. If any part
	 * fails, the thrown error rolls all of it back and the step stays open. A switch already on
	 * stays on, and one that cannot be turned on yet (its row says why) is left off rather than
	 * failing the save. Both answers stay ordinary settings, changed later in BarnCRM Settings.
	 */
	@AuraEnabled
	public static SetupState startBarnCRM(Boolean showNonprofitModules, List<String> featureKeys) {
		requireEdit();
		try {
			SetupAssistantService.ensureStarted();
			// The choice and the switches are store saves, setup operations: sent together after
			// the record writes (the step's progress, the automation switch records), which would
			// be refused after them (mixed DML). Each reads back at once.
			SettingsService.collectSaves();
			try {
				ModuleManagerService.setShowNonprofitModules(showNonprofitModules != false);
				FeatureSwitchService.turnOn(allowed(featureKeys));
				startJobs();
				SetupAssistantService.markComplete(SetupAssistantService.STEP_START);
				SettingsService.sendCollected();
			} finally {
				SettingsService.stopCollecting();
			}
			// Adds the standard activity actions to BarnCRM layouts: queued, so the layout
			// deployment runs where no record was written. Never throws.
			LayoutActivityActions.startQuietly();
			// An install cannot remove profile grants (it runs as the install user), so Start
			// BarnCRM does, as the administrator. Never throws.
			ProfilePermissionCleanup.startQuietly();
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_StartErrorMessage'));
		}
	}

	/**
	 * Tries one settings save, so Turn On BarnCRM can say before anything else whether
	 * Salesforce accepts BarnCRM's settings saves in this org. A package install needs
	 * "Deploy Metadata from Non-Certified Package Versions via Apex" turned on in Setup for
	 * that. A refusal Salesforce gives at once comes back as `refused`; otherwise the page
	 * follows the deployment until it ends.
	 */
	@AuraEnabled
	public static SaveCheck checkSettingsSave() {
		requireEdit();
		SaveCheck check = new SaveCheck();
		check.refused = false;
		SettingsService.collectSaves();
		try {
			SettingsService.saveBookkeeping(
				new Map<String, Object>{ SAVE_CHECK_KEY => String.valueOf(System.now().getTime()) }
			);
			Id deploymentId = SettingsService.sendCollected();
			check.deploymentId = deploymentId == null ? null : String.valueOf(deploymentId);
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			check.refused = true;
		} finally {
			SettingsService.stopCollecting();
		}
		return check;
	}

	/**
	 * Saves the fields of one step, Core's or a module's. Only the keys the step declares are
	 * accepted, each on the settings object its field names, and a record picker's value has
	 * to be a record of the object the field offers, so a client cannot store a setting the
	 * step does not name or a default that points at the wrong kind of record.
	 */
	@AuraEnabled
	public static SetupState saveStepValues(String stepKey, Map<String, Object> values) {
		requireEdit();
		SetupAssistantService.Step step = SetupAssistantService.findStep(stepKey);
		if (step == null) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_UnknownStepError'));
		}
		Map<String, Map<String, Object>> byObject = acceptedValues(step, values);
		if (byObject.isEmpty()) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_NothingToSaveError'));
		}
		// A step can span two settings objects (Core's and a module's): all of it or none. The
		// saves are collected and sent as one deployment only once every part is accepted.
		Savepoint beforeSave = Database.setSavepoint();
		SettingsService.collectSaves();
		try {
			SetupAssistantService.ensureStarted();
			for (String settingsObject : byObject.keySet()) {
				SettingsService.saveValues(settingsObject, byObject.get(settingsObject));
			}
			SettingsService.sendCollected();
		} catch (Exception e) {
			SettingsService.stopCollecting();
			Database.rollback(beforeSave);
			SettingsService.clearCaches();
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_SaveErrorMessage'));
		}
		return buildState();
	}

	/** The submitted values the step declares, grouped by the settings object each belongs to. */
	private static Map<String, Map<String, Object>> acceptedValues(
		SetupAssistantService.Step step,
		Map<String, Object> values
	) {
		Map<String, Map<String, Object>> byObject = new Map<String, Map<String, Object>>();
		if (values == null) {
			return byObject;
		}
		for (SetupAssistantService.StepField field : step.fields) {
			if (String.isBlank(field.key) || !values.containsKey(field.key)) {
				continue;
			}
			Object value = values.get(field.key);
			if (field.fieldType == SetupAssistantService.FIELD_RECORD) {
				value = requireType(value, field.objectApiName);
			} else if (field.fieldType == SetupAssistantService.FIELD_TEXT) {
				requireWithinLimits(value, field);
			}
			String settingsObject = String.isBlank(field.settingsObject)
				? SettingsService.CORE_SETTINGS_OBJECT
				: field.settingsObject;
			if (!byObject.containsKey(settingsObject)) {
				byObject.put(settingsObject, new Map<String, Object>());
			}
			byObject.get(settingsObject).put(field.key, value);
		}
		return byObject;
	}

	/**
	 * The Access step: give one colleague one packaged role, without leaving Getting Started.
	 *
	 * Only the role is written here. A role is a setup object record and the step's progress
	 * is an ordinary one, and the platform refuses both in one transaction (mixed DML), so
	 * the page records the step with completeStep once this has succeeded. As on the Access page,
	 * the account tab set and the modules' own sets follow the role at once,
	 * not at the next nightly run.
	 */
	@AuraEnabled
	public static SetupState assignAccess(Id userId, String roleDeveloperName) {
		requireEdit();
		if (userId == null || String.isBlank(roleDeveloperName)) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_NothingToSaveError'));
		}
		try {
			AccessService.assignRole(userId, roleDeveloperName);
			TabAccessService.requestSync();
			ModuleAccessSyncs.requestAll();
			return buildState();
		} catch (Exception e) {
			throw UserErrors.wrap(e, ERROR_CONTEXT, BarnHelp.text('Core', 'Core_SetupAssistant_AccessErrorMessage'));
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

	private static SetupState buildState() {
		SetupState state = new SetupState();
		state.canEdit = BarnCRMPermissions.canManageSettings();
		state.steps = SetupAssistantService.getSteps();
		state.stepsTotal = state.steps.size();
		state.stepsCompleted = SetupAssistantService.countCompleted(state.steps);
		state.isComplete = state.stepsCompleted == state.stepsTotal;
		state.elapsedMinutes = SetupAssistantService.elapsedMinutes();
		state.start = start(state.canEdit);
		state.households = households();
		state.roles = roles();
		state.importAvailable = ModuleDetectionService.isImportPresent();
		return state;
	}

	private static StartModel start(Boolean canEdit) {
		StartModel model = new StartModel();
		model.showNonprofitModules = ModuleDetectionService.showNonprofitModules();
		model.features = canEdit == true ? FeatureController.rows() : new List<FeatureController.FeatureRow>();
		return model;
	}

	private static HouseholdsModel households() {
		HouseholdsModel model = new HouseholdsModel();
		model.detectedShape = SetupAssistantService.detectedShape();
		model.otherRollupTools = OtherRollupTools.notices();
		try {
			model.membershipMode = CoexistenceService.getMembershipMode();
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			model.membershipMode = null;
		}
		return model;
	}

	/**
	 * The roles the Access step can give out. Each role ships with a label and a plain
	 * language description, so the step shows the label rather than a developer name
	 * with its underscores taken out.
	 */
	private static List<AccessService.Role> roles() {
		try {
			List<AccessService.Role> roles = AccessService.getRoles();
			return roles == null ? new List<AccessService.Role>() : roles;
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
			return new List<AccessService.Role>();
		}
	}

	/**
	 * Refuses text longer than the field allows or not in the shape it asks for. The page checks
	 * both as Maria types, but a save that follows an upload sends the whole step without the
	 * page's own validation, so the server holds the same line. A blank value clears the setting.
	 */
	private static void requireWithinLimits(Object value, SetupAssistantService.StepField field) {
		String text = value == null ? '' : String.valueOf(value);
		if (String.isBlank(text)) {
			return;
		}
		if (field.maxLength != null && text.length() > field.maxLength) {
			throw UserErrors.message(
				String.format(
					BarnHelp.text('Core', 'Core_SetupAssistant_TooLongError'),
					new List<Object>{ field.label, String.valueOf(field.maxLength) }
				)
			);
		}
		if (String.isNotBlank(field.pattern) && !Pattern.matches(field.pattern, text)) {
			throw UserErrors.message(
				String.isBlank(field.patternMessage)
					? BarnHelp.text('Core', 'Core_SetupAssistant_InvalidValueError')
					: field.patternMessage
			);
		}
	}

	/**
	 * Refuses a record identifier that does not point at the object the field is choosing
	 * from. The expected object comes from the step's own field, so no module object is ever
	 * named here, and a client that sends any other identifier is turned away rather than
	 * storing a default the module would fail to read later. A blank value clears the setting.
	 */
	private static String requireType(Object value, String expectedObject) {
		String text = value == null ? '' : String.valueOf(value).trim();
		if (String.isBlank(text)) {
			return null;
		}
		Id recordId;
		try {
			recordId = Id.valueOf(text);
		} catch (Exception notAnId) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_WrongRecordTypeError'));
		}
		String actual = recordId.getSObjectType().getDescribe(SObjectDescribeOptions.DEFERRED).getName();
		if (String.isBlank(expectedObject) || !expectedObject.equalsIgnoreCase(actual)) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_SetupAssistant_WrongRecordTypeError'));
		}
		return String.valueOf(recordId);
	}

	private static void requireEdit() {
		if (!BarnCRMPermissions.canManageSettings()) {
			throw UserErrors.message(BarnHelp.text('Core', 'Core_Settings_PermissionRequiredError'));
		}
	}
}
