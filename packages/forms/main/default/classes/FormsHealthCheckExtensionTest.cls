/**
 * Public forms' Org Checkup: quiet with no public form; with one, it reports processing not
 * scheduled (and schedules it), and tells Core's Site check it serves public pages with Forms
 * Public Guest.
 */
@IsTest(testFor='ApexClass:FormsHealthCheckExtension')
private class FormsHealthCheckExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(FormsTestData.ADMIN);
	}

	private static User admin() {
		return TestUsers.adminWith(FormsTestData.ADMIN);
	}

	private static Set<String> keys(List<HealthCheckService.Finding> findings) {
		// Read through JSON: the finding's fields are Core's and not namespace accessible.
		Set<String> found = new Set<String>();
		for (Object finding : (List<Object>) JSON.deserializeUntyped(JSON.serialize(findings))) {
			found.add(String.valueOf(((Map<String, Object>) finding).get('key')));
		}
		return found;
	}

	@IsTest
	static void quietWithNoPublicForm() {
		System.runAs(admin()) {
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>());
			FormsTestData.volunteerInterest();
			FormsHealthCheckExtension extension = new FormsHealthCheckExtension();
			Assert.isTrue(extension.findings().isEmpty(), 'Nothing to say');
			Assert.isFalse(extension.servesPublicPages(), 'No public page to serve');
		}
	}

	@IsTest
	static void aPublicFormWithNoProcessingIsReportedAndFixed() {
		System.runAs(admin()) {
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>());
			FormsTestData.publicVolunteerInterest(50);
			FormsHealthCheckExtension extension = new FormsHealthCheckExtension();

			Set<String> found = keys(extension.findings());
			Assert.isTrue(found.contains(FormsHealthCheckExtension.FIX_SCHEDULE), 'Not scheduled: ' + found);
			Assert.isTrue(extension.servesPublicPages(), 'A published public form needs a Site');
			Assert.areEqual(FormsHealthCheckExtension.GUEST_PERMISSION_SET, extension.guestPermissionSet());
			Assert.isNotNull(extension.fixLabel(FormsHealthCheckExtension.FIX_SCHEDULE), 'Labelled');
			Assert.isNull(extension.fixLabel('other'), 'Not its key');
			Assert.isNull(extension.runFix('other', new List<String>()), 'Not its key');

			Test.startTest();
			String done = extension.runFix(
				FormsHealthCheckExtension.FIX_SCHEDULE,
				extension.fixScope(FormsHealthCheckExtension.FIX_SCHEDULE)
			);
			Test.stopTest();
			Assert.isNotNull(done, 'Says what it did');
			Assert.isTrue(FormPublicProcessor.isScheduled(), 'Scheduled');
		}
	}

	@IsTest
	static void theBuilderLinksAPublicFormOnEachSite() {
		System.runAs(admin()) {
			PublicSites.SiteInfo site = new PublicSites.SiteInfo();
			site.name = 'Zzforms Site';
			site.url = 'https://zzforms.example.org';
			PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>{ site });
			Form__c form = FormsTestData.publicVolunteerInterest(50);

			Assert.areEqual(
				'https://zzforms.example.org' + FormsSites.pagePath() + '?form=' + form.Id,
				FormBuilderController.getBuilder(form.Id).publicLinks[0],
				'The builder links the form'
			);
		}
	}
}
