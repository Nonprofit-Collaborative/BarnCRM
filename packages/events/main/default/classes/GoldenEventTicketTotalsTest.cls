/**
 * Golden money scenario: event tickets with a fair market value, with every figure worked out by
 * hand. The same scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * The Spring Gala sells three tickets: Dinner at 150 (fair market value 60), Patron at 500 (fair
 * market value 100) and Student at 25 (no fair market value, so its price is its value). Jane
 * books a Dinner ticket for herself, a Dinner ticket for Kim, a Patron ticket for Lee and a Student
 * ticket for Max, and pays online. Max then cannot come.
 *
 * The gift told to Fundraising is Jane's, and its benefit value is what the seated attendees
 * receive. The deductible part, the payment less the benefit, is worked out by the receipt (see
 * GoldenReceiptAmountsTest).
 */
@IsTest(testFor='ApexClass:EventIncomeGifts, ApexClass:EventRegistrationService')
private class GoldenEventTicketTotalsTest {
	private static final Id PAYMENT = UserInfo.getOrganizationId();

	/** Fundraising's IncomeGifts as a test sees it. */
	private class FakeGifts implements Callable {
		List<Map<String, Object>> told = new List<Map<String, Object>>();

		public Object call(String action, Map<String, Object> args) {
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

	private static Ticket_Type__c ticket(Id eventId, String name, Decimal price, Decimal fairMarketValue) {
		return new Ticket_Type__c(
			Event__c = eventId,
			Name = name,
			Price__c = price,
			Fair_Market_Value__c = fairMarketValue,
			Active__c = true
		);
	}

	private static EventRegistrationService.GuestInput guest(Id contactId, Id ticketTypeId) {
		EventRegistrationService.GuestInput input = new EventRegistrationService.GuestInput();
		input.person = new EventPersonMatcher.PersonInput();
		input.person.contactId = contactId;
		input.ticketTypeId = ticketTypeId;
		return input;
	}

	private static Map<String, Object> paid(Id registrationId, Decimal amount, Decimal refunded) {
		return new Map<String, Object>{
			'paymentId' => PAYMENT,
			'sourceRecordId' => registrationId,
			'status' => 'Paid',
			'amount' => amount,
			'amountRefunded' => refunded,
			'processor' => 'Stripe'
		};
	}

	@IsTest
	static void theAmountOwedAndTheBenefitFollowTheSeatedTickets() {
		System.runAs(TestUsers.adminWith('Events_Admin')) {
			Datetime start = Datetime.now().addDays(30);
			Event__c gala = new Event__c(
				Name = 'Spring Gala',
				Status__c = 'Open',
				Format__c = 'In Person',
				Start__c = start,
				End__c = start.addHours(4)
			);
			insert as user gala;
			Ticket_Type__c dinner = ticket(gala.Id, 'Dinner', 150, 60);
			Ticket_Type__c patron = ticket(gala.Id, 'Patron', 500, 100);
			Ticket_Type__c student = ticket(gala.Id, 'Student', 25, null);
			insert as user new List<Ticket_Type__c>{ dinner, patron, student };
			List<Contact> party = new List<Contact>{
				TestDataFactory.person(new Contact(FirstName = 'Jane', LastName = 'Payer')),
				TestDataFactory.person(new Contact(FirstName = 'Kim', LastName = 'Guest')),
				TestDataFactory.person(new Contact(FirstName = 'Lee', LastName = 'Guest')),
				TestDataFactory.person(new Contact(FirstName = 'Max', LastName = 'Guest'))
			};
			insert as user party;

			EventRegistrationService.Request request = new EventRegistrationService.Request();
			request.eventId = gala.Id;
			request.registrant = new EventPersonMatcher.PersonInput();
			request.registrant.contactId = party[0].Id;
			request.ticketType = dinner.Id;
			request.source = EventRegistrationService.SOURCE_STAFF;
			request.guests.add(guest(party[1].Id, dinner.Id));
			request.guests.add(guest(party[2].Id, patron.Id));
			request.guests.add(guest(party[3].Id, student.Id));
			EventRegistrationService.Result result = EventRegistrationService.register(request);
			Id registrationId = result.registrationId;
			update as system new Event_Registration__c(Id = registrationId, Payment_Key__c = PAYMENT);
			FakeGifts gifts = new FakeGifts();
			EventIncomeGifts.giftsForTest = gifts;
			Callable listener = new EventPaymentListener();

			// Owed: 150 (Jane, Dinner) + 150 (Kim, Dinner) + 500 (Lee, Patron) + 25 (Max, Student) = 825.
			Assert.areEqual(825, result.amountOwed, 'What the four tickets cost.');

			Test.startTest();
			listener.call('paymentChanged', paid(registrationId, 825, 0));
			Id maxId = party[3].Id;
			Event_Attendee__c maxSeat = [
				SELECT Id
				FROM Event_Attendee__c
				WHERE Event_Registration__c = :registrationId AND Contact__c = :maxId
				WITH USER_MODE
			];
			EventRegistrationService.setStatus(maxSeat.Id, EventRegistrationService.STATUS_CANCELLED);
			listener.call('paymentChanged', paid(registrationId, 825, 25));
			Test.stopTest();

			Assert.areEqual(2, gifts.told.size(), 'The payment is told before and after Max cancels.');
			// Benefit: 60 (Dinner) + 60 (Dinner) + 100 (Patron) + 25 (Student, its price) = 245.
			Assert.areEqual(245, (Decimal) gifts.told[0].get('benefitValue'), 'What the four receive.');
			// Paid: 825.
			Assert.areEqual(825, (Decimal) gifts.told[0].get('amount'), 'What Jane paid.');

			Event_Registration__c settled = [
				SELECT Amount_Owed__c, Amount_Paid__c
				FROM Event_Registration__c
				WHERE Id = :registrationId
				WITH USER_MODE
			];
			// Owed once Max cannot come: 825 - 25 for the Student ticket = 800.
			Assert.areEqual(800, settled.Amount_Owed__c, 'What the three seated tickets cost.');
			// Paid once Max's 25 is refunded: 825 - 25 = 800, the same as owed.
			Assert.areEqual(800, settled.Amount_Paid__c, 'What Jane has paid, net of the refund.');
			// Benefit once Max cannot come: 245 - 25 for the Student ticket = 220.
			Assert.areEqual(220, (Decimal) gifts.told[1].get('benefitValue'), 'What the three receive.');
		}
	}
}
