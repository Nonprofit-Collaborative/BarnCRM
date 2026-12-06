/**
 * Org Checkup's one Site check for every public feature: quiet while no module serves public
 * pages; a module that does, with no active Site, is named; Site guest users missing a module's
 * guest set are named Site by Site and given it by the fix, as the viewer; a guest user that can
 * read people is an error; a module turned off, or whose answer fails, is left out.
 * Modules are stand-ins (`ModuleExtensions.stubForTest`) and Sites a test's (`PublicSites`).
 */
@IsTest(testFor='ApexClass:PublicSiteChecks, ApexClass:PublicSiteExtension')
private class PublicSiteChecksTest {
	/** A Core permission set that grants no record access, standing in for a module's guest set. */
	private static final String GUEST_SET = 'BarnCRM_Bulk_Delete';

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
		TestUsers.standardUser('GuestBare');
	}

	private class Serving implements PublicSiteExtension {
		private Boolean serves;
		private Boolean fails;

		public Serving(Boolean serves, Boolean fails) {
			this.serves = serves;
			this.fails = fails;
		}

		public String guestPermissionSet() {
			return GUEST_SET;
		}

		public Boolean servesPublicPages() {
			if (fails) {
				throw new IllegalArgumentException('A module that cannot answer');
			}
			return serves;
		}
	}

	private static void modules(Map<String, PublicSiteExtension> byKey) {
		ModuleExtensions.stubForTest(PublicSiteExtension.class, 'None', null, true);
		for (String key : byKey.keySet()) {
			ModuleExtensions.stubForTest(PublicSiteExtension.class, key, byKey.get(key), true);
		}
	}

	private static PublicSites.SiteInfo site(String name, Id guestUserId) {
		PublicSites.SiteInfo info = new PublicSites.SiteInfo();
		info.name = name;
		info.guestUserId = guestUserId;
		info.url = 'https://' + name.deleteWhitespace().toLowerCase() + '.example.org';
		return info;
	}

	private static String guestSetLabel() {
		return SetupObjectSelector.permissionSet(GUEST_SET).Label;
	}

	@IsTest
	static void quietWhileNoModuleServesPublicPages() {
		System.runAs(TestUsers.admin()) {
			modules(new Map<String, PublicSiteExtension>{ 'Zz_Quiet' => new Serving(false, false) });
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>());

			Assert.isNull(new PublicSiteChecks.SiteMissingCheck().run(), 'No Site needed');
			Assert.isNull(new PublicSiteChecks.GuestAccessCheck().run(), 'No guest to check');
			Assert.isNull(new PublicSiteChecks.GuestReadsPeopleCheck().run(), 'Nothing public');
		}
	}

	@IsTest
	static void aServingModuleWithNoSiteIsNamedAndOneThatFailsOrIsOffIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			modules(
				new Map<String, PublicSiteExtension>{
					'Zz_Forms' => new Serving(true, false),
					'Zz_Broken' => new Serving(true, true),
					'Zz_Off' => new Serving(true, false)
				}
			);
			TestDataFactory.putSetting('Modules_Turned_Off__c', 'Zz_Off');
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>());

			HealthCheckService.Finding missing = new PublicSiteChecks.SiteMissingCheck().run();

			Assert.isNotNull(missing, 'No active Site');
			Assert.areEqual('public_site_missing', missing.getKey());
			Assert.areEqual(HealthCheckService.SEVERITY_WARNING, missing.getSeverity());
			Assert.isTrue(missing.getDetail().contains('Zz_Forms'), 'The serving module is named');
			Assert.isFalse(missing.getDetail().contains('Zz_Off'), 'A module turned off is not');
			Assert.isFalse(missing.getDetail().contains('Zz_Broken'), 'One that failed is left out');
			Assert.isNull(new PublicSiteChecks.GuestAccessCheck().run(), 'No guest without a Site');
		}
	}

	@IsTest
	static void aGuestMissingTheSetIsNamedAndTheFixGivesItAsTheViewer() {
		User bare = TestUsers.standardUser('GuestBare');
		User covered = TestUsers.standardUserWith('GuestCovered', new List<String>{ GUEST_SET });
		// The fix assigns as the viewer, so it needs the Assign Permission Sets an admin's own
		// profile gives in a customer org.
		User dana = TestUsers.grantAccess(TestUsers.admin(), new List<String>{ 'user:AssignPermissionSets' });
		System.runAs(dana) {
			modules(new Map<String, PublicSiteExtension>{ 'Zz_Forms' => new Serving(true, false) });
			PublicSites.setSitesForTest(
				new List<PublicSites.SiteInfo>{
					site('Open Site', bare.Id),
					site('Ready Site', covered.Id),
					site('Guestless Site', null)
				}
			);
			String expected = 'Open Site: ' + guestSetLabel();

			Assert.isNull(new PublicSiteChecks.SiteMissingCheck().run(), 'A Site is active');
			HealthCheckService.Finding found = new PublicSiteChecks.GuestAccessCheck().run();
			Assert.isNotNull(found, 'Reported');
			Assert.areEqual('public_site_guest_access', found.getKey());
			Assert.isTrue(found.getDetail().contains(expected), 'The Site and set: ' + found.getDetail());
			Assert.isFalse(found.getDetail().contains('Ready Site'), 'One that holds the set is not named');
			Assert.areEqual(new List<String>{ expected }, HealthCheckService.fixScope(PublicSiteChecks.FIX_KEY));

			Test.startTest();
			String done = PublicSiteChecks.runFix(new List<String>{ expected, 'Gone Site: Anything' });
			Test.stopTest();

			Assert.isTrue(done.contains(expected), 'Says what it did');
			Assert.isFalse(done.contains('Gone Site'), 'And only that');
			Assert.isTrue(PublicSiteChecks.fixScope().isEmpty(), 'Given');
			Assert.isNull(new PublicSiteChecks.GuestAccessCheck().run(), 'Nothing left to give');
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :bare.Id AND PermissionSet.Name = :GUEST_SET
					WITH SYSTEM_MODE
				]
			);
		}
	}

	@IsTest
	static void aGuestThatCanReadPeopleIsAnError() {
		User reader = TestUsers.peopleReaderWith('GuestReader', new List<String>());
		// The Standard User profile reads accounts and contacts, so the guest who reads nobody
		// is on Minimum Access.
		User bare = TestUsers.minimumAccessUserWith('GuestNobody', new List<String>());
		System.runAs(TestUsers.admin()) {
			modules(new Map<String, PublicSiteExtension>{ 'Zz_Forms' => new Serving(true, false) });
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>{ site('Bare Site', bare.Id) });
			Assert.isNull(new PublicSiteChecks.GuestReadsPeopleCheck().run(), 'A guest that reads nobody');

			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>{ site('Open Site', reader.Id) });
			HealthCheckService.Finding found = new PublicSiteChecks.GuestReadsPeopleCheck().run();

			Assert.isNotNull(found, 'Reported');
			Assert.areEqual('public_site_guest_reads_people', found.getKey());
			Assert.areEqual(HealthCheckService.SEVERITY_ERROR, found.getSeverity());
		}
	}
}
