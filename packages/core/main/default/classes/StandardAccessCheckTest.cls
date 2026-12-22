/**
 * What an admin is told about the standard Salesforce access a person lacks: every kind that is
 * missing, nothing when all of it is there, and the same answer whether the access comes from a
 * permission set, a permission set group or the profile.
 *
 * Most tests put needs of their own in the table for a permission set that declares none, so
 * the person lacks them in a source org too, where a packaged set still carries its access.
 */
@IsTest(testFor='ApexClass:StandardAccessCheck, ApexClass:StandardAccessNeeds, ApexClass:AccessController')
private class StandardAccessCheckTest {
	private static final String HELD_SET = 'BarnCRM_Record_Finder_And_Export';
	/** May read and create contacts, and do nothing else the needs ask for. */
	private static final String PARTLY = 'StdAccessPartly';
	/** Has everything the needs ask for from one permission set. */
	private static final String COMPLETE = 'StdAccessComplete';
	/** Holds the BarnCRM set and no standard access. */
	private static final String BARE = 'StdAccessBare';
	private static final String SYSTEM_ADMIN = 'StdAccessSystemAdmin';

	private static final List<String> NEEDS = new List<String>{
		'object:Account:R',
		'object:Contact:RCE',
		'field:Contact.AccountId:RE',
		'field:Contact.MailingAddress:RE',
		'user:RunReports'
	};

	@TestSetup
	static void createTestUsers() {
		TestUsers.admin();
		TestUsers.minimumAccessUserWith(BARE, new List<String>{ HELD_SET });
		TestUsers.grantAccess(
			TestUsers.minimumAccessUserWith(PARTLY, new List<String>{ HELD_SET }),
			new List<String>{ 'object:Account:R', 'object:Contact:RC', 'field:Contact.AccountId:R' }
		);
		TestUsers.grantAccess(TestUsers.minimumAccessUserWith(COMPLETE, new List<String>{ HELD_SET }), NEEDS);
		TestUsers.onRunningProfileWith(SYSTEM_ADMIN, new List<String>{ HELD_SET });
	}

	private static User partlyEquipped() {
		return TestUsers.fromSetup(PARTLY);
	}

	private static User fullyEquipped() {
		return TestUsers.fromSetup(COMPLETE);
	}

	private static void need(List<String> entries) {
		StandardAccessCheck.needs = new Map<String, List<String>>{ HELD_SET => entries };
	}

	private static String contacts() {
		return Contact.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural();
	}

	@IsTest
	static void aPersonMissingContactEditIsToldEveryKindTheyLack() {
		need(NEEDS);
		System.runAs(TestUsers.admin()) {
			User person = partlyEquipped();

			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(person.Id);
			Test.stopTest();

			Assert.isTrue(result.userName.contains(PARTLY), 'Names the person: ' + result.userName);
			String contact = Contact.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabel();
			String address = Schema.SObjectType.Contact.fields.MailingAddress.getLabel();
			String reports = Schema.SObjectType.PermissionSet.fields.PermissionsRunReports.getLabel();
			Assert.areEqual(
				new List<String>{
					contacts() + ': Edit',
					contact + ' fields (Edit): Account Name',
					contact +
					' fields (Read, Edit): ' +
					address,
					'User permissions: ' + reports
				},
				result.missing,
				'What they have, such as reading accounts, is not listed'
			);
		}
	}

	@IsTest
	static void aPersonWithEverythingLacksNothing() {
		need(NEEDS);
		System.runAs(TestUsers.admin()) {
			User person = fullyEquipped();

			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(person.Id);
			Test.stopTest();

			Assert.areEqual(new List<String>(), result.missing);
		}
	}

	@IsTest
	static void accessFromAPermissionSetGroupCounts() {
		need(NEEDS);
		System.runAs(TestUsers.admin()) {
			User person = TestUsers.fromSetup(BARE);
			Integer before = StandardAccessCheck.forUser(person.Id).missing.size();
			giveThroughGroup(person, fullyEquipped());

			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(person.Id);
			Test.stopTest();

			Assert.areNotEqual(0, before, 'They lacked it until the group was assigned');
			Assert.areEqual(new List<String>(), result.missing, 'The group gives all of it');
		}
	}

