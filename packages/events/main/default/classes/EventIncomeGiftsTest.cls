/**
 * Dana's gala tickets, paid online, are told to Fundraising as gifts: the registrant's, with the
 * attendees' fair market value as the benefit received. Fundraising is a stand-in here, as it may
 * not be installed beside Events.
 */
@IsTest(testFor='ApexClass:EventIncomeGifts, ApexClass:EventPaymentListener')
private class EventIncomeGiftsTest {
	private static final Id CURRENT = UserInfo.getOrganizationId();
	private static final Id OTHER = UserInfo.getUserId();

	/** Fundraising's IncomeGifts as a test sees it. */
	private class FakeGifts implements Callable {
		List<Map<String, Object>> told = new List<Map<String, Object>>();

		public Object call(String action, Map<String, Object> args) {
			Assert.areEqual('record', action, 'Events only records');
			for (Object one : (List<Object>) args.get('gifts')) {
				told.add((Map<String, Object>) one);
			}
			return null;
		}
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Events_Admin');
	}

	private static User staff() {
		return TestUsers.adminWith('Events_Admin');
	}

	/** A paid registration for one 100 ticket, waiting on the current payment. */
	private static Event_Registration__c register(Decimal fairMarketValue) {
		Datetime start = Datetime.now().addDays(30);
		Event__c event = new Event__c(
			Name = 'Spring Gala',
			Status__c = 'Open',
			Format__c = 'In Person',
			Start__c = start,
			End__c = start.addHours(4)
		);
		insert as user event;
		insert as user new Ticket_Type__c(
			Event__c = event.Id,
			Name = 'Dinner',
			Price__c = 100,
			Fair_Market_Value__c = fairMarketValue,
			Active__c = true
		);
		Contact jane = TestDataFactory.person(new Contact(FirstName = 'Jane', LastName = 'Payer'));
		insert as user jane;
		EventRegistrationService.Request request = new EventRegistrationService.Request();
		request.eventId = event.Id;
		request.registrant = new EventPersonMatcher.PersonInput();
		request.registrant.contactId = jane.Id;
		request.source = EventRegistrationService.SOURCE_STAFF;
		Id registrationId = EventRegistrationService.register(request).registrationId;
		update as system new Event_Registration__c(Id = registrationId, Payment_Key__c = CURRENT);
		return new Event_Registration__c(Id = registrationId, Contact__c = jane.Id);
	}

	private static Map<String, Object> report(Id registrationId, Id paymentId, String status) {
		return new Map<String, Object>{
			'paymentId' => paymentId,
			'sourceRecordId' => registrationId,
			'status' => status,
			'amount' => 100.00,
			'amountRefunded' => 0,
			'processor' => 'Stripe'
		};
	}

	@IsTest
	static void aPaidTicketIsToldOnceWithItsFairMarketValue() {
		System.runAs(staff()) {
			Event_Registration__c registration = register(40);
			FakeGifts fake = new FakeGifts();
			EventIncomeGifts.giftsForTest = fake;

			Test.startTest();
			Object answered = new EventPaymentListener()
				.call(
					'paymentsChanged',
					new Map<String, Object>{
						'payments' => new List<Object>{
							report(registration.Id, CURRENT, 'Paid'),
							report(registration.Id, OTHER, 'Paid'),
							report(registration.Id, CURRENT, 'Failed')
						}
					}
				);
			Test.stopTest();

			Assert.areEqual(true, answered, 'A run is handled at once');
			Assert.areEqual(1, fake.told.size(), 'Only the current payment, and only while it holds money');
			Map<String, Object> gift = fake.told[0];
			Assert.areEqual('Events', gift.get('source'), 'From Events');
			Assert.areEqual(String.valueOf(CURRENT), gift.get('key'), 'Keyed by the payment');
			Assert.areEqual('Paid', gift.get('status'), 'Paid');
			Assert.areEqual(100.00, gift.get('amount'), 'What was paid');
			Assert.areEqual(40, gift.get('benefitValue'), 'The ticket fair market value');
			Assert.areEqual(registration.Contact__c, gift.get('contactId'), 'The registrant gives');
			Assert.areEqual('Card', gift.get('paymentMethod'), 'Paid by card');
			Assert.isTrue(
				String.valueOf(gift.get('benefitDescription')).contains('Spring Gala'),
				'The benefit names the event'
			);
		}
	}

	@IsTest
	static void aTicketWithNoFairMarketValueCountsItsPriceAndARefundIsTold() {
		System.runAs(staff()) {
			Event_Registration__c registration = register(null);
			FakeGifts fake = new FakeGifts();
			EventIncomeGifts.giftsForTest = fake;
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(registration.Id, CURRENT, 'Paid'));
			listener.call('paymentChanged', report(registration.Id, CURRENT, 'Refunded'));
			Test.stopTest();

			Assert.areEqual(2, fake.told.size(), 'The payment, then its refund');
			Assert.areEqual(100, fake.told[0].get('benefitValue'), 'No fair market value: the price is the value');
			Assert.areEqual('Refunded', fake.told[1].get('status'), 'The refund is told too');
		}
	}
}
