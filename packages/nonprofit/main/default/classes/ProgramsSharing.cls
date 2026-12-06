/**
 * Participant privacy (P-08). Enrollments and service
 * deliveries are Private org-wide, and each one is shared, Read/Write, with the public group
 * `Programs_Participants` through the Apex sharing reason `Programs_Participants__c`. The
 * Participant Privacy preset (the `Programs.Private_Participants__c` run-state row) decides only
 * whether All Internal Users are in that group, so changing it never touches a record. A public
 * group cannot ship in a package, so the install's job and the nightly access check create the
 * group when it is missing.
 *
 * System mode, `without sharing`, in the manner of A user cannot write a share with an
 * Apex sharing reason, nor a group member. It writes only those shares, that one group, its one
 * member and the preset's run-state row, and is reached from the always-run sharing handler, from the
 * settings page after its caller is checked as a settings manager, and from the install and the
 * nightly access check.
 */
public without sharing class ProgramsSharing {
	/** The public group every enrollment and delivery is shared with. */
	public static final String GROUP_NAME = 'Programs_Participants';
	/** The group's label in Setup. */
	public static final String GROUP_LABEL = 'Programs Participant Records';
	/** The setting's name in the settings change history. */
	public static final String SETTING_NAME = 'Programs_Settings__c.Private_Participants__c';
	public static final String SHARED = 'Shared';
	public static final String PRIVATE_PRESET = 'Private';
	private static final String CONTEXT = 'ProgramsSharing';
	/** The group's API name; a test sets a group of its own (see applyPreset). */
	@TestVisible
	private static String groupName = GROUP_NAME;

	/** True when the preset is Private. Shared, the default, until an admin saves Private. */
	public static Boolean isPrivate() {
		return SettingsState.flag(PRESET_KEY);
	}

	/**
	 * The preset's run-state row: saved synchronously, as
	 * the sharing it drives is applied at once.
	 */
	@TestVisible
	private static final String PRESET_KEY = SettingsState.moduleKey('Programs', 'Private_Participants__c');

	/** The preset's name, as the settings page and the change history show it. */
	public static String presetName(Boolean privatePreset) {
		return privatePreset == true ? PRIVATE_PRESET : SHARED;
	}

	/**
	 * Saves the preset org-wide, audits the change, and queues the job that applies it. Returns
	 * false when it was already so. The caller has checked the user may manage settings.
	 */
	public static Boolean savePreset(Boolean privatePreset) {
		Boolean wanted = privatePreset == true;
		Boolean stored = isPrivate();
		if (wanted == stored) {
			return false;
		}
		SettingsState.put(new Map<String, Object>{ PRESET_KEY => wanted });
		SettingsService.logChange(SETTING_NAME, presetName(stored), presetName(wanted));
		requestApply();
		return true;
	}

	/** Queues the job that sets the group's member and shares any record not shared yet. */
	public static void requestApply() {
		try {
			System.enqueueJob(new ApplyJob());
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT);
		}
	}

	/** Shares each record with the group. A record shared already keeps its one share. */
	public static void share(List<SObject> records) {
		Id groupId = groupId();
		if (records == null || records.isEmpty() || groupId == null) {
			return;
		}
		List<SObject> shares = new List<SObject>();
		for (SObject record : records) {
			SObject share = shareOf(record.Id, groupId);
			if (share != null) {
				shares.add(share);
			}
		}
		if (shares.isEmpty()) {
			return;
		}
		List<String> failures = new List<String>();
		for (Database.SaveResult result : Database.insert(shares, false, AccessLevel.SYSTEM_MODE)) {
			if (!result.isSuccess()) {
				failures.add(result.getErrors()[0].getMessage());
			}
		}
		if (!failures.isEmpty()) {
			ErrorLogger.logMessage(
				failures.size() + ' Programs records were not shared: ' + failures[0],
				CONTEXT,
				ErrorLogger.SEVERITY_ERROR
			);
		}
	}

	/**
	 * Creates the group when it is missing, then puts All Internal Users in it for Shared, or
	 * takes them out for Private. Members an admin added are left alone. A group and its members
	 * are setup objects, so this runs in its own transaction (the queued job or the nightly access
	 * check).
	 *
	 * The org's group is real data that every test sees, so a test never writes it: tests running
	 * in parallel would otherwise lock its row. A test of the preset gives itself a group of its
	 * own through `groupName`.
	 */
	public static void applyPreset() {
		if (Test.isRunningTest() && groupName == GROUP_NAME) {
			return;
		}
		Id groupId = ensureGroup();
		if (groupId == null) {
			return;
		}
		Id everyone = [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
		List<GroupMember> members = [
			SELECT Id
			FROM GroupMember
			WHERE GroupId = :groupId AND UserOrGroupId = :everyone
			WITH SYSTEM_MODE
		];
		if (isPrivate() && !members.isEmpty()) {
			Database.delete(members, AccessLevel.SYSTEM_MODE);
		} else if (!isPrivate() && members.isEmpty()) {
			Database.insert(new GroupMember(GroupId = groupId, UserOrGroupId = everyone), AccessLevel.SYSTEM_MODE);
		}
	}

	private static Id groupId() {
		return SetupObjectSelector.groupId(groupName);
	}

	/** The group, created when missing; null, with the reason in the Error Log, when refused. */
	private static Id ensureGroup() {
		Id existing = groupId();
		if (existing != null) {
			return existing;
		}
		Group created = new Group(
			Name = GROUP_LABEL,
			DeveloperName = groupName,
			Type = 'Regular',
			DoesIncludeBosses = false
		);
		try {
			Database.insert(created, AccessLevel.SYSTEM_MODE);
		} catch (DmlException refused) {
			ErrorLogger.log(refused, CONTEXT);
			return null;
		}
		return created.Id;
	}

	private static SObject shareOf(Id recordId, Id groupId) {
		Schema.SObjectType type = recordId == null ? null : recordId.getSObjectType();
		if (type == Enrollment__c.SObjectType) {
			return new Enrollment__Share(
				ParentId = recordId,
				UserOrGroupId = groupId,
				AccessLevel = 'Edit',
				RowCause = Schema.Enrollment__Share.RowCause.Programs_Participants__c
			);
		}
		if (type == Service_Delivery__c.SObjectType) {
			return new Service_Delivery__Share(
				ParentId = recordId,
				UserOrGroupId = groupId,
				AccessLevel = 'Edit',
				RowCause = Schema.Service_Delivery__Share.RowCause.Programs_Participants__c
			);
		}
		return null;
	}

	/** Sets the group's member, then shares any enrollment or delivery that has no share yet. */
	public without sharing class ApplyJob implements Queueable {
		public void execute(QueueableContext jobContext) {
			try {
				applyPreset();
				Database.executeBatch(new ProgramsSharingBatch(Enrollment__c.SObjectType), 2000);
			} catch (Exception e) {
				ErrorLogger.log(e, CONTEXT);
			}
		}
	}
}
