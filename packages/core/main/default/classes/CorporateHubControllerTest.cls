/**
 * The Governance Hub page and panels: Maria sees what she has to read, what is due and which
 * agreements need a decision; the document panel counts who has read it; a refusal reaches the
 * person in their own words.
 */
@IsTest(testFor='ApexClass:CorporateHubController')
private class CorporateHubControllerTest {
	private static final String ADMIN_SET = 'Governance_Hub_Admin';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN_SET);
	}

	private static Library_Document__c policy() {
		Library_Document__c document = new Library_Document__c(
			Name = 'Conflict of Interest',
			Status__c = 'Active',
			Version__c = 1,
			Requires_Acknowledgment__c = true
		);
		insert document;
		return document;
	}

	@IsTest
	static void theHomePageListsRequestsDueObligationsAndAgreements() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Library_Document__c document = policy();
			CorporateHubController.requestAcknowledgments(document.Id, null);
			insert new Compliance_Obligation__c(
				Name = 'Annual report',
				Status__c = 'Active',
				Due_Date__c = Date.today().addDays(10)
			);
			insert new Compliance_Obligation__c(
				Name = 'Far away',
				Status__c = 'Active',
				Due_Date__c = Date.today().addDays(200)
			);
			insert new Agreement__c(
				Name = 'Office lease',
				Status__c = 'Active',
				Start_Date__c = Date.today().addYears(-1),
				End_Date__c = Date.today().addDays(60),
				Notice_Days__c = 30
			);

			CorporateHubController.Home home = CorporateHubController.getHome();

			Assert.isTrue(home.canManage, 'Maria manages the hub');
			Assert.isTrue(home.firstRun, 'No board yet, and Maria may create one');
			Assert.areEqual(1, home.requests.size(), 'Her own request');
			Assert.areEqual(document.Id, home.requests[0].recordId, 'Opens the policy');
			Assert.areEqual(1, home.obligations.size(), 'Only the one due within 60 days');
			Assert.areEqual('Annual report', home.obligations[0].name, 'The annual report');
			Assert.areEqual(1, home.agreements.size(), 'The lease');
			Assert.areEqual(Date.today().addDays(30), home.agreements[0].due, 'By its notice date');
		}
	}

	@IsTest
	static void theFirstRunPanelGoesOnceABoardExists() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			insert new Board__c(Name = 'Board', Type__c = 'Board', Status__c = 'Active');
			Test.startTest();
			CorporateHubController.Home home = CorporateHubController.getHome();
			Test.stopTest();
			Assert.isFalse(home.firstRun, 'A board exists, so the page opens on its lists');
		}
	}

	@IsTest
	static void theFiguresCountOverdueObligationsAndWhatIsActive() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			insert new List<Board__c>{
				new Board__c(Name = 'Board', Type__c = 'Board', Status__c = 'Active'),
				new Board__c(Name = 'Old Committee', Type__c = 'Board', Status__c = 'Inactive')
			};
			insert new List<Compliance_Obligation__c>{
				new Compliance_Obligation__c(
					Name = 'Late',
					Status__c = 'Active',
					Due_Date__c = Date.today().addDays(-3)
				),
				new Compliance_Obligation__c(
					Name = 'Soon',
					Status__c = 'Active',
					Due_Date__c = Date.today().addDays(3)
				),
				new Compliance_Obligation__c(Name = 'Paused', Status__c = 'Off', Due_Date__c = Date.today().addDays(-3))
			};
			insert new List<Agreement__c>{
				new Agreement__c(Name = 'Lease', Status__c = 'Active', Start_Date__c = Date.today().addYears(-1)),
				new Agreement__c(Name = 'Draft deal', Status__c = 'Draft')
			};

			Test.startTest();
			Map<String, Integer> figures = CorporateHubController.getHome().figures;
			Test.stopTest();

			Assert.areEqual(1, figures.get('overdue'), 'Only the active obligation past its due date');
			Assert.areEqual(1, figures.get('agreements'), 'Only the active agreement');
			Assert.areEqual(1, figures.get('boards'), 'Only the active board');
		}
	}

	@IsTest
	static void theDocumentPanelCountsWhoHasReadIt() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Library_Document__c document = policy();
			Integer asked = CorporateHubController.requestAcknowledgments(document.Id, null);
			CorporateHubController.DocumentStatus before = CorporateHubController.getDocumentStatus(document.Id);
			CorporateHubController.acknowledge(CorporateHubController.getHome().requests[0].id);
			CorporateHubController.DocumentStatus after = CorporateHubController.getDocumentStatus(document.Id);

			Assert.areEqual(1, before.version, 'Version 1');
			Assert.isTrue(before.needsAcknowledgment, 'Needs reading');
			Assert.isTrue(before.canEdit, 'Maria can edit it');
			Assert.areEqual(asked, before.outstanding, 'Everyone asked is outstanding');
			Assert.areEqual(asked, before.people.size(), 'One line each');
			Assert.areEqual(1, after.acknowledged, 'Maria has read it');
			Assert.areEqual(asked - 1, after.outstanding, 'The rest have not');

			CorporateHubController.markReviewed(document.Id);
			CorporateHubController.publishNewVersion(document.Id);
			Assert.areEqual(2, CorporateHubController.getDocumentStatus(document.Id).version, 'Version 2');
			CorporateHubController.retire(document.Id);
			Assert.areEqual('Retired', CorporateHubController.getDocumentStatus(document.Id).status, 'Retired');
		}
	}

	@IsTest
	static void completingACycleAndAddingTemplatesGoThroughThePage() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Compliance_Obligation__c row = new Compliance_Obligation__c(
				Name = 'Insurance',
				Status__c = 'Active',
				Recurrence__c = 'Yearly',
				Due_Date__c = Date.today()
			);
			insert row;

			Id cycleId = CorporateHubController.completeCycle(row.Id, null, 'Done', 'Renewed');
			Integer added = CorporateHubController.addMissingTemplates();

			Assert.isNotNull(cycleId, 'A cycle to attach evidence to');
			Assert.isTrue(added > 0, 'The shipped templates');
		}
	}

	@IsTest
	static void aRefusalIsShownInItsOwnWordsAndAnythingElseIsLogged() {
		User sam = TestUsers.standardUserWith('Sam', new List<String>{ 'BarnCRM_Staff', 'Governance_Hub_Staff' });
		System.runAs(sam) {
			try {
				CorporateHubController.addMissingTemplates();
				Assert.fail('Staff cannot add templates');
			} catch (AuraHandledException expected) {
				Assert.areEqual(
					BarnHelp.text('CorporateHub', 'CorporateHub_Policy_NoPermission'),
					expected.getMessage(),
					'In its own words'
				);
			}
		}
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Library_Document__c gone = policy();
			delete gone;
			Id missing = gone.Id;
			try {
				CorporateHubController.getDocumentStatus(missing);
				Assert.fail('No such document');
			} catch (AuraHandledException expected) {
				Assert.areEqual(
					BarnHelp.text('CorporateHub', 'CorporateHub_Error_Generic'),
					expected.getMessage(),
					'One message'
				);
			}
		}
		Test.getEventBus().deliver();
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Context__c = 'CorporateHubController'
				WITH SYSTEM_MODE
			],
			'Logged'
		);
	}
}
