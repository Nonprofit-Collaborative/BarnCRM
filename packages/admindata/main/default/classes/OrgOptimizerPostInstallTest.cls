/**
 * Maria installs the Org Optimizer package and can open Org Optimizer straight away: she and
 * every BarnCRM Admin holder hold Org Optimizer Admin, and nothing in the install can fail it.
 * The same install sets up Advanced Reporting and the Migration Assistant.
 */
@IsTest(testFor='ApexClass:OrgOptimizerPostInstall')
private class OrgOptimizerPostInstallTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static Integer setsHeldBy(Id userId, String setName) {
		return [
			SELECT COUNT()
			FROM PermissionSetAssignment
			WHERE AssigneeId = :userId AND PermissionSet.Name = :setName
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void theInstallerGetsTheAdminSetOnce() {
		System.runAs(TestUsers.admin()) {
			Id fresh = TestDataFactory.createUser('Installer', new List<String>()).Id;
			Id alreadyHolding = TestDataFactory.createUser('Holder', new List<String>{ 'Org_Optimizer_Admin' }).Id;

			Test.startTest();
			Test.testInstall(new OrgOptimizerPostInstall(), null);
			System.enqueueJob(new ModuleAccessSyncs.Job(OrgOptimizerPostInstall.MODULE_KEY, fresh));
			System.enqueueJob(new ModuleAccessSyncs.Job(OrgOptimizerPostInstall.MODULE_KEY, alreadyHolding));
			Test.stopTest();

			Assert.areEqual(1, setsHeldBy(fresh, 'Org_Optimizer_Admin'), 'The installer holds it');
			Assert.areEqual(1, setsHeldBy(alreadyHolding, 'Org_Optimizer_Admin'), 'Never twice');
		}
	}

	@IsTest
	static void theInstallRunsEveryAreasSetup() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Test.testInstall(new OrgOptimizerPostInstall(), null);
			Test.stopTest();

			Set<String> ran = ModuleSetups.ran();
			for (String key : new List<String>{ 'orgoptimizer', 'reporting', 'migration' }) {
				Assert.isTrue(ran.contains(key), key + ' setup ran with the package install');
			}
		}
	}

	/** Advanced Reporting and Migration Assistant give their own sets with the same install. */
	@IsTest
	static void theOtherAreasGiveTheirSets() {
		System.runAs(TestUsers.admin()) {
			Id fresh = TestDataFactory.createUser('Installer', new List<String>()).Id;
			Id holding = TestDataFactory.createUser('Holder', new List<String>{ 'Migration_Admin' }).Id;
			User member = TestUsers.standardUser('Member');
			insert as system new PermissionSetAssignment(
				AssigneeId = member.Id,
				PermissionSetGroupId = TestDataFactory.prepareRoleGroup('Team_Member').Id
			);

			Test.startTest();
			Test.testInstall(new OrgOptimizerPostInstall(), null);
			for (String areaKey : OrgOptimizerPostInstall.OTHER_AREAS) {
				System.enqueueJob(new ModuleAccessSyncs.Job(areaKey, fresh));
			}
			System.enqueueJob(new ModuleAccessSyncs.Job('Migration', holding));
			Test.stopTest();

			Assert.areEqual(1, setsHeldBy(fresh, 'Advanced_Reporting_Admin'), 'The installer holds it');
			Assert.areEqual(1, setsHeldBy(fresh, 'Migration_Admin'), 'The installer holds it');
			Assert.areEqual(1, setsHeldBy(holding, 'Migration_Admin'), 'Never twice');
			Assert.areEqual(1, setsHeldBy(member.Id, 'Advanced_Reporting_Staff'), 'Team Member holds Staff');
		}
	}

	@IsTest
	static void aMissingContextDoesNothingAndSetupNeverThrows() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			new OrgOptimizerPostInstall().onInstall(null);
			new OrgOptimizerPostInstall().runSetup(null);
			Test.stopTest();

			Assert.areEqual(
				2,
				[
					SELECT COUNT()
					FROM PermissionSet
					WHERE Name IN ('Org_Optimizer_Admin', 'Org_Optimizer')
					WITH SYSTEM_MODE
				],
				'Both sets ship with the package'
			);
		}
	}
}
