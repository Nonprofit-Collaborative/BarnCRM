/**
 * OrgOptimizerSetupChecks: every unused setup check runs, a permission set nobody is assigned is
 * found, a check that cannot run is reported as failed without hiding the others, and the
 * thresholds come from BarnCRM Settings within their bounds.
 */
@IsTest(testFor='ApexClass:OrgOptimizerSetupChecks')
private class OrgOptimizerSetupChecksTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static final List<String> KEYS = new List<String>{
		'inactiveUsers',
		'unassignedPermissionSets',
		'staleReports',
		'unusedEmailTemplates',
		'inactiveFlows',
		'jobsOfInactiveUsers',
		'objectsNearFieldLimit',
		'unusedRecordTypes',
		'apexOldApi',
		'triggersOldApi',
		'flowsOldApi',
		'flowsNoDescription'
	};

	private static Map<String, OrgOptimizerSetupChecks.Finding> byKey(OrgOptimizerSetupChecks.Result result) {
		Map<String, OrgOptimizerSetupChecks.Finding> findings = new Map<String, OrgOptimizerSetupChecks.Finding>();
		for (OrgOptimizerSetupChecks.Finding finding : result.findings) {
			findings.put(finding.key, finding);
		}
		return findings;
	}

	@IsTest
	static void findsAPermissionSetNobodyIsAssigned() {
		String name = 'Unused_Setup_Test_Set';
		System.runAs(TestUsers.setupRunner()) {
			insert new PermissionSet(Name = name, Label = 'Aaa Unused Setup Test Set');
		}
		// Null wherever BarnCRM is installed; the namespace in the namespace's own org.
		OrgOptimizerSetupChecks.orgMadeNamespace = [
			SELECT NamespacePrefix
			FROM PermissionSet
			WHERE Name = :name
			WITH SYSTEM_MODE
			LIMIT 1
		]
		.NamespacePrefix;
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			OrgOptimizerSetupChecks.Result result = OrgOptimizerSetupChecks.run();
			Test.stopTest();

			Map<String, OrgOptimizerSetupChecks.Finding> findings = byKey(result);
			Assert.areEqual(KEYS.size(), result.findings.size(), 'One finding per check.');
			for (String key : KEYS) {
				OrgOptimizerSetupChecks.Finding finding = findings.get(key);
				Assert.isNotNull(finding, 'Every check is reported: ' + key);
				Assert.isTrue(finding.setupUrl.startsWith('/lightning/'), 'With its Setup page.');
				Assert.isTrue(finding.failed || finding.count >= 0, 'Either a count or "could not check": ' + key);
				Assert.isTrue(finding.examples.size() <= 5, 'At most five examples.');
			}
			OrgOptimizerSetupChecks.Finding sets = findings.get('unassignedPermissionSets');
			Assert.isFalse(sets.failed, 'Permission sets are readable by an administrator.');
			Assert.isTrue(sets.count >= 1, 'The new permission set has nobody assigned.');
			Assert.isTrue(
				sets.examples.contains('Aaa Unused Setup Test Set') || sets.count > 5,
				'It is named among the examples, which are in label order.'
			);
			Assert.isFalse(findings.get('inactiveUsers').failed, 'Users are always readable.');
		}
	}

	@IsTest
	static void technicalDebtChecksFollowTheOldApiVersionSetting() {
		System.runAs(TestUsers.admin()) {
			Assert.areEqual(
				OrgOptimizerSetupChecks.DEFAULT_API_VERSION,
				OrgOptimizerSetupChecks.apiVersion(),
				'Empty reads as the default.'
			);
			SettingsService.setForTest('Old_Api_Version__c', 5);
			Assert.areEqual(21, OrgOptimizerSetupChecks.apiVersion(), 'Below 21 reads as 21.');
			SettingsService.setForTest('Old_Api_Version__c', 500);
			Assert.areEqual(80, OrgOptimizerSetupChecks.apiVersion(), 'Above 80 reads as 80.');
			// Every class in the org is below version 80, so the check has something to list.
			// BarnCRM's classes are read as the org's own: they are, with no namespace.
			OrgOptimizerSetupChecks.orgMadeNamespace = [
				SELECT NamespacePrefix
				FROM ApexClass
				WHERE Name = 'OrgOptimizerSetupChecksTest'
				WITH SYSTEM_MODE
				LIMIT 1
			]
			.NamespacePrefix;

			OrgOptimizerSetupChecks.Result result = OrgOptimizerSetupChecks.run();

			Assert.areEqual(80, result.apiVersion, 'The titles are told the version in use.');
			Map<String, OrgOptimizerSetupChecks.Finding> findings = byKey(result);
			for (String key : new List<String>{ 'apexOldApi', 'triggersOldApi', 'flowsOldApi', 'inactiveFlows' }) {
				Assert.areEqual(
					OrgOptimizerSetupChecks.KIND_DEBT,
					findings.get(key).kind,
					'A technical debt check: ' + key
				);
			}
			Assert.areEqual(
				OrgOptimizerSetupChecks.KIND_UNUSED,
				findings.get('inactiveUsers').kind,
				'The unused setup checks keep their kind.'
			);
			Assert.isFalse(findings.get('apexOldApi').failed, 'Apex classes are readable.');
			Assert.isTrue(findings.get('apexOldApi').count > 0, 'Classes are on versions below 80.');
		}
	}

	@IsTest
	static void aCheckThatCannotRunDoesNotHideTheOthers() {
		System.runAs(TestUsers.admin()) {
			OrgOptimizerSetupChecks.failCheck = 'staleReports';

			Map<String, OrgOptimizerSetupChecks.Finding> findings = byKey(OrgOptimizerSetupChecks.run());

			OrgOptimizerSetupChecks.Finding reports = findings.get('staleReports');
			Assert.isTrue(reports.failed, 'The broken check says so.');
			Assert.isNull(reports.count, 'With no count.');
			Assert.isFalse(findings.get('inactiveUsers').failed, 'The others still run.');
		}
	}

	@IsTest
	static void readsTheThresholdsFromSettingsWithinBounds() {
		System.runAs(TestUsers.admin()) {
			Assert.areEqual(
				OrgOptimizerSetupChecks.DEFAULT_LOGIN_DAYS,
				OrgOptimizerSetupChecks.loginDays(),
				'Empty reads as the default.'
			);
			SettingsService.setForTest('Unused_Login_Days__c', 5);
			SettingsService.setForTest('Unused_Report_Days__c', 5000);
			Assert.areEqual(30, OrgOptimizerSetupChecks.loginDays(), 'Below 30 reads as 30.');
			Assert.areEqual(1095, OrgOptimizerSetupChecks.reportDays(), 'Above 1095 reads as 1095.');
			SettingsService.setForTest('Unused_Login_Days__c', 120);
			SettingsService.setForTest('Unused_Report_Days__c', 200);

			OrgOptimizerSetupChecks.Result result = OrgOptimizerSetupChecks.run();

			Assert.areEqual(120, result.loginDays, 'The titles are told the days in use.');
			Assert.areEqual(200, result.reportDays, 'Both of them.');
		}
	}
}
