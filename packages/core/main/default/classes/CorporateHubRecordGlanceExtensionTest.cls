/**
 * Board Service at a Glance: Ade chairs the board and sees the seat on his page; his
 * organization sees the seat its people hold; a person whose term ended, or a viewer without
 * Governance Hub, gets no card.
 */
@IsTest(testFor='ApexClass:CorporateHubRecordGlanceExtension')
private class CorporateHubRecordGlanceExtensionTest {
	private static final String ADMIN_SET = 'Governance_Hub_Admin';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN_SET);
	}

	private static Map<String, Object> view(RecordGlance.Card card) {
		return card == null ? null : (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(card));
	}

	private static Board__c board() {
		Board__c board = new Board__c(Name = 'Board of Directors', Type__c = 'Board', Status__c = 'Active');
		insert as user board;
		return board;
	}

	@IsTest
	static void aMemberAndTheirOrganizationSeeTheSeat() {
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			Account organization = AccountKindsTestData.organization('Glance Board Co');
			insert organization;
			Contact ade = TestDataFactory.person(
				new Contact(FirstName = 'Ade', LastName = 'Zzglance', Primary_Affiliation__c = organization.Id)
			);
			insert as user ade;
			insert as user new Board_Member__c(
				Board__c = board().Id,
				Person__c = ade.Id,
				Role__c = 'Chair',
				Term_Start__c = Date.today().addYears(-1),
				Term_End__c = Date.today().addYears(1)
			);

			Test.startTest();
			Map<String, Object> person = view(new CorporateHubRecordGlanceExtension().glance(ade.Id));
			Map<String, Object> account = view(new CorporateHubRecordGlanceExtension().glance(organization.Id));
			Test.stopTest();

			Assert.isNotNull(person, 'Ade gets the card');
			Assert.areEqual(
				BarnHelp.text('CorporateHub', 'CorporateHub_Glance_Title'),
				person.get('title'),
				'The title'
			);
			List<Object> tiles = (List<Object>) person.get('tiles');
			Assert.areEqual(3, tiles.size(), 'Board, role and term end for one seat');
			Assert.areEqual('Board of Directors', ((Map<String, Object>) tiles[0]).get('textValue'), 'The board');
			Assert.isNotNull(account, 'His organization gets the card');
			Assert.areEqual(
				1,
				(Decimal) ((Map<String, Object>) ((List<Object>) account.get('tiles'))[0]).get('numberValue'),
				'One seat held by its people'
			);
		}
	}

	@IsTest
	static void anEndedTermOrNoAccessGetsNoCard() {
		User reader = TestUsers.peopleReaderWith('GlanceHubReader', new List<String>{ 'BarnCRM_Read_Only' });
		Contact dee;
		System.runAs(TestUsers.adminWith(ADMIN_SET)) {
			dee = TestDataFactory.person(new Contact(FirstName = 'Dee', LastName = 'Zzglance'));
			insert as user dee;
			Board__c board = board();
			insert as user new Board_Member__c(
				Board__c = board.Id,
				Person__c = dee.Id,
				Role__c = 'Member',
				Term_Start__c = Date.today().addYears(-4),
				Term_End__c = Date.today().addYears(-1)
			);
			Assert.isNull(new CorporateHubRecordGlanceExtension().glance(dee.Id), 'An ended term, no card');
			insert as user new Board_Member__c(
				Board__c = board.Id,
				Person__c = dee.Id,
				Role__c = 'Member',
				Term_Start__c = Date.today(),
				Term_End__c = Date.today().addYears(2)
			);
		}
		System.runAs(reader) {
			Assert.isNull(new CorporateHubRecordGlanceExtension().glance(dee.Id), 'No Governance Hub access, no card');
		}
	}
}
