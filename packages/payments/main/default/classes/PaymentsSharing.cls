/**
 * Who sees payments. Payments are Private
 * org-wide and Payments Staff and Payments Read Only carry no View All: each payment is shared,
 * Read Only, with the public group `Payments_Viewers` through the Apex sharing reason
 * `Payments_Viewers__c`, as Programs shares participant records. The group holds All
 * Internal Users when it is made, so everyone a Payments set lets read payments sees them (the
 * Payments privacy preset Everyone, the default); an org that wants staff to see only the payments
 * they own or are given chooses Only people I choose on Payments Setup, which takes All Internal
 * Users out and lists the people or public groups it picks there. Payments Admin keeps View All.
 *
 * A public group cannot ship in a package, so the install's access sync and the nightly access
 * check create the group when it is missing (`PaymentsAccessStep`), with its one member (none
 * under Only people I choose), and then share every payment again, since a deleted group takes its
 * shares with it. The nightly check also keeps All Internal Users out under Only people I choose,
 * and never puts them back. Other members are only the admin's.
 *
 * System mode, `without sharing`, in the manner of A user cannot write a share with an
 * Apex sharing reason, nor a group or its member. It writes only those shares, that one group and
 * its members, and is reached from `PaymentService` as each payment is written and from the
 * access sync.
 */
