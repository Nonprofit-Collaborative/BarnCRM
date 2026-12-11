/**
 * The account tab sets follow the Account Tabs setting: the chosen set goes to everyone holding a
 * BarnCRM role, nobody holds one that is not chosen, and the nightly step queues the sync. A
 * module's own sets go to the role holders through the same audience logic.
 */
@IsTest(testFor='ApexClass:TabAccessService')
private class TabAccessServiceTest {
	private static final String PRIYA = 'Nair';
	private static final String SAM = 'Okafor';
	private static final String TEAM_MEMBER = 'Mensah';

	@TestSetup
	static void createTestUsers() {
		System.runAs(TestUsers.admin()) {
			TestUsers.standardUserWith(PRIYA, new List<String>{ 'BarnCRM_Record_Finder_And_Export' });
			TestUsers.standardUserWith(SAM, new List<String>{ TabAccessService.ACCOUNTS_TAB });
			TestUsers.standardUserWith(TEAM_MEMBER, new List<String>{ 'BarnCRM_Staff' });
		}
	}

	@IsTest
	static void aRefusedAssignmentNamesItsPermissionSetAndUser() {
		System.runAs(TestUsers.admin()) {
			PermissionSet tabSet = [
				SELECT Id, Name
				FROM PermissionSet
				WHERE Name = :TabAccessService.ACCOUNTS_TAB
				LIMIT 1
			];
			Id userId = UserInfo.getUserId();
			List<PermissionSetAssignment> refused = new List<PermissionSetAssignment>{
				new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = tabSet.Id)
			};

			Test.startTest();
			List<String> messages = TabAccessService.refusalMessages(
				refused,
				new List<List<String>>{ new List<String>{ 'delete failed for this entity' } }
			);
			Test.stopTest();

			Assert.areEqual(1, messages.size(), 'One line per error');
			Assert.isTrue(
				messages[0].startsWith('delete failed for this entity'),
				'Keeps what the platform said: ' + messages[0]
			);
			Assert.isTrue(messages[0].contains(tabSet.Name), 'Names the permission set');
			Assert.isTrue(messages[0].contains(String.valueOf(userId)), 'Names the user');
		}
	}

	@IsTest
	static void takesATabSetGivenByHandFromSomeoneOutsideItsChoice() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			TabAccessService.syncNow();
			Test.stopTest();

			Assert.isTrue(
				accountSetsOf(userId(SAM)).isEmpty(),
				'The Accounts tab is not chosen, so Sam no longer holds its set'
			);
		}
	}

	@IsTest
	static void aLargeOrgIsDoneASliceAtATime() {
		System.runAs(TestUsers.admin()) {
			TabAccessService.rowsPerRun = 2;

			Test.startTest();
			Boolean more = TabAccessService.syncNow();
			Test.stopTest();

			Assert.isTrue(more, 'More than two assignments do not fit in a slice of two');
		}
	}

	@IsTest
	static void givesAModuleSetToARolesHoldersAndTakesNothing() {
		System.runAs(TestUsers.admin()) {
			User reader = TestUsers.standardUser('Reader');
			insert as system new PermissionSetAssignment(
				AssigneeId = reader.Id,
				PermissionSetGroupId = TestDataFactory.prepareRoleGroup('Read_Only').Id
			);
			List<String> audience = new List<String>{ 'BarnCRM_Read_Only' };
			// Core's tests can name no module set, so a tab set stands in for one.
			TabAccessService.coreSetPrefix = 'Not_Core_';
			String moduleSet = TabAccessService.ACCOUNTS_TAB;

			Test.startTest();
			Boolean noRoom = TabAccessService.giveToHolders(moduleSet, audience, 0, 'Test');
			Boolean more = TabAccessService.giveToHolders(moduleSet, audience, 100, 'Test');
			Boolean missing = TabAccessService.giveToHolders('No_Such_Set', audience, 100, 'Test');
			Test.stopTest();

			Assert.isTrue(noRoom, 'A budget of nothing leaves the role holder for later');
			Assert.isFalse(more, 'Then everyone is done in one pass');
			Assert.isFalse(missing, 'A set this org lacks is skipped');
			Assert.isTrue(
				accountSetsOf(reader.Id).contains(moduleSet),
				'The Read Only role holder, through the group, gets the set'
			);
			Assert.isFalse(accountSetsOf(userId(PRIYA)).contains(moduleSet), 'Someone outside the audience does not');
			Assert.isTrue(
				accountSetsOf(userId(SAM)).contains(moduleSet),
				'And a set given by hand is never taken away'
			);
		}
	}

	@IsTest
	static void givesAModuleSetToOneRoleNotAnother() {
		System.runAs(TestUsers.admin()) {
			User reader = TestUsers.standardUser('Looker');
			User member = TestUsers.standardUser('Member');
			insert as system new List<PermissionSetAssignment>{
				new PermissionSetAssignment(
					AssigneeId = reader.Id,
					PermissionSetGroupId = TestDataFactory.prepareRoleGroup('Read_Only').Id
				),
				new PermissionSetAssignment(
					AssigneeId = member.Id,
					PermissionSetGroupId = TestDataFactory.prepareRoleGroup('Team_Member').Id
				)
			};
			List<String> roles = new List<String>{ 'Read_Only' };
			// Core's tests can name no module set, so a tab set stands in for one.
			TabAccessService.coreSetPrefix = 'Not_Core_';
			String moduleSet = TabAccessService.ACCOUNTS_TAB;

			Test.startTest();
			Boolean noRoom = TabAccessService.giveToGroupHolders(moduleSet, roles, 0, 'Test');
			Boolean more = TabAccessService.giveToGroupHolders(moduleSet, roles, 100, 'Test');
			Boolean again = TabAccessService.giveToGroupHolders(moduleSet, roles, 100, 'Test');
			Boolean missing = TabAccessService.giveToGroupHolders('No_Such_Set', roles, 100, 'T');
			Boolean noRoles = TabAccessService.giveToGroupHolders('Module_Set', null, 100, 'T');
			Test.stopTest();

			Assert.isTrue(noRoom, 'A budget of nothing leaves the role holder for later');
			Assert.isFalse(more, 'Then everyone is done in one pass');
			Assert.isFalse(again, 'And a second pass finds nobody left');
			Assert.isFalse(missing, 'A set this org lacks is skipped');
			Assert.isFalse(noRoles, 'No roles gives nothing');
			Assert.isTrue(accountSetsOf(reader.Id).contains(moduleSet), 'The Read Only role holder gets the set');
			Assert.isFalse(
				accountSetsOf(member.Id).contains(moduleSet),
				'The Team Member, holding another role, does not'
			);
		}
	}

	@IsTest
	static void byRoleSkipsInactivePeopleAndThoseHoldingTheSetThroughAGroup() {
		System.runAs(TestUsers.admin()) {
			Id coordinatorRole = TestDataFactory.prepareRoleGroup('Read_Only').Id;
			User gone = TestUsers.standardUser('Gone');
			User grouped = TestUsers.standardUser('Grouped');
			// A role of the org's own that already includes the stand-in module set.
			PermissionSetGroup ownRole = new PermissionSetGroup(
				DeveloperName = 'Test_Module_Role',
				MasterLabel = 'Test Module Role'
			);
			insert as system ownRole;
			insert as system new PermissionSetGroupComponent(
				PermissionSetGroupId = ownRole.Id,
				PermissionSetId = [
					SELECT Id
					FROM PermissionSet
					WHERE Name = :TabAccessService.ACCOUNTS_TAB
					LIMIT 1
				]
				.Id
			);
			Test.calculatePermissionSetGroup(ownRole.Id);
			insert as system new List<PermissionSetAssignment>{
				new PermissionSetAssignment(AssigneeId = gone.Id, PermissionSetGroupId = coordinatorRole),
				new PermissionSetAssignment(AssigneeId = grouped.Id, PermissionSetGroupId = coordinatorRole),
				new PermissionSetAssignment(AssigneeId = grouped.Id, PermissionSetGroupId = ownRole.Id)
			};
			gone.IsActive = false;
			// Deactivating a user is an administrator's change, not the test user's.
			System.runAs(TestUsers.setupRunner()) {
				update as system gone;
			}
			TabAccessService.coreSetPrefix = 'Not_Core_';

			Test.startTest();
			Boolean more = TabAccessService.giveToGroupHolders(
				TabAccessService.ACCOUNTS_TAB,
				new List<String>{ 'Read_Only' },
				100,
				'Test'
			);
			Test.stopTest();

			Assert.isFalse(more, 'Nothing is left');
			Assert.isTrue(accountSetsOf(gone.Id).isEmpty(), 'An inactive role holder is given nothing');
			Assert.isTrue(
				accountSetsOf(grouped.Id).isEmpty(),
				'Someone holding it through a group is not given it again directly'
			);
		}
	}

	@IsTest
	static void givesNoneOfCoresOwnSetsAndNothingWithoutAnAudience() {
		System.runAs(TestUsers.admin()) {
			List<String> refused = new List<String>();

			Test.startTest();
			for (
				String coreSet : new List<String>{
					'BarnCRM_Staff',
					'BarnCRM_Admin',
					'BarnCRM_Metadata_Admin',
					TabAccessService.ACCOUNTS_TAB
				}
			) {
				try {
					TabAccessService.giveToHolders(coreSet, new List<String>{ 'BarnCRM_Read_Only' }, 100, 'Test');
				} catch (IllegalArgumentException expected) {
					refused.add(coreSet);
				}
			}
			try {
				TabAccessService.giveToGroupHolders('BarnCRM_Staff', new List<String>{ 'Read_Only' }, 100, 'Test');
			} catch (IllegalArgumentException expected) {
				refused.add('BarnCRM_Staff by role');
			}
			Boolean noAudience = TabAccessService.giveToHolders('Module_Set', null, 100, 'Test');
			Test.stopTest();

			Assert.areEqual(5, refused.size(), 'Each of Core\'s sets is refused: ' + refused);
			Assert.isFalse(noAudience, 'No audience gives nothing and leaves nothing for later');
		}
	}

	@IsTest
	static void theNightlyStepQueuesTheSync() {
		System.runAs(TestUsers.admin()) {
			Id staff = userId(TEAM_MEMBER);

			Test.startTest();
			NightlyStep step = TabAccessService.step();
			new TabAccessService.NightlyCheck().execute(null);
			Test.stopTest();

			Assert.areEqual(TabAccessService.STEP_KEY, step.key, 'The step keeps its result on its own row');
			Assert.areEqual(
				new Set<String>{ TabAccessService.ORGANIZATIONS_TAB },
				accountSetsOf(staff),
				'The queued sync ran and gave the Staff holder the Organizations tab'
			);
		}
	}

	@IsTest
	static void theDefaultAccountTabIsOrganizations() {
		System.runAs(TestUsers.admin()) {
			Id staff = userId(TEAM_MEMBER);

			Test.startTest();
			TabAccessService.syncNow();
			Test.stopTest();

			Assert.areEqual(
				new Set<String>{ TabAccessService.ORGANIZATIONS_TAB },
				accountSetsOf(staff),
				'Organizations, and no Accounts tab set'
			);
			Assert.isTrue(accountSetsOf(userId(PRIYA)).isEmpty(), 'An extra permission alone is not a BarnCRM role');
		}
	}

	@IsTest
	static void accountsShowsTheAccountsTabAndBothShowsBoth() {
		Id staff = userId(TEAM_MEMBER);
		System.runAs(TestUsers.admin()) {
			TabAccessService.syncNow();
		}
		// A separate block: the platform does not mix the assignments with a settings write.
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SettingsService.saveValues(
				new Map<String, Object>{ 'Account_Tabs__c' => TabAccessService.ACCOUNT_TABS_ACCOUNTS }
			);
			Test.stopTest();

			Assert.areEqual(
				new Set<String>{ TabAccessService.ACCOUNTS_TAB },
				accountSetsOf(staff),
				'The save queued the sync: the Accounts tab instead of Organizations'
			);
			Assert.isTrue(
				accountSetsOf(UserInfo.getUserId()).contains(TabAccessService.ACCOUNTS_TAB),
				'The admin gets the Accounts tab as well'
			);
		}
		System.runAs(TestUsers.admin()) {
			SettingsService.saveValues(
				new Map<String, Object>{ 'Account_Tabs__c' => TabAccessService.ACCOUNT_TABS_BOTH }
			);
		}
		System.runAs(TestUsers.admin()) {
			TabAccessService.syncNow();
			Assert.areEqual(
				new Set<String>{ TabAccessService.ACCOUNTS_TAB, TabAccessService.ORGANIZATIONS_TAB },
				accountSetsOf(staff),
				'Both: both tabs'
			);
		}
	}

	private static Set<String> accountSetsOf(Id userId) {
		Set<String> names = new Set<String>();
		for (PermissionSetAssignment row : [
			SELECT PermissionSet.Name
			FROM PermissionSetAssignment
			WHERE
				AssigneeId = :userId
				AND PermissionSet.Name IN (:TabAccessService.ACCOUNTS_TAB, :TabAccessService.ORGANIZATIONS_TAB)
			WITH SYSTEM_MODE
		]) {
			names.add(row.PermissionSet.Name);
		}
		return names;
	}

	private static Id userId(String lastName) {
		return [
			SELECT Id
			FROM User
			WHERE LastName = :lastName
			WITH SYSTEM_MODE
			ORDER BY CreatedDate DESC
			LIMIT 1
		]
		.Id;
	}
}
