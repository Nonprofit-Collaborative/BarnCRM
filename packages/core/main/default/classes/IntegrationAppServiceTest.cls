/**
 * The products BarnCRM recognizes: whether each one's objects are in the org, and which installed
 * ones overlap a BarnCRM module. The org's objects are injected, so no test depends on what happens
 * to be installed where it runs.
 */
@IsTest(testFor='ApexClass:IntegrationAppService')
private class IntegrationAppServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static Integration_App__mdt product(String name, String detection, String relatedModule) {
		return new Integration_App__mdt(
			DeveloperName = name,
			MasterLabel = name.replace('_', ' '),
			Detection_Objects__c = detection,
			Related_Module__c = relatedModule
		);
	}

	/** A packaged object's key in the global describe: lower case, joined by two underscores. */
	private static String named(String prefix, String objectName) {
		return (prefix + '__' + objectName).toLowerCase();
	}

	@IsTest
	static void aProductIsInstalledWhenOneOfItsObjectsIsInTheOrg() {
		System.runAs(TestUsers.admin()) {
			IntegrationAppService.catalogOverride = new List<Integration_App__mdt>{
				product('Packaged', 'acme.Thing__c', null),
				product('Plain', 'Plain_Thing__c', null),
				product('Either', 'nope.One__c;acme.Two__c', null),
				product('Absent', 'nope.One__c', null),
				product('Unknowable', null, null)
			};
			IntegrationAppService.objectNamesOverride = new Set<String>{
				named('acme', 'Thing__c'),
				'plain_thing__c',
				named('acme', 'Two__c')
			};

			Test.startTest();
			Set<String> detected = IntegrationAppService.detectedKeys();
			Test.stopTest();

			Assert.isTrue(detected.contains('Packaged'), 'A packaged object is found by its prefix');
			Assert.isTrue(detected.contains('Plain'), 'An unpackaged object is found by its name');
			Assert.isTrue(detected.contains('Either'), 'Any one of the objects is enough');
			Assert.isFalse(detected.contains('Absent'), 'No object here means not installed');
			Assert.isFalse(detected.contains('Unknowable'), 'A row naming no object cannot be told');
		}
	}

	@IsTest
	static void onlyAnInstalledProductWithARelatedModuleIsAnOverlap() {
		System.runAs(TestUsers.admin()) {
			IntegrationAppService.catalogOverride = new List<Integration_App__mdt>{
				product('Overlap', 'acme.Job__c', 'BarnCRM Volunteers'),
				product('Absent_Overlap', 'acme.Missing__c', 'BarnCRM Programs'),
				product('Complement', 'acme.Other__c', null)
			};
			IntegrationAppService.objectNamesOverride = new Set<String>{
				named('acme', 'Job__c'),
				named('acme', 'Other__c')
			};

			Test.startTest();
			List<IntegrationAppService.Overlap> overlaps = IntegrationAppService.installedOverlaps();
			Test.stopTest();

			Assert.areEqual(1, overlaps.size(), 'Only the installed product that overlaps a module');
			Assert.areEqual('Overlap', overlaps[0].name, 'Named by its label');
			Assert.areEqual('BarnCRM Volunteers', overlaps[0].relatedModule, 'With the module it overlaps');
		}
	}

	@IsTest
	static void orgCheckupNamesEachInstalledOverlapInOneInformationFinding() {
		System.runAs(TestUsers.admin()) {
			IntegrationAppService.catalogOverride = new List<Integration_App__mdt>{
				product('Volunteer_App', 'acme.Job__c', 'BarnCRM Volunteers'),
				product('Course_App', 'acme.Course__c', 'BarnCRM Programs')
			};
			IntegrationAppService.objectNamesOverride = new Set<String>();
			Assert.isNull(HealthCheckOrgShapeChecks.overlappingAppsFinding(), 'Nothing installed, nothing said');

			IntegrationAppService.objectNamesOverride = new Set<String>{
				named('acme', 'Job__c'),
				named('acme', 'Course__c')
			};
			IntegrationAppService.migrationInstalledOverride = false;
			HealthCheckService.Finding finding = HealthCheckOrgShapeChecks.overlappingAppsFinding();
			Assert.areEqual('overlapping_apps', finding.getKey(), 'One finding for every overlap');
			Assert.areEqual(HealthCheckService.SEVERITY_INFO, finding.getSeverity(), 'Information only');
			Assert.isTrue(finding.getDetail().contains('Volunteer App'), 'Names the first product');
			Assert.isTrue(finding.getDetail().contains('BarnCRM Programs'), 'And the module the second overlaps');
			Assert.isNull(finding.getFixTarget(), 'No Migration package, nothing to open');

			IntegrationAppService.migrationInstalledOverride = true;
			Assert.isTrue(
				HealthCheckOrgShapeChecks.overlappingAppsFinding().getFixTarget().endsWith('Migration_Assistant'),
				'With the Migration package, the fix opens the Migration Assistant'
			);
		}
	}

	@IsTest
	static void theShippedCatalogNamesNothingWhileNothingIsInstalled() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			IntegrationAppService.objectNamesOverride = new Set<String>();
			List<IntegrationAppService.Overlap> none = IntegrationAppService.installedOverlaps();
			IntegrationAppService.objectNamesOverride = new Set<String>{
				named('GW_Volunteers', 'Volunteers_Settings__c'),
				named('dlrs', 'LookupRollupSummary__c')
			};
			List<IntegrationAppService.Overlap> some = IntegrationAppService.installedOverlaps();
			Test.stopTest();

			Assert.isTrue(none.isEmpty(), 'No overlapping product is named while none is installed');
			Set<String> names = new Set<String>();
			for (IntegrationAppService.Overlap overlap : some) {
				names.add(overlap.name);
			}
			Assert.isTrue(names.contains('Volunteers for Salesforce (V4S)'), 'V4S once installed');
			Assert.isTrue(names.contains('Declarative Lookup Rollup Summaries'), 'DLRS once installed');
			Assert.areEqual(2, some.size(), 'The others stay unnamed');
		}
	}

	@IsTest
	static void theOrgsObjectsAreReadFromTheRealDescribeWhenNothingIsInjected() {
		System.runAs(TestUsers.admin()) {
			IntegrationAppService.catalogOverride = new List<Integration_App__mdt>{
				product('Real', 'Account', null),
				product('Missing', 'zzz.Not_Here__c', null)
			};

			Test.startTest();
			Set<String> detected = IntegrationAppService.detectedKeys();
			Test.stopTest();

			Assert.isTrue(detected.contains('Real'), 'An object the org has is found by describe');
			Assert.isFalse(detected.contains('Missing'), 'One it does not have is not');
		}
	}

	@IsTest
	static void aKitRowBecomesAKitReference() {
		System.runAs(TestUsers.admin()) {
			List<Migration_Kit__mdt> kits = IntegrationAppService.kits();
			for (Migration_Kit__mdt kit : kits) {
				IntegrationAppService.KitRef ref = IntegrationAppService.kitRef(kit);
				Assert.areEqual(kit.DeveloperName, ref.key, 'Keyed by developer name');
				Assert.areEqual(kit.MasterLabel, ref.label, 'Labeled by its label');
			}
			IntegrationAppService.migrationInstalledOverride = true;
			Assert.isTrue(IntegrationAppService.migrationInstalled(), 'The override stands in for detection');
		}
	}
}