public without sharing class PaymentsSharing {
	/** The public group every payment is shared with. */
	public static final String GROUP_NAME = 'Payments_Viewers';
	/** The group's label in Setup. */
	public static final String GROUP_LABEL = 'Payments Viewers';
	private static final String CONTEXT = 'PaymentsSharing';
	/** The Payments privacy preset: Everyone with Payments access (the default), or Only people I choose. */
	public static final String EVERYONE = 'Everyone';
	public static final String CHOSEN = 'Chosen';
	public static final String SETTING_NAME = 'Payments_Settings__c.Viewers_Chosen__c';
	private static final String CHOSEN_KEY = 'Viewers_Chosen__c';
	/** The group's API name; a test sets a group of its own (see repair). */
	@TestVisible
	private static String groupName = GROUP_NAME;

	/** Shares each payment, Read Only, with the group; a payment shared already keeps its share. */
	public static void share(List<Payment__c> payments) {
		Id groupId = SetupObjectSelector.groupId(groupName);
		if (payments == null || payments.isEmpty() || groupId == null) {
			return;
		}
		List<Payment__Share> shares = new List<Payment__Share>();
		for (Payment__c payment : payments) {
			if (payment.Id != null) {
				shares.add(
					new Payment__Share(
						ParentId = payment.Id,
						UserOrGroupId = groupId,
						AccessLevel = 'Read',
						RowCause = Schema.Payment__Share.RowCause.Payments_Viewers__c
					)
				);
			}
		}
		List<String> failures = new List<String>();
		for (Database.SaveResult result : Database.insert(shares, false, AccessLevel.SYSTEM_MODE)) {
			if (!result.isSuccess()) {
				failures.add(result.getErrors()[0].getMessage());
			}
		}
		if (!failures.isEmpty()) {
			ErrorLogger.logMessage(
				failures.size() + ' payments were not shared: ' + failures[0],
				CONTEXT,
				ErrorLogger.SEVERITY_ERROR
			);
		}
	}

	/** True when the Payments privacy preset is Only people I choose; Everyone, the default, until saved. */
	public static Boolean chosenOnly() {
		return PaymentService.stateFlag(CHOSEN_KEY);
	}

	/** The preset's name, as the change history shows it. */
	public static String presetName(Boolean onlyChosen) {
		return onlyChosen == true ? CHOSEN : EVERYONE;
	}

	/**
	 * Saves the preset org-wide (run state, synchronous), audits the change and queues the job
	 * that sets the group's All Internal Users member. Returns false when it was already so. The
	 * caller has checked the user may manage settings.
	 */
	public static Boolean savePreset(Boolean onlyChosen) {
		Boolean wanted = onlyChosen == true;
		Boolean stored = chosenOnly();
		if (wanted == stored) {
			return false;
		}
		// Queued first: a busy org refuses before anything is saved, so a retry still applies it.
		AsyncStarter.queue(new ApplyJob(), CONTEXT);
		PaymentService.putState(new Map<String, Object>{ CHOSEN_KEY => wanted });
		SettingsService.logChange(SETTING_NAME, presetName(stored), presetName(wanted));
		return true;
	}

	/**
	 * Takes All Internal Users out of the group for Only people I choose; with `restore`, puts
	 * them back for Everyone. The nightly check never restores: a group narrowed in Setup before
	 * the preset existed stays as it is. A group's members are setup objects, so this runs in its
	 * own transaction. A test never writes the org's group (see `repair`).
	 */
	public static void applyPreset(Boolean restore) {
		Id groupId = SetupObjectSelector.groupId(groupName);
		if ((Test.isRunningTest() && groupName == GROUP_NAME) || groupId == null) {
			return;
		}
		Id everyone = [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
		List<GroupMember> members = [
			SELECT Id
			FROM GroupMember
			WHERE GroupId = :groupId AND UserOrGroupId = :everyone
			WITH SYSTEM_MODE
		];
		if (chosenOnly() && !members.isEmpty()) {
			Database.delete(members, AccessLevel.SYSTEM_MODE);
		} else if (restore && !chosenOnly() && members.isEmpty()) {
			Database.insert(new GroupMember(GroupId = groupId, UserOrGroupId = everyone), AccessLevel.SYSTEM_MODE);
		}
	}

	/** A person or public group, as the settings page lists it. */
	public class Person {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public String kind;
	}

	/** The group's members other than All Internal Users, by name. */
	public static List<Person> viewers() {
		Set<Id> ids = new Set<Id>();
		for (GroupMember row : [
			SELECT UserOrGroupId
			FROM GroupMember
			WHERE Group.DeveloperName = :groupName
			WITH SYSTEM_MODE
			LIMIT 200
		]) {
			ids.add(row.UserOrGroupId);
		}
		return people(ids, null);
	}

	/** Active people and public groups whose name has the text, for the picker; at most 20. */
	public static List<Person> search(String text) {
		String term = text?.trim();
		return String.isBlank(term) || term.length() < 2 ? new List<Person>() : people(null, '%' + term + '%');
	}

	/** People and public groups by id (the members) or by name pattern (the picker). */
	private static List<Person> people(Set<Id> ids, String pattern) {
		List<Person> found = new List<Person>();
		Id own = SetupObjectSelector.groupId(groupName);
		List<User> users = ids != null
			? [
					SELECT Name
					FROM User
					WHERE IsActive = TRUE AND UserType = 'Standard' AND Id IN :ids
					WITH SYSTEM_MODE
					ORDER BY Name
					LIMIT 50
			  ]
			: [
					SELECT Name
					FROM User
					WHERE IsActive = TRUE AND UserType = 'Standard' AND Name LIKE :pattern
					WITH SYSTEM_MODE
					ORDER BY Name
					LIMIT 10
			  ];
		List<Group> groups = ids != null
			? [
					SELECT Name
					FROM Group
					WHERE Type = 'Regular' AND Id != :own AND Id IN :ids
					WITH SYSTEM_MODE
					ORDER BY Name
					LIMIT 50
			  ]
			: [
					SELECT Name
					FROM Group
					WHERE Type = 'Regular' AND Id != :own AND Name LIKE :pattern
					WITH SYSTEM_MODE
					ORDER BY Name
					LIMIT 10
			  ];
		for (User row : users) {
			found.add(person(row.Id, row.Name, 'User'));
		}
		for (Group row : groups) {
			found.add(person(row.Id, row.Name, 'Group'));
		}
		return found;
	}

	private static Person person(Id id, String name, String kind) {
		Person p = new Person();
		p.id = id;
		p.name = name;
		p.kind = kind;
		return p;
	}

	/**
	 * Adds an active person or a public group to the group, or takes one out. Returns false when
	 * the group is not made yet (the nightly check makes it) or the id is not a person or public
	 * group, so the group itself, All Internal Users and roles are never changed from here.
	 */
	public static Boolean changeMember(Id memberId, Boolean add) {
		Id groupId = SetupObjectSelector.groupId(groupName);
		if (groupId == null || memberId == null) {
			return false;
		}
		List<GroupMember> rows = [
			SELECT Id
			FROM GroupMember
			WHERE GroupId = :groupId AND UserOrGroupId = :memberId
			WITH SYSTEM_MODE
		];
		if (add && rows.isEmpty() && !people(new Set<Id>{ memberId }, null).isEmpty()) {
			Database.insert(new GroupMember(GroupId = groupId, UserOrGroupId = memberId), AccessLevel.SYSTEM_MODE);
			return true;
		}
		if (!add && !rows.isEmpty()) {
			Database.delete(rows, AccessLevel.SYSTEM_MODE);
			return true;
		}
		return false;
	}

	/**
	 * Creates the group when it is missing (with All Internal Users in it unless the preset is
	 * Only people I choose), and then shares every payment with it in a batch. A group is a setup
	 * object, so this runs in a transaction of its own (the access sync's queued job). The org's
	 * group is real data every test sees, so a test never writes it: a test gives itself a group
	 * of its own through `groupName`.
	 */
	public static void repair() {
		if ((Test.isRunningTest() && groupName == GROUP_NAME) || SetupObjectSelector.groupId(groupName) != null) {
			return;
		}
		Group created = new Group(Name = GROUP_LABEL, DeveloperName = groupName, Type = 'Regular');
		try {
			Database.insert(created, AccessLevel.SYSTEM_MODE);
			if (!chosenOnly()) {
				Id everyone = [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
				Database.insert(
					new GroupMember(GroupId = created.Id, UserOrGroupId = everyone),
					AccessLevel.SYSTEM_MODE
				);
			}
			AsyncStarter.batch(new PaymentsShareAllBatch(), 2000, CONTEXT);
		} catch (Exception refused) {
			ErrorLogger.log(refused, CONTEXT);
		}
	}

	/** Sets the group's All Internal Users member for the saved preset. */
	public without sharing class ApplyJob implements Queueable {
		public void execute(QueueableContext jobContext) {
			try {
				applyPreset(true);
			} catch (Exception e) {
				ErrorLogger.log(e, CONTEXT);
			}
		}
	}
}
