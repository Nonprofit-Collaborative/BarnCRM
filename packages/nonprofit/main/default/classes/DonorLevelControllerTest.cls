/**
 * What the Donor Levels page shows and what it refuses.
 *
 * The refusals matter as much as the model: a recalculation writes to every donor record in the
 * org, so it is not something a user without the settings permission may start, and it is not
 * something to start at all while levels are switched off.
 */
@IsTest(testFor='ApexClass:DonorLevelController')
private class DonorLevelControllerTest {
	private static final String PERMISSION_SET = 'DonorLevelsTestAccess';

	// Levels on, placed by Total Giving. A store value lasts one transaction, so it is put here.
	static {
		ModuleSettings.setForTest('Donor_Levels_Enabled', true);
		ModuleSettings.setForTest('Donor_Level_Source_Field', 'Total_Giving__c');
	}

	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			insert new List<Donor_Level__c>{
				new Donor_Level__c(Name = 'Friend', Minimum_Amount__c = 100, Maximum_Amount__c = 1000),
				new Donor_Level__c(Name = 'Sustainer', Minimum_Amount__c = 1000, Maximum_Amount__c = 5000),
				new Donor_Level__c(Name = 'Retired Circle', Minimum_Amount__c = 50000, Active__c = false)
			};
			// The permission set is a setup object; it cannot share a transaction with the rows
			// above unless it is written as the same user in a separate context.
			System.runAs(new User(Id = UserInfo.getUserId())) {
				SettingsTestPermissions.grantTo(PERMISSION_SET, UserInfo.getUserId());
			}

		}
	}

	@IsTest
	static void theLadderComesBackLowestFirstWithItsDonorCounts() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			// The totals are written in system mode, as the rollup engine writes them.
			insert as system new List<Account>{
				TestDataFactory.organization(new Account(Name = 'The Nolan Family', Total_Giving__c = 2500)),
				TestDataFactory.organization(new Account(Name = 'The Garcia Family', Total_Giving__c = 1200))
			};
			insert as system TestDataFactory.person(new Contact(LastName = 'Reyes', Total_Giving__c = 300));

			Test.startTest();
			DonorLevelController.LadderModel model = DonorLevelController.getLadder();
			Test.stopTest();

			Assert.isTrue(model.enabled, 'Levels were turned on in setup.');
			Assert.areEqual(3, model.rungs.size(), 'Every rung is listed, retired ones included.');
			Assert.areEqual(
				'Friend',
				model.rungs[0].name,
				'The ladder reads lowest first, which is how the guide describes it.'
			);
			Assert.areEqual(
				1,
				model.rungs[0].donorCount,
				'One contact has given 300, which is a Friend, and accounts and contacts are counted ' +
				'together because both carry levels.'
			);
			Assert.areEqual(2, model.rungs[1].donorCount, 'Two households have totals inside the Sustainer band.');
			Assert.areEqual(
				0,
				model.rungs[2].donorCount,
				'A retired rung holds nobody here, and it is still shown so nobody wonders where it ' + 'went.'
			);
			Assert.areEqual(
				'Total Giving',
				model.sourceFieldLabel,
				'Maria reads the label of the total, never its API name.'
			);
			Assert.isTrue(model.canRecalculate, 'This user was granted Manage BarnCRM Settings in setup.');
		}
	}

	@IsTest
	static void aRetiredRungIsStillListedSoNobodyWondersWhereItWent() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Test.startTest();
			DonorLevelController.LadderModel model = DonorLevelController.getLadder();
			Test.stopTest();

			Assert.areEqual(
				50000,
				model.rungs[2].minimumAmount,
				'The retired rung still reports the amount it starts at.'
			);
			Assert.isFalse(model.rungs[2].active, 'The page has to be able to show it as inactive.');
		}
	}

	@IsTest
	static void recalculationStartsAJobAndCanBeSeenToHaveRun() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			insert as system TestDataFactory.organization(
				new Account(Name = 'The Okafor Family', Total_Giving__c = 4000)
			);

			Test.startTest();
			Id jobId = DonorLevelController.recalculate();
			Test.stopTest();

			Assert.isNotNull(jobId, 'The page needs a job to have started to tell Maria it has.');
			Assert.areEqual(
				'Sustainer',
				[
					SELECT Donor_Level__r.Name
					FROM Account
					WHERE Name = 'The Okafor Family'
					LIMIT 1
				]
				.Donor_Level__r.Name,
				'After the recalculation the donor is on the rung a total of 4000 earns.'
			);
		}
	}

	@IsTest
	static void recalculationIsRefusedWhileLevelsAreOff() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			ModuleSettings.setForTest('Donor_Levels_Enabled', false);

			String message;
			try {
				DonorLevelController.recalculate();
			} catch (AuraHandledException refused) {
				message = refused.getMessage();
			}

			Assert.areEqual(
				BarnHelp.text('Giving', 'Giving_DonorLevels_TurnOnFirst'),
				message,
				'Placing donors while the feature is off would be work nobody asked for, and the ' +
				'message says what to do instead.'
			);
		}
	}

	@IsTest
	static void aUserWithoutTheSettingsPermissionCannotRecalculate() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			User standard;
			// A user is setup data, made by an administrator: the test admin cannot see profiles.
			System.runAs(TestUsers.setupRunner()) {
				standard = SettingsTestPermissions.buildStandardUser('Sam', 'Rivera', 'srivera');
				insert as system standard;
			}

			String message;
			System.runAs(standard) {
				try {
					DonorLevelController.recalculate();
				} catch (AuraHandledException refused) {
					message = refused.getMessage();
				}
			}

			Assert.areEqual(
				BarnHelp.text('Giving', 'Giving_DonorLevels_NotPermitted'),
				message,
				'A recalculation writes to every donor in the org, so it needs the settings ' +
				'permission and says so in words Maria can act on.'
			);
		}
	}

	@IsTest
	static void staffReadTheLadderButCannotRecalculateIt() {
		User staff = TestUsers.standardUserWith('LevelStaff', new List<String>{ 'BarnCRM_Staff', 'Fundraising_Staff' });
		DonorLevelController.LadderModel model;
		String message;

		Test.startTest();
		System.runAs(staff) {
			model = DonorLevelController.getLadder();
			try {
				DonorLevelController.recalculate();
			} catch (AuraHandledException refused) {
				message = refused.getMessage();
			}
		}
		Test.stopTest();

		Assert.areEqual(3, model.rungs.size(), 'Staff see every rung.');
		Assert.areEqual('Friend', model.rungs[0].name, 'Lowest first.');
		Assert.isFalse(model.canRecalculate, 'And no Recalculate button.');
		Assert.areEqual(
			BarnHelp.text('Giving', 'Giving_DonorLevels_NotPermitted'),
			message,
			'A crafted call is refused.'
		);
		Assert.areEqual(
			0,
			[SELECT COUNT() FROM AsyncApexJob WHERE CreatedById = :staff.Id WITH SYSTEM_MODE],
			'No recalculation started.'
		);
	}
}