	/** Puts the standard access set `equipped` holds in a group, and gives `person` the group. */
	private static void giveThroughGroup(User person, User equipped) {
		System.runAs(TestUsers.setupRunner()) {
			Id standardSetId = [
				SELECT PermissionSetId
				FROM PermissionSetAssignment
				WHERE
					AssigneeId = :equipped.Id
					AND PermissionSet.IsOwnedByProfile = FALSE
					AND PermissionSet.Name != :HELD_SET
				LIMIT 1
			]
			.PermissionSetId;
			PermissionSetGroup staffAccess = new PermissionSetGroup(
				DeveloperName = 'Test_Standard_Access',
				MasterLabel = 'Test Standard Access'
			);
			insert as system staffAccess;
			insert as system new PermissionSetGroupComponent(
				PermissionSetGroupId = staffAccess.Id,
				PermissionSetId = standardSetId
			);
			Test.calculatePermissionSetGroup(staffAccess.Id);
			assignGroup(person, staffAccess.Id);
		}
	}

	private static void assignGroup(User person, Id groupId) {
		System.runAs(TestUsers.setupRunner()) {
			insert as system new PermissionSetAssignment(AssigneeId = person.Id, PermissionSetGroupId = groupId);
		}
	}

	@IsTest
	static void aSystemAdministratorsProfileReachesEveryObject() {
		need(new List<String>{ 'object:Contact:RCEDVM', 'object:DuplicateRecordSet:RCED' });
		System.runAs(TestUsers.admin()) {
			User person = TestUsers.fromSetup(SYSTEM_ADMIN);

			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(person.Id);
			Test.stopTest();

			Assert.areEqual(new List<String>(), result.missing, 'Modify All Data covers them');
		}
	}

	/** A role is a group, so what it needs is what BarnCRM Staff Access inside it needs. */
	@IsTest
	static void aRoleNeedsWhatTheSetsInsideItNeed() {
		PermissionSetGroup role = TestDataFactory.prepareRoleGroup('Team_Member');
		StandardAccessCheck.needs = new Map<String, List<String>>{
			'BarnCRM_Staff' => new List<String>{ 'object:Contact:M' }
		};
		System.runAs(TestUsers.admin()) {
			User person = fullyEquipped();
			assignGroup(person, role.Id);

			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(person.Id);
			Test.stopTest();

			Assert.areEqual(new List<String>{ contacts() + ': Modify All' }, result.missing);
		}
	}

	@IsTest
	static void theShippedNeedsOfBarnCrmAdminAreMetByTheAccessTheGuideLists() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			StandardAccessCheck.Result result = StandardAccessCheck.forUser(UserInfo.getUserId());
			Test.stopTest();

			Assert.areEqual(new List<String>(), result.missing);
		}
	}

	@IsTest
	static void thePageGetsTheAnswerAndOnlyAnAdminMayAsk() {
		need(NEEDS);
		System.runAs(TestUsers.admin()) {
			User person = partlyEquipped();
			AccessController.AccessResult refused;

			Test.startTest();
			AccessController.AccessResult allowed = AccessController.getMissingStandardAccess(person.Id);
			AccessController.AccessResult invalid = AccessController.getMissingStandardAccess('not an Id');
			System.runAs(person) {
				refused = AccessController.getMissingStandardAccess(person.Id);
			}
			Test.stopTest();

			Assert.isTrue(allowed.success, 'An admin gets an answer: ' + allowed.message);
			Assert.areEqual(4, allowed.missingStandardAccess.size(), 'One line per kind');
			Assert.isTrue(allowed.userName.contains(PARTLY));
			Assert.areEqual(AccessController.ERROR_INVALID_INPUT, invalid.errorCode);
			Assert.isFalse(refused.success, 'Who has which access is for people who manage it');
			Assert.areEqual(AccessController.ERROR_NO_PERMISSION, refused.errorCode);
			Assert.isNull(refused.missingStandardAccess);
		}
	}

	/** Nobody is without a profile, so an answer without one is not the whole of their access. */
	@IsTest
	static void accessThatCannotBeReadIsNeverCalledMissing() {
		System.runAs(TestUsers.admin()) {
			String prefix = User.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix();

			Test.startTest();
			AccessController.AccessResult result = AccessController.getMissingStandardAccess(prefix + '000000000001');
			Test.stopTest();

			Assert.isFalse(result.success);
			Assert.areEqual(BarnHelp.text('Core', 'Core_Access_StandardUnreadable'), result.message);
			Assert.isNull(result.missingStandardAccess);
		}
	}
}
