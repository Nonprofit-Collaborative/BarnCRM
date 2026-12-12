/**
 * Tests for ProfilePermissionCleanup: BarnCRM's custom permissions come off every
 * profile but System Administrator, from Turn On BarnCRM and from the Org Checkup fix.
 *
 * A custom permission cannot be created with DML, so each test grants Manage BarnCRM Settings,
 * which Core ships, to a profile and reads back whether the grant is still there. The org's
 * namespace decides whether the removal acts at all, so each test sets it, and passes in an
 * org with a namespace or without one.
 */
@IsTest(testFor='ApexClass:ProfilePermissionCleanup, ApexClass:HealthCheckFixes, ApexClass:CorePostInstall')
private class ProfilePermissionCleanupTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
		TestUsers.standardProfileId();
	}

	@IsTest
	static void aPermissionShippedToNobodyComesOffSystemAdministratorToo() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			// As if no BarnCRM permission set granted Manage BarnCRM Settings.
			ProfilePermissionCleanup.grantedBySetsForTest = new Set<Id>();
			Id adminGrant = grant(new List<Id>(ProfilePermissionCleanup.administratorProfileIds())[0]);

			Test.startTest();
			ProfilePermissionCleanup.remove(null, 'ProfilePermissionCleanupTest');
			Test.stopTest();

			Assert.isFalse(exists(adminGrant), 'A permission shipped to nobody leaves System Administrator.');
		}
	}

	@IsTest
	static void everyProfileButSystemAdministratorLosesThePermission() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			Set<Id> administrators = ProfilePermissionCleanup.administratorProfileIds();
			Assert.isFalse(administrators.isEmpty(), 'Every org has the System Administrator profile.');
			Assert.isFalse(
				administrators.contains(TestUsers.standardProfileId()),
				'Standard User is not taken for System Administrator.'
			);
			Id standardGrant = grant(TestUsers.standardProfileId());
			Id adminGrant = grant(new List<Id>(administrators)[0]);

			Test.startTest();
			Integer removed = ProfilePermissionCleanup.remove(null, 'ProfilePermissionCleanupTest');
			Test.stopTest();

			Assert.isTrue(removed >= 1, 'At least the Standard User grant is removed.');
			Assert.isFalse(exists(standardGrant), 'Standard User no longer holds Manage BarnCRM Settings.');
			Assert.isTrue(exists(adminGrant), 'System Administrator keeps it.');
		}
	}

	@IsTest
	static void healthCheckNamesTheProfileAndItsFixRemovesTheGrant() {
		User admin = TestUsers.admin();
		String profileName = [SELECT Name FROM Profile WHERE Id = :TestUsers.standardProfileId() WITH SYSTEM_MODE].Name;
		String permissionLabel = [
			SELECT MasterLabel
			FROM CustomPermission
			WHERE Id = :SetupObjectSelector.customPermissionId(HealthCheckService.MANAGE_SETTINGS)
			WITH SYSTEM_MODE
		]
		.MasterLabel;
		Id standardGrant;
		// The grant is a setup object write and the fix writes a change history row, so they
		// run as two separate users' blocks, as the platform requires in a test.
		System.runAs(admin) {
			ProfilePermissionCleanup.managedForTest = true;
			standardGrant = grant(TestUsers.standardProfileId());
		}
		System.runAs(admin) {
			HealthCheckService.Finding finding = new ProfilePermissionCleanup.HealthCheck().run();

			Assert.isNotNull(finding, 'A profile holding a BarnCRM permission is reported.');
			Assert.areEqual('profile_permissions', finding.key, 'The finding has its key.');
			Assert.areEqual(HealthCheckService.SEVERITY_ERROR, finding.severity, 'It is an error.');
			Assert.areEqual(HealthCheckService.CATEGORY_ACCESS, finding.category, 'It is about access.');
			Assert.areEqual(
				HealthCheckService.FIX_ACTION_PREFIX + ProfilePermissionCleanup.FIX_KEY,
				finding.fixTarget,
				'Its fix removes the permissions.'
			);
			String entry = entryFor(finding.fixScope, profileName);
			Assert.isNotNull(entry, 'The scope names the profile.');
			Assert.isTrue(entry.contains(permissionLabel), 'The scope names the permission: ' + entry);
			Assert.isTrue(finding.detail.contains(profileName), 'The finding names the profile.');
			Assert.areEqual(
				finding.fixScope,
				HealthCheckService.fixScope(ProfilePermissionCleanup.FIX_KEY),
				'The fix scope is what the finding showed.'
			);

			Test.startTest();
			String outcome = HealthCheckFixes.apply(ProfilePermissionCleanup.FIX_KEY, finding.fixScope);
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_ProfilePermissions_FixStarted'),
				outcome,
				'The panel says the removal started.'
			);
			Assert.isFalse(exists(standardGrant), 'The queued removal took the permission off the profile.');
		}
	}

	@IsTest
	static void finishSetupQueuesTheRemovalOnce() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			Id standardGrant = grant(TestUsers.standardProfileId());

			Test.startTest();
			ProfilePermissionCleanup.startQuietly();
			Integer queued = Limits.getQueueableJobs();
			Test.stopTest();

			Assert.areEqual(1, queued, 'Asked once, queued once.');
			Assert.isFalse(exists(standardGrant), 'The queued job removed the profile grant.');
		}
	}

	@IsTest
	static void finishSetupIsNotStoppedWhenTheOrgIsBusy() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			AsyncStarter.busyForTest = true;
			Id standardGrant = grant(TestUsers.standardProfileId());

			Test.startTest();
			ProfilePermissionCleanup.startQuietly();
			Test.stopTest();

			Assert.isTrue(exists(standardGrant), 'Nothing ran, and nothing was thrown.');
		}
	}

	@IsTest
	static void anOrgWithNoNamespaceIsLeftAlone() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = false;
			Id standardGrant = grant(TestUsers.standardProfileId());

			Test.startTest();
			ProfilePermissionCleanup.startQuietly();
			Integer queued = Limits.getQueueableJobs();
			List<String> scope = ProfilePermissionCleanup.scope();
			HealthCheckService.Finding finding = new ProfilePermissionCleanup.HealthCheck().run();
			Test.stopTest();

			Assert.areEqual(0, queued, 'Nothing is queued without a namespace.');
			Assert.isTrue(scope.isEmpty(), 'Nothing is reported without a namespace.');
			Assert.isNull(finding, 'No finding without a namespace.');
			Assert.isTrue(exists(standardGrant), 'The grant is left as it was.');
		}
	}

	@IsTest
	static void withNoSystemAdministratorProfileFoundNothingIsRemoved() {
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			ProfilePermissionCleanup.noAdministratorForTest = true;
			Id standardGrant = grant(TestUsers.standardProfileId());

			Test.startTest();
			Boolean refused = false;
			try {
				ProfilePermissionCleanup.remove(null, 'ProfilePermissionCleanupTest');
			} catch (ProfilePermissionCleanup.CleanupException expected) {
				refused = true;
			}
			// The queued job logs the same refusal and never throws.
			new ProfilePermissionCleanup.Job(null, 'ProfilePermissionCleanupTest').execute(null);
			Test.stopTest();

			Assert.isTrue(refused, 'The removal refuses when it cannot tell the administrator profile.');
			Assert.isTrue(exists(standardGrant), 'Nothing was removed.');
		}
	}

	/** Gives the profile Manage BarnCRM Settings, unless it has it, and returns the grant. */
	private static Id grant(Id profileId) {
		Id permissionId = SetupObjectSelector.customPermissionId(HealthCheckService.MANAGE_SETTINGS);
		Id parentId = [
			SELECT Id
			FROM PermissionSet
			WHERE IsOwnedByProfile = TRUE AND ProfileId = :profileId
			WITH SYSTEM_MODE
			LIMIT 1
		]
		.Id;
		for (SetupEntityAccess existing : [
			SELECT Id
			FROM SetupEntityAccess
			WHERE ParentId = :parentId AND SetupEntityId = :permissionId
			WITH SYSTEM_MODE
		]) {
			return existing.Id;
		}
		SetupEntityAccess access = new SetupEntityAccess(ParentId = parentId, SetupEntityId = permissionId);
		insert as system access;
		return access.Id;
	}

	private static Boolean exists(Id accessId) {
		return [SELECT COUNT() FROM SetupEntityAccess WHERE Id = :accessId WITH SYSTEM_MODE] == 1;
	}

	private static String entryFor(List<String> scope, String profileName) {
		for (String entry : scope) {
			if (entry.startsWith(profileName + ': ')) {
				return entry;
			}
		}
		return null;
	}
}
