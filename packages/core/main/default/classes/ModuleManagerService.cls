/**
 * The Module Manager: which modules this org is offered, whether each is
 * installed and on, turning an installed module's automation off and on, and what uninstalling
 * one would delete.
 *
 * Nothing here installs or removes a package: Salesforce does not let an app do that, and the
 * owner ruled it out. A module is turned off by
 * listing it in `Modules_Turned_Off__c`, which `AutomationControl.isEnabled` reads, so each of its
 * automation switches keeps its own value.
 *
 *
 * Callers check `Manage_BarnCRM_Settings` before any method that changes something or counts
 * records (`ModuleManagerController`).
 */
@NamespaceAccessible
public with sharing class ModuleManagerService {
	public static final String STATUS_NOT_INSTALLED = 'NotInstalled';
	@NamespaceAccessible
	public static final String STATUS_OFF = 'Off';
	@NamespaceAccessible
	public static final String STATUS_ON = 'On';

	private static final String CORE = 'Core';
	private static final String TURNED_OFF_KEY = 'Modules_Turned_Off__c';
	private static final Integer TURNED_OFF_LENGTH = 255;

	/** A count stops here, so no object is ever too big to count inside the query limits. */
	@TestVisible
	private static Integer countCap = 50000;

	/**
	 * Every counted row counts toward the transaction's query row limit, shared by all the
	 * objects counted, so each count gets a share of what is left. Tests lower it.
	 */
	@TestVisible
	private static Integer rowLimit = Limits.getLimitQueryRows();

	/** Rows kept back for the rest of the transaction. */
	@TestVisible
	private static Integer rowMargin = 500;

	/**
	 * detection-only: the objects each module owns, which its uninstall deletes. Names only,
	 * resolved by describe, never referenced statically.
	 * `scripts/ci/check-module-objects.py` fails when a list and the module's objects disagree.
	 */
	@TestVisible
	private static Map<String, List<String>> ownedObjects = new Map<String, List<String>>{
		'Giving' => new List<String>{
			'Acknowledgment_Rule__c',
			'Appeal__c',
			'Ask__c',
			'Commitment__c',
			'Donor_Level__c',
			'Fund__c',
			'Gift__c',
			'Gift_Allocation__c',
			'Gift_Batch__c',
			'Gift_Batch_Row__c',
			'Installment__c',
			'Pledge_Reminder_Step__c',
			'Receipt__c',
			'Receipt_Number_Sequence__c',
			'Recurring_Gift_Event__c',
			'Soft_Credit__c',
			'Stewardship_Plan__c',
			'Stewardship_Plan_Step__c',
			'Stewardship_Plan_Template__c',
			'Tribute__c'
		},
		'Rollups' => new List<String>{ 'Rollup_Definition__c', 'Rollup_Queue__c' },
		'Volunteers' => new List<String>{
			'Job_Skill__c',
			'Shift_Schedule__c',
			'Skill__c',
			'Volunteer_Hours__c',
			'Volunteer_Job__c',
			'Volunteer_Requirement__c',
			'Volunteer_Shift__c',
			'Volunteer_Signup__c',
			'Volunteer_Skill__c'
		},
		'Programs' => new List<String>{
			'Case_Note__c',
			'Cohort__c',
			'Enrollment__c',
			'Goal__c',
			'Goal_Step__c',
			'Program__c',
			'Referral__c',
			'Service__c',
			'Service_Count__c',
			'Service_Delivery__c',
			'Session__c',
			'Session_Schedule__c'
		},
		'LogicModels' => new List<String>{
			'Assumption_Evidence__c',
			'Indicator__c',
			'Indicator_Period__c',
			'Logic_Model__c',
			'Logic_Model_Element__c',
			'Logic_Model_Link__c'
		},
		'Funders' => new List<String>{
			'Grant__c',
			'Grant_Answer__c',
			'Grant_Budget_Line__c',
			'Grant_Checklist_Item__c',
			'Grant_Fund_Entry__c',
			'Grant_Payment__c',
			'Grant_Requirement__c'
		},
		'Forms' => new List<String>{ 'Form__c', 'Form_Draft__c', 'Form_Submission__c', 'Form_Version__c' },
		'Events' => new List<String>{
			'Event__c',
			'Event_Attendee__c',
			'Event_Registration__c',
			'Event_Session__c',
			'Event_Speaker__c',
			'Event_Sponsor__c',
			'Event_Survey_Response__c',
			'Event_Track__c',
			'Promo_Code__c',
			'Session_Speaker__c',
			'Speaker_Application__c',
			'Speaker_Review__c',
			'Sponsor_Deliverable__c',
			'Sponsorship_Level__c',
			'Event_Table__c',
			'Ticket_Type__c',
			'Proposal_Presenter__c',
			'Event_Venue__c',
			'Event_Room__c',
			'Event_Expense__c'
		},
		'Portal' => new List<String>{ 'Portal__c', 'Portal_Access__c', 'Portal_Session__c' },
		'Connector' => new List<String>{ 'Connector_Recipe__c', 'Connector_Run__c', 'Connector_Connection__c' },
		'Payments' => new List<String>{ 'Payment__c', 'Payment_Event__c' },
		'Scholarships' => new List<String>{
			'Application_Review__c',
			'Award__c',
			'Award_Application__c',
			'Award_Cycle__c',
			'Award_Payment__c',
			'Award_Program__c',
			'Award_Requirement__c'
		},
		'Memberships' => new List<String>{ 'Membership_Level__c', 'Membership_Term__c' },
		'Projects' => new List<String>{
			'Project__c',
			'Project_Assignment__c',
			'Project_Change_Request__c',
			'Project_Expense__c',
			'Project_Invoice__c',
			'Project_Invoice_Line__c',
			'Project_Phase__c',
			'Project_Rate__c',
			'Project_Request__c',
			'Project_Request_Comment__c',
			'Project_Resource__c',
			'Project_Revenue__c',
			'Project_Status_Update__c',
			'Project_Task__c',
			'Resource_Request__c',
			'Time_Entry__c'
		}
	};

	/**
	 * Stands in, in tests, for the admin permission sets a module's catalog row names
	 * (`ModuleAccessSyncs.adminSets`), by module name.
	 */
	@TestVisible
	private static Map<String, List<String>> adminSetsOverride;

	/** The permission sets Turn on gives: those the module's catalog row gives BarnCRM Admin holders. */
	private static List<String> adminSetsOf(String moduleName) {
		if (adminSetsOverride != null) {
			return adminSetsOverride.containsKey(moduleName) ? adminSetsOverride.get(moduleName) : new List<String>();
		}
		return ModuleAccessSyncs.adminSets(moduleName);
	}

	/** Raised for a module the org does not have, or one that cannot be switched. */
	public class ModuleManagerException extends Exception {
	}

	/**
	 * One row of the Module Manager. A module's tests read its own row. The
	 * fields carry `@AuraEnabled` only: the platform rejects `@NamespaceAccessible` on an
	 * `@AuraEnabled` field (see HealthCheckService), so the module tests read them through the
	 * `@NamespaceAccessible` getters below, on a row they get from `getModules()`.
	 */
	@NamespaceAccessible
	public class ModuleStatus {
		@AuraEnabled
		public String name;
		/** The name shown, such as BarnCRM Giving. */
		@AuraEnabled
		public String label;
		@AuraEnabled
		public String status;
		@AuraEnabled
		public Boolean canSwitch;
		@AuraEnabled
		public String docsUrl;
		@AuraEnabled
		public String installUrl;
		/** The module's own app, where its Settings tab lives, or null. */
		@AuraEnabled
		public String appUrl;
		/** The modules to install before this one, by name shown, or null. */
		@AuraEnabled
		public String installFirst;
		/** True when only the Nonprofit Edition offers it, so the page groups it under Nonprofit Modules. */
		@AuraEnabled
		public Boolean nonprofitOnly;
		/** True when the catalog marks it as in beta, so the page shows a Beta badge. */
		@AuraEnabled
		public Boolean beta;
		/** The content asset that is its logo in the Module Manager, or null. */
		@AuraEnabled
		public String logo;
		/** The tab whose icon the Module Manager shows when there is no logo, or null. */
		@AuraEnabled
		public String iconTab;
		/** True when it is here but its setup steps never ran, so the page offers Finish Setup (FS1). */
		@AuraEnabled
		public Boolean setupPending;
		/** An installed module's everyday tabs to add to its app, by label, or null. */
		@AuraEnabled
		public String staffTabs;
		/** An installed module's admin tabs to add to BarnCRM Admin Console, by label, or null. */
		@AuraEnabled
		public String adminTabs;

		@NamespaceAccessible
		public String getName() {
			return name;
		}

		@NamespaceAccessible
		public String getStatus() {
			return status;
		}

		@NamespaceAccessible
		public Boolean getCanSwitch() {
			return canSwitch;
		}
	}

	/** One line of the uninstall report: a kind of record and how many there are. */
	public class RecordCount {
		@AuraEnabled
		public String objectLabel;
		@AuraEnabled
		public Integer count;
		/** True when there are at least `count` records and the count stopped there. */
		@AuraEnabled
		public Boolean capped;
	}

	/** The modules this org is offered, in catalog order. */
	@NamespaceAccessible
	public static List<ModuleStatus> getModules() {
		Set<String> off = turnedOff();
		Set<String> setupRan = ModuleSetups.ran();
		List<ModuleStatus> rows = new List<ModuleStatus>();
		for (ModuleDetectionService.ModuleInfo info : ModuleDetectionService.getModules()) {
			ModuleStatus row = new ModuleStatus();
			row.name = info.name;
			row.label = info.label;
			row.docsUrl = info.docsUrl;
			row.installUrl = info.installUrl;
			row.appUrl = info.appUrl;
			row.installFirst = info.installFirst;
			row.nonprofitOnly = info.nonprofitOnly == true;
			row.beta = info.beta == true;
			row.logo = info.logo;
			row.iconTab = info.iconTab;
			row.setupPending = info.present == true && ModuleSetups.isPending(info.name, setupRan);
			row.staffTabs = info.staffTabs;
			row.adminTabs = info.adminTabs;
			row.canSwitch = info.present == true && info.name != CORE;
			row.status = info.present != true
				? STATUS_NOT_INSTALLED
				: off.contains(info.name.toLowerCase()) && row.canSwitch ? STATUS_OFF : STATUS_ON;
			rows.add(row);
		}
		return rows;
	}

	/** Whether the Module Manager lists the nonprofit modules (`ModuleDetectionService`). */
	public static Boolean showNonprofitModules() {
		return ModuleDetectionService.showNonprofitModules();
	}

	/**
	 * Saves the Show Nonprofit Modules checkbox, org wide, through the settings save path, which
	 * audits the change. It hides rows only: nothing is installed, removed or turned off. The
	 * caller checks Manage BarnCRM Settings (`ModuleManagerController`, Getting Started).
	 */
	public static void setShowNonprofitModules(Boolean show) {
		SettingsService.saveSystemValue(ModuleDetectionService.KEY_SHOW_NONPROFIT_MODULES, show != false);
	}

	/**
	 * The modules listed as turned off, lower case. Read on every automation check, and by a
	 * module's own entry points that must stop while it is off.
	 */
	@NamespaceAccessible
	public static Set<String> turnedOff() {
		Set<String> names = new Set<String>();
		String stored = SettingsService.coreText('Modules_Turned_Off__c');
		if (String.isBlank(stored)) {
			return names;
		}
		for (String part : stored.split(',')) {
			if (String.isNotBlank(part)) {
				names.add(part.trim().toLowerCase());
			}
		}
		return names;
	}

	/** Stops an installed module's automation. Its records and switches are left as they are. */
	@NamespaceAccessible
	public static void turnOff(String moduleName) {
		ModuleStatus row = switchable(moduleName);
		setTurnedOff(row.name, true);
	}

	/**
	 * Lets an installed module's automation run again, with each switch as it was, and creates
	 * any switch row that is missing, which is Core's part of a module's post-install work.
	 * The rollup engine, when installed, then catches up on what it skipped while its module was
	 * off, through its seam, and the module's access sync, when it has
	 * one, gives its sets to people given a role meanwhile, once the save is in effect
	 * (`SettingsService.afterSaved`); Core names no module class. The records are written first
	 * and the settings save sent last (mixed DML).
	 */
	@NamespaceAccessible
	public static void turnOn(String moduleName) {
		ModuleStatus row = switchable(moduleName);
		SettingsService.collectSaves();
		try {
			setTurnedOff(row.name, false);
			AutomationControl.ensureDefaults();
			afterTurnedOn(row.name);
			SettingsService.sendCollected();
		} finally {
			SettingsService.stopCollecting();
		}
	}

	/** Tells the rollup engine a module is on again; a failure is logged, never in the way. */
	private static void afterTurnedOn(String moduleName) {
		try {
			RollupEngineExtension engine = RollupEngineExtensions.find();
			if (engine != null) {
				engine.afterModuleTurnedOn(moduleName);
			}
		} catch (Exception failed) {
			ErrorLogger.log(failed, 'ModuleManagerService.turnOn');
		}
	}

	/**
	 * Gives the current person the module's admin permission sets, in a call of its own: a
	 * permission set assignment cannot share a transaction with the settings write (mixed DML).
	 * Written in user mode, so it takes the same Salesforce permission as the Access page.
	 * Returns false when the module's catalog row names no admin set or the org has none of them.
	 */
	public static Boolean grantAdminAccess(String moduleName) {
		ModuleStatus row = switchable(moduleName);
		Set<Id> setIds = new Set<Id>();
		for (
			PermissionSet adminSet : SetupObjectSelector.permissionSets(new Set<String>(adminSetsOf(row.name))).values()
		) {
			setIds.add(adminSet.Id);
		}
		if (setIds.isEmpty()) {
			return false;
		}
		Id userId = UserInfo.getUserId();
		for (PermissionSetAssignment held : [
			SELECT PermissionSetId
			FROM PermissionSetAssignment
			WHERE AssigneeId = :userId AND PermissionSetId IN :setIds
			WITH USER_MODE
		]) {
			setIds.remove(held.PermissionSetId);
		}
		List<PermissionSetAssignment> missing = new List<PermissionSetAssignment>();
		for (Id setId : setIds) {
			missing.add(new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = setId));
		}
		if (!missing.isEmpty()) {
			Database.insert(missing, AccessLevel.USER_MODE);
		}
		return true;
	}

	/**
	 * How many records of each kind the module's package owns, which uninstalling it would
	 * delete: the module's own kinds first, then those of every other area in the same package,
	 * because a package uninstalls whole. Counted in system mode: an administrator who cannot
	 * see a record still loses it, so a user mode count would under-state the loss. Only counts
	 * are returned, never a record, and the controller allows it only to someone who may manage
	 * settings.
	 */
	public static List<RecordCount> uninstallReport(String moduleName) {
		ModuleStatus row = switchable(moduleName);
		List<RecordCount> lines = new List<RecordCount>();
		List<String> objects = new List<String>();
		for (String area : ModuleDetectionService.samePackage(row.name)) {
			if (ownedObjects.containsKey(area)) {
				objects.addAll(ownedObjects.get(area));
			}
		}
		Map<String, Schema.SObjectType> describes = NamespaceUtil.globalDescribe();
		List<String> apiNames = new List<String>();
		for (String unqualified : objects) {
			String apiName = ModuleDetectionService.resolveObject(unqualified);
			if (apiName != null) {
				apiNames.add(apiName);
				RecordCount line = new RecordCount();
				line.objectLabel = describes.get(apiName).getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural();
				lines.add(line);
			}
		}
		// Each object gets an equal share of the rows still left, so no count can use up the
		// room the next one needs, and what a small object leaves unused passes to the rest.
		// A count that stops at its share reads "N or more".
		for (Integer i = 0; i < lines.size(); i++) {
			RecordCount line = lines[i];
			Integer room = (rowLimit - Limits.getQueryRows() - rowMargin) / (lines.size() - i);
			Integer cap = Math.max(0, Math.min(countCap, room - 1));
			// The name comes from describe, never from the caller, and is escaped as well.
			Integer found = Database.countQueryWithBinds(
				'SELECT COUNT() FROM ' + String.escapeSingleQuotes(apiNames[i]) + ' LIMIT :cap',
				new Map<String, Object>{ 'cap' => cap + 1 },
				AccessLevel.SYSTEM_MODE
			);
			line.capped = found > cap;
			line.count = Math.min(found, cap);
		}
		return lines;
	}

	/** The row for an installed module other than Core, or an exception Maria can read. */
	private static ModuleStatus switchable(String moduleName) {
		String wanted = moduleName == null ? '' : moduleName.trim();
		for (ModuleStatus row : getModules()) {
			if (row.name == wanted && row.canSwitch) {
				return row;
			}
		}
		throw new ModuleManagerException(BarnHelp.text('Core', 'Core_ModuleManager_UnknownModuleError'));
	}

	private static void setTurnedOff(String moduleName, Boolean off) {
		List<String> names = new List<String>();
		Boolean listed = false;
		String stored = SettingsService.coreText('Modules_Turned_Off__c');
		for (String part : String.isBlank(stored) ? new List<String>() : stored.split(',')) {
			String name = part.trim();
			if (String.isBlank(name)) {
				continue;
			}
			if (name.equalsIgnoreCase(moduleName)) {
				listed = true;
				if (!off) {
					continue;
				}
			}
			names.add(name);
		}
		if (off && !listed) {
			names.add(moduleName);
		}
		String joined = String.join(names, ',');
		if (joined.length() > TURNED_OFF_LENGTH) {
			throw new ModuleManagerException(BarnHelp.text('Core', 'Core_ModuleManager_SaveErrorMessage'));
		}
		SettingsService.saveSystemValue(TURNED_OFF_KEY, joined);
		AutomationControl.clearCache();
	}
}
