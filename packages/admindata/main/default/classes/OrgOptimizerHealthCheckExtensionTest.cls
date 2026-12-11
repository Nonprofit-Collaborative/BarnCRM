/**
 * OrgOptimizerHealthCheckExtension: an administrator gets the storage findings and one finding
 * per unused setup check that found something, a check that could not run is named in one
 * finding, and someone who cannot manage settings gets nothing.
 */
@IsTest(testFor='ApexClass:OrgOptimizerHealthCheckExtension')
private class OrgOptimizerHealthCheckExtensionTest {
	@TestSetup
	static void createTestUsers() {
		TestUsers.admin();
		TestUsers.withPermissionSets(new List<String>{ 'BarnCRM_Staff' });
	}

	private static Map<String, HealthCheckService.Finding> byKey(List<HealthCheckService.Finding> findings) {
		Map<String, HealthCheckService.Finding> result = new Map<String, HealthCheckService.Finding>();
		for (HealthCheckService.Finding finding : findings) {
			result.put(finding.getKey(), finding);
		}
		return result;
	}

	@IsTest
	static void anAdministratorGetsTheStorageFindings() {
		System.runAs(TestUsers.admin()) {
			OrgLimitReader.useLimitsForTest(
				new Map<String, List<Integer>>{ 'DataStorageMB' => new List<Integer>{ 190, 200 } }
			);

			Test.startTest();
			Map<String, HealthCheckService.Finding> found = byKey(new OrgOptimizerHealthCheckExtension().findings());
			Test.stopTest();

			HealthCheckService.Finding storage = found.get('org_optimizer_storage_limits');
			Assert.isNotNull(storage, 'Storage and Limits is a finding.');
			Assert.areEqual(HealthCheckService.SEVERITY_ERROR, storage.getSeverity(), '95% or more is an error.');
			Assert.isNotNull(found.get('org_optimizer_barncrm_storage'), 'What BarnCRM Stores is a finding.');
		}
	}

	@IsTest
	static void someoneWhoCannotManageSettingsGetsNothing() {
		User staff = TestUsers.withPermissionSets(new List<String>{ 'BarnCRM_Staff' });
		System.runAs(staff) {
			Test.startTest();
			List<HealthCheckService.Finding> found = new OrgOptimizerHealthCheckExtension().findings();
			Test.stopTest();

			Assert.isTrue(found.isEmpty(), 'Only administrators are asked.');
		}
	}

	@IsTest
	static void eachCheckThatFoundSomethingIsOneFindingWithItsSetupPage() {
		System.runAs(TestUsers.admin()) {
			OrgOptimizerSetupChecks.Result result = new OrgOptimizerSetupChecks.Result();
			OrgOptimizerSetupChecks.Finding sets = new OrgOptimizerSetupChecks.Finding();
			sets.key = 'unassignedPermissionSets';
			sets.count = 2;
			sets.examples = new List<String>{ 'Old Set', 'Spare Set' };
			sets.setupUrl = '/lightning/setup/PermSets/home';
			OrgOptimizerSetupChecks.Finding apex = new OrgOptimizerSetupChecks.Finding();
			apex.key = 'apexOldApi';
			apex.kind = OrgOptimizerSetupChecks.KIND_DEBT;
			apex.count = 1001;
			apex.moreThan = true;
			apex.setupUrl = '/lightning/setup/ApexClasses/home';
			OrgOptimizerSetupChecks.Finding users = new OrgOptimizerSetupChecks.Finding();
			users.key = 'inactiveUsers';
			users.count = 0;
			OrgOptimizerSetupChecks.Finding reports = new OrgOptimizerSetupChecks.Finding();
			reports.key = 'staleReports';
			reports.failed = true;
			result.findings = new List<OrgOptimizerSetupChecks.Finding>{ sets, apex, users, reports };

			Test.startTest();
			Map<String, HealthCheckService.Finding> found = byKey(
				OrgOptimizerHealthCheckExtension.setupFindings(result)
			);
			Test.stopTest();

			Assert.areEqual(3, found.size(), 'Two checks found something, and one could not run.');
			HealthCheckService.Finding setsFinding = found.get('org_optimizer_setup_unassignedPermissionSets');
			Assert.isTrue(setsFinding.getDetail().contains('Old Set, Spare Set'), 'Names the examples.');
			Assert.areEqual('/lightning/setup/PermSets/home', setsFinding.getFixTarget(), 'Opens its Setup page.');
			Assert.areEqual(HealthCheckService.SEVERITY_INFO, setsFinding.getSeverity(), 'Information only.');
			Assert.isTrue(
				found.get('org_optimizer_setup_apexOldApi').getDetail().contains('1,000') ||
				found.get('org_optimizer_setup_apexOldApi').getDetail().contains('1000'),
				'A count at the cap says more than the cap.'
			);
			Assert.isNull(found.get('org_optimizer_setup_inactiveUsers'), 'Nothing found, nothing said.');
			Assert.isTrue(
				found.get('org_optimizer_setup_not_checked')
					.getDetail()
					.contains(
						String.format(Label.Core_OrgOptimizer_CheckStaleReports, new List<Object>{ result.reportDays })
					),
				'The check that could not run is named.'
			);
		}
	}
}
