/**
 * Events at a Glance: Jo attended a workshop this year and is registered for the gala; her
 * organization sees its people's attendance and the event it sponsors; someone with no events,
 * or a viewer without Events, gets no card.
 */
@IsTest(testFor='ApexClass:EventsRecordGlanceExtension')
private class EventsRecordGlanceExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Events_Admin');
	}

	private static User staff() {
		return TestUsers.adminWith('Events_Admin');
	}

	private static Map<String, Object> view(RecordGlance.Card card) {
		return card == null ? null : (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(card));
	}

	private static Event__c event(String name, Datetime start) {
		Event__c record = new Event__c(
			Name = name,
			Status__c = 'Open',
			Format__c = 'In Person',
			Start__c = start,
			End__c = start.addHours(3)
		);
		insert as user record;
		return record;
	}

	private static void attend(Id eventId, Id contactId, String status) {
		Event_Registration__c registration = new Event_Registration__c(
			Event__c = eventId,
			Contact__c = contactId,
			Status__c = 'Registered',
			Source__c = 'Staff'
		);
		insert as user registration;
		insert as user new Event_Attendee__c(
			Event_Registration__c = registration.Id,
			Contact__c = contactId,
			Status__c = status
		);
	}

	/** Early today, so this year whatever the hour. */
	private static Datetime earlyToday() {
		return Datetime.newInstance(Date.today(), Time.newInstance(0, 0, 1, 0));
	}

	@IsTest
	static void aPersonSeesTheirNextEventAndAttendance() {
		System.runAs(staff()) {
			Account organization = AccountKindsTestData.organization('Glance Lake Org');
			insert organization;
			Contact jo = TestDataFactory.person(
				new Contact(FirstName = 'Jo', LastName = 'Zzglance', Primary_Affiliation__c = organization.Id)
			);
			insert as user jo;
			attend(event('Workshop', earlyToday()).Id, jo.Id, 'Attended');
			attend(event('Gala', Datetime.now().addDays(20)).Id, jo.Id, 'Registered');
			insert as user new Event_Sponsor__c(
				Event__c = event('Summit', earlyToday()).Id,
				Account__c = organization.Id,
				Name = 'Lake Org sponsorship',
				Type__c = 'Sponsorship',
				Status__c = 'Committed',
				Amount__c = 500
			);

			Test.startTest();
			Map<String, Object> person = view(new EventsRecordGlanceExtension().glance(jo.Id));
			Map<String, Object> account = view(new EventsRecordGlanceExtension().glance(organization.Id));
			Test.stopTest();

			Assert.isNotNull(person, 'Jo gets the card');
			Assert.areEqual(BarnHelp.text('Events', 'Events_Glance_Title'), person.get('title'), 'The title');
			List<Object> tiles = (List<Object>) person.get('tiles');
			Assert.areEqual('Gala', ((Map<String, Object>) tiles[0]).get('textValue'), 'The next event');
			Assert.areEqual(1, (Decimal) ((Map<String, Object>) tiles[2]).get('numberValue'), 'Attended this year');

			Assert.isNotNull(account, 'Her organization gets the card');
			List<Object> accountTiles = (List<Object>) account.get('tiles');
			Assert.areEqual(
				1,
				(Decimal) ((Map<String, Object>) accountTiles[0]).get('numberValue'),
				'Attended by its people'
			);
			Assert.areEqual(1, (Decimal) ((Map<String, Object>) accountTiles[1]).get('numberValue'), 'Sponsored');
		}
	}

	@IsTest
	static void nothingToShowOrNoAccessGetsNoCard() {
		User reader = TestUsers.peopleReaderWith('GlanceEvReader', new List<String>{ 'BarnCRM_Read_Only' });
		Contact jo;
		System.runAs(staff()) {
			jo = TestDataFactory.person(new Contact(LastName = 'Zzglance Quiet'));
			insert as user jo;
			Assert.isNull(new EventsRecordGlanceExtension().glance(jo.Id), 'No events, no card');
			attend(event('Workshop', earlyToday()).Id, jo.Id, 'Attended');
		}
		System.runAs(reader) {
			Assert.isNull(new EventsRecordGlanceExtension().glance(jo.Id), 'No Events access, no card');
		}
	}
}
