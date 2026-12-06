/**
 * Membership at a Glance: a member sees their current level, status and end date on the person
 * page, an organization member on the organization page, and a record with no membership, or a
 * viewer without Memberships, gets no card.
 */
@IsTest(testFor='ApexClass:MembershipsRecordGlanceExtension')
private class MembershipsRecordGlanceExtensionTest {
	private static final String ADMIN = 'Memberships_Admin';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN);
	}

	private static Map<String, Object> view(RecordGlance.Card card) {
		return card == null ? null : (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(card));
	}

	private static Membership_Level__c level(String name) {
		Membership_Level__c level = new Membership_Level__c(Name = name, Dues__c = 50, Term_Months__c = 12);
		insert as user level;
		return level;
	}

	@IsTest
	static void aPersonSeesTheirCurrentTermOverAnOlderOne() {
		System.runAs(TestUsers.adminWith(ADMIN)) {
			Contact person = TestDataFactory.person(new Contact(LastName = 'Zzglance Member'));
			insert as user person;
			Membership_Level__c individual = level('Individual');
			insert as user new List<Membership_Term__c>{
				new Membership_Term__c(
					Level__c = individual.Id,
					Contact__c = person.Id,
					Status__c = 'Current',
					Start_Date__c = Date.today().addMonths(-2)
				),
				new Membership_Term__c(
					Level__c = individual.Id,
					Contact__c = person.Id,
					Status__c = 'Pending',
					Start_Date__c = Date.today().addMonths(10)
				)
			};

			Test.startTest();
			Map<String, Object> card = view(new MembershipsRecordGlanceExtension().glance(person.Id));
			Test.stopTest();

			Assert.isNotNull(card, 'A member gets the card');
			Assert.areEqual(BarnHelp.text('Memberships', 'Memberships_Glance_Title'), card.get('title'), 'The title');
			List<Object> tiles = (List<Object>) card.get('tiles');
			Assert.areEqual(3, tiles.size(), 'Level, status and end date');
			Assert.areEqual('Individual', ((Map<String, Object>) tiles[0]).get('textValue'), 'The level');
			Assert.areEqual(
				'Current',
				((Map<String, Object>) tiles[1]).get('textValue'),
				'The current term wins over a later pending one'
			);
		}
	}

	@IsTest
	static void anOrganizationSeesItsOwnMembership() {
		System.runAs(TestUsers.adminWith(ADMIN)) {
			Account organization = AccountKindsTestData.organization('Glance Members Co');
			insert organization;
			insert as user new Membership_Term__c(
				Level__c = level('Corporate').Id,
				Account__c = organization.Id,
				Status__c = 'Lapsed',
				Start_Date__c = Date.today().addYears(-2)
			);

			Map<String, Object> card = view(new MembershipsRecordGlanceExtension().glance(organization.Id));

			Assert.isNotNull(card, 'An organization member gets the card');
			Assert.areEqual(
				'Corporate',
				((Map<String, Object>) ((List<Object>) card.get('tiles'))[0]).get('textValue'),
				'With no current term, the latest one shows'
			);
		}
	}

	@IsTest
	static void noMembershipOrNoAccessGetsNoCard() {
		User reader = TestUsers.peopleReaderWith('GlanceMemReader', new List<String>{ 'BarnCRM_Read_Only' });
		Contact person;
		System.runAs(TestUsers.adminWith(ADMIN)) {
			person = TestDataFactory.person(new Contact(LastName = 'Zzglance Nobody'));
			insert as user person;
			Assert.isNull(new MembershipsRecordGlanceExtension().glance(person.Id), 'No membership, no card');
			insert as user new Membership_Term__c(
				Level__c = level('Student').Id,
				Contact__c = person.Id,
				Status__c = 'Current',
				Start_Date__c = Date.today()
			);
		}
		System.runAs(reader) {
			Assert.isNull(new MembershipsRecordGlanceExtension().glance(person.Id), 'No Memberships access, no card');
		}
	}
}
