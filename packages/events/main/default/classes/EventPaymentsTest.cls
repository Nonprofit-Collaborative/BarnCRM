/**
 * Dana's gala takes payment online: a form registration that owes money
 * waits with its seat held, the job starts the checkout and emails the link, and what the
 * processor reports confirms, refunds or cancels it. Payments is a stand-in here, as it may not
 * be installed beside Events.
 */
@IsTest(
	testFor='ApexClass:EventPayments, ApexClass:EventPaymentListener, ApexClass:EventCheckoutJob, ApexClass:EventTemplateMail'
)
private class EventPaymentsTest {
	private static final String LINK = 'https://checkout.stripe.com/c/pay/cs_test_1';
	/** Two checkouts of one registration: the link emailed first, and the one staff sent after. */
	private static final Id OLDER = UserInfo.getOrganizationId();
	private static final Id NEWER = UserInfo.getUserId();

	/** BarnCRM Payments' seam as a test sees it. */
	private class FakePayments implements Callable {
		Boolean ready = true;
		String refuseWith;
		List<Map<String, Object>> started = new List<Map<String, Object>>();

		public Object call(String action, Map<String, Object> args) {
			if (action == 'isReady') {
				return ready;
			}
			if (refuseWith != null) {
				throw new IllegalArgumentException(refuseWith);
			}
			started.add(args);
			return new Map<String, Object>{
				'paymentId' => UserInfo.getOrganizationId(),
				'checkoutUrl' => LINK,
				'status' => 'Pending'
			};
		}
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Events_Admin');
	}

	private static User staff() {
		return TestUsers.adminWith('Events_Admin');
	}

	private static FakePayments online(Boolean turnedOn) {
		ModuleSettings.setForTest('Events_Online_Payments', turnedOn);
		SettingsService.setForTest('Payments_Enabled__c', true);
		SettingsService.clearCaches();
		FakePayments fake = new FakePayments();
		EventPayments.apiForTest = fake;
		return fake;
	}

	private static Id register(String source, Decimal price) {
		Datetime start = Datetime.now().addDays(30);
		Event__c event = new Event__c(
			Name = 'Spring Gala',
			Status__c = 'Open',
			Format__c = 'In Person',
			Start__c = start,
			End__c = start.addHours(4)
		);
		insert as user event;
		insert as user new Ticket_Type__c(Event__c = event.Id, Name = 'General', Price__c = price, Active__c = true);
		Contact jane = TestDataFactory.person(
			new Contact(FirstName = 'Jane', LastName = 'Payer', Email = 'jane@example.org')
		);
		// An org's duplicate rule must not stop a test person sharing an email.
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		Database.insert(jane, options, AccessLevel.USER_MODE);
		EventRegistrationService.Request request = new EventRegistrationService.Request();
		request.eventId = event.Id;
		request.registrant = new EventPersonMatcher.PersonInput();
		request.registrant.contactId = jane.Id;
		request.source = source;
		return EventRegistrationService.register(request).registrationId;
	}

	private static Event_Registration__c reload(Id registrationId) {
		return [
			SELECT
				Status__c,
				Payment_Status__c,
				Payment_Key__c,
				Payment_Link__c,
				Amount_Paid__c,
				(SELECT Status__c FROM Attendees__r)
			FROM Event_Registration__c
			WHERE Id = :registrationId
		];
	}

	private static Map<String, Object> report(Id registrationId, String status, Decimal refunded) {
		return report(registrationId, OLDER, status, refunded);
	}

	private static Map<String, Object> report(Id registrationId, Id paymentId, String status, Decimal refunded) {
		return new Map<String, Object>{
			'paymentId' => paymentId,
			'sourceRecordId' => registrationId,
			'status' => status,
			'amount' => 25.00,
			'amountRefunded' => refunded
		};
	}

	private static void makeTemplate() {
		System.runAs(new User(Id = UserInfo.getUserId())) {
			insert new EmailTemplate(
				Name = 'Payment link',
				DeveloperName = EventsSettings.paymentLinkTemplate(),
				TemplateType = 'text',
				FolderId = UserInfo.getUserId(),
				IsActive = true,
				Subject = 'Pay',
				Body = 'Pay here'
			);
		}
	}

	@IsTest
	static void aFormRegistrationThatOwesMoneyWaitsWithItsSeatHeld() {
		System.runAs(staff()) {
			online(true);
			Test.startTest();
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual('Pending Payment', after.Status__c, 'Waits for payment');
			Assert.areEqual(EventPayments.UNPAID, after.Payment_Status__c, 'Unpaid');
			Assert.areEqual('Registered', after.Attendees__r[0].Status__c, 'The seat is held');
			Assert.isTrue(EventPayments.checkoutsQueued, 'The checkout job is queued');
		}
	}

	@IsTest
	static void staffFreeAndSettingOffRegistrationsAreConfirmedAtOnce() {
		System.runAs(staff()) {
			FakePayments fake = online(false);
			Id settingOff = register(EventRegistrationService.SOURCE_FORM, 25);
			online(true);
			Id byStaff = register(EventRegistrationService.SOURCE_STAFF, 25);
			Id free = register(EventRegistrationService.SOURCE_FORM, 0);
			fake = online(true);
			fake.ready = false;
			Id notReady = register(EventRegistrationService.SOURCE_FORM, 25);

			for (Id registrationId : new List<Id>{ settingOff, byStaff, free, notReady }) {
				Event_Registration__c after = reload(registrationId);
				Assert.areEqual('Registered', after.Status__c, 'Confirmed at once');
				Assert.isNull(after.Payment_Status__c, 'No online payment asked for');
			}
		}
	}

	@IsTest
	static void theJobStartsTheCheckoutAndEmailsTheLink() {
		makeTemplate();
		RecordingEmailSender sender = new RecordingEmailSender();
		EventPayments.emailSender = sender;
		System.runAs(staff()) {
			FakePayments fake = online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);

			Test.startTest();
			new EventCheckoutJob().execute(null);
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual(EventPayments.LINK_SENT, after.Payment_Status__c, 'Link sent');
			Assert.areEqual(LINK, after.Payment_Link__c, 'The checkout address is kept');
			Assert.areEqual(
				UserInfo.getOrganizationId(),
				Id.valueOf(after.Payment_Key__c),
				'The payment is the current one'
			);
			Assert.areEqual('Pending Payment', after.Status__c, 'Still waits');
			Assert.areEqual(1, fake.started.size(), 'One checkout');
			Assert.areEqual(25, (Decimal) fake.started[0].get('amount'), 'The amount owed');
			Assert.areEqual(EventPayments.LISTENER, fake.started[0].get('listener'), 'Listener');
			Assert.areEqual(waiting, fake.started[0].get('sourceRecordId'), 'Source');
			Assert.isTrue(
				String.valueOf(fake.started[0].get('successUrl')).startsWith('https://'),
				'A secure return address'
			);
			Assert.areEqual(1, sender.received.size(), 'The link is emailed');
		}
	}

	@IsTest
	static void aRefusedCheckoutMarksThePaymentFailedAndStopsThere() {
		System.runAs(staff()) {
			FakePayments fake = online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			fake.refuseWith = 'The Stripe key was refused.';

			Test.startTest();
			new EventCheckoutJob().execute(null);
			Test.stopTest();

			Assert.areEqual(EventPayments.FAILED, reload(waiting).Payment_Status__c, 'Failed');
		}
	}

	@IsTest
	static void aFailedMarkIsReportedSoTheJobDoesNotChainOnIt() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			Assert.isTrue(EventCheckoutJob.markFailed(waiting), 'A saved mark is reported');
			Assert.areEqual(EventPayments.FAILED, reload(waiting).Payment_Status__c, 'Failed');
			Id gone = Id.valueOf(
				Event_Registration__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() +
				'000000000001'
			);
			Assert.isFalse(EventCheckoutJob.markFailed(gone), 'A mark that did not save is reported');
		}
	}

	@IsTest
	static void anOverlappingRunStartsNoSecondCheckout() {
		makeTemplate();
		EventPayments.emailSender = new RecordingEmailSender();
		System.runAs(staff()) {
			FakePayments fake = online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			Assert.isTrue(EventCheckoutJob.claim(waiting), 'An Unpaid registration is taken');

			Test.startTest();
			new EventCheckoutJob().execute(null);
			Test.stopTest();

			// A second run that read the registration before the first committed checks it again.
			Assert.isFalse(EventCheckoutJob.claim(waiting), 'A registration with a link is not taken again');
			Assert.areEqual(1, fake.started.size(), 'One checkout');
		}
	}

	@IsTest
	static void onlinePaymentsReadAsOffWhileCorePaymentsIsOff() {
		System.runAs(staff()) {
			online(true);
			Assert.isTrue(EventsSettings.onlinePayments(), 'On with Payments on');
			SettingsService.setForTest('Payments_Enabled__c', false);
			SettingsService.clearCaches();
			Assert.isFalse(EventsSettings.onlinePayments(), 'Off while Payments is off');
			Assert.isFalse(EventPayments.takesOnline(), 'No online payment is taken');
			new EventEmailScheduler().execute(null);
			Assert.isFalse(EventPayments.checkoutsQueued, 'No checkout sweep while Payments is off');
		}
	}

	@IsTest
	static void theMorningRunQueuesCheckoutsOnlyWhileOnlinePaymentsAreOn() {
		System.runAs(staff()) {
			online(false);
			new EventEmailScheduler().execute(null);
			Assert.isFalse(EventPayments.checkoutsQueued, 'Nothing queued while payments are off');
			online(true);
			new EventEmailScheduler().execute(null);
			Assert.isTrue(EventPayments.checkoutsQueued, 'Unpaid registrations are swept up');
		}
	}

	@IsTest
	static void thePaymentConfirmsThenRefundsCancel() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			update as system new Event_Registration__c(Id = waiting, Payment_Key__c = UserInfo.getOrganizationId());
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(waiting, 'Paid', 0));
			listener.call('paymentChanged', report(waiting, 'Paid', 0));
			Event_Registration__c paid = reload(waiting);
			listener.call('paymentChanged', report(waiting, 'Paid', 10));
			Event_Registration__c partly = reload(waiting);
			listener.call('paymentChanged', report(waiting, 'Refunded', 25));
			Test.stopTest();

			Assert.areEqual('Registered', paid.Status__c, 'Confirmed on payment');
			Assert.areEqual(EventPayments.PAID, paid.Payment_Status__c, 'Paid');
			Assert.areEqual(25, paid.Amount_Paid__c, 'Amount paid');
			Assert.areEqual(EventPayments.PARTLY_REFUNDED, partly.Payment_Status__c, 'Partly');
			Assert.areEqual(15, partly.Amount_Paid__c, 'Less the refund');
			Event_Registration__c refunded = reload(waiting);
			Assert.areEqual('Cancelled', refunded.Status__c, 'A full refund cancels');
			Assert.areEqual(0, refunded.Amount_Paid__c, 'Nothing kept');
			Assert.areEqual('Cancelled', refunded.Attendees__r[0].Status__c, 'Seat freed');
		}
	}

	@IsTest
	static void anAbandonedCheckoutCancelsOnlyARegistrationThatWaits() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			Id byStaff = register(EventRegistrationService.SOURCE_STAFF, 25);
			Id stale = register(EventRegistrationService.SOURCE_FORM, 25);
			update as system new List<Event_Registration__c>{
				new Event_Registration__c(Id = waiting, Payment_Key__c = UserInfo.getOrganizationId()),
				new Event_Registration__c(Id = byStaff, Payment_Key__c = UserInfo.getOrganizationId()),
				new Event_Registration__c(Id = stale, Payment_Key__c = UserInfo.getUserId())
			};
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(waiting, 'Cancelled', 0));
			listener.call('paymentChanged', report(byStaff, 'Cancelled', 0));
			listener.call('paymentChanged', report(stale, 'Failed', 0));
			listener.call('somethingElse', report(stale, 'Paid', 0));
			Test.stopTest();

			Event_Registration__c abandoned = reload(waiting);
			Assert.areEqual('Cancelled', abandoned.Status__c, 'Cancelled');
			Assert.areEqual('Cancelled', abandoned.Attendees__r[0].Status__c, 'Seat freed');
			Event_Registration__c kept = reload(byStaff);
			Assert.areEqual('Registered', kept.Status__c, 'A staff registration stays');
			Assert.areEqual(EventPayments.CANCELLED, kept.Payment_Status__c, 'Recorded');
			Assert.areEqual(
				'Pending Payment',
				reload(stale).Status__c,
				'A failed report about an older link changes nothing'
			);
		}
	}

	private static void linkSent(Id registrationId, Id key) {
		update as system new Event_Registration__c(
			Id = registrationId,
			Payment_Key__c = key,
			Payment_Link__c = LINK,
			Payment_Status__c = EventPayments.LINK_SENT
		);
	}

	private static Integer warnings() {
		return [
			SELECT COUNT()
			FROM Error_Log__c
			WHERE Context__c = 'EventPayments.apply' AND Severity__c = :ErrorLogger.SEVERITY_WARNING
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void payingTheOlderLinkKeepsTheRegistrationWhenTheNewerIsCancelled() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(waiting, NEWER);
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(waiting, OLDER, 'Paid', 0));
			// Payments later sweeps the unpaid newer link as abandoned.
			listener.call('paymentChanged', report(waiting, NEWER, 'Cancelled', 0));
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual('Registered', after.Status__c, 'Confirmed by the older link');
			Assert.areEqual(EventPayments.PAID, after.Payment_Status__c, 'Paid');
			Assert.areEqual(25, after.Amount_Paid__c, 'Amount paid');
			Assert.areEqual(OLDER, Id.valueOf(after.Payment_Key__c), 'The key moves to the paid link');
			Assert.isNull(after.Payment_Link__c, 'The unpaid link is no longer kept');
			Assert.areEqual('Registered', after.Attendees__r[0].Status__c, 'The seat is kept');
			Assert.areEqual(1, warnings(), 'The superseded link is logged');
		}
	}

	@IsTest
	static void aRefundOnAnOlderLinkApplies() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(waiting, NEWER);

			Test.startTest();
			new EventPaymentListener().call('paymentChanged', report(waiting, OLDER, 'Refunded', 25));
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual(EventPayments.REFUNDED, after.Payment_Status__c, 'Refunded');
			Assert.areEqual(0, after.Amount_Paid__c, 'Nothing kept');
			Assert.areEqual('Cancelled', after.Status__c, 'A full refund cancels');
			Assert.areEqual('Cancelled', after.Attendees__r[0].Status__c, 'Seat freed');
			Assert.areEqual(OLDER, Id.valueOf(after.Payment_Key__c), 'The key moves to the refunded link');
		}
	}

	@IsTest
	static void aFailedOrCancelledOtherLinkAfterPaymentChangesNothing() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(waiting, OLDER);
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(waiting, OLDER, 'Paid', 0));
			listener.call('paymentChanged', report(waiting, NEWER, 'Failed', 0));
			listener.call('paymentChanged', report(waiting, NEWER, 'Cancelled', 0));
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual('Registered', after.Status__c, 'Still registered');
			Assert.areEqual(EventPayments.PAID, after.Payment_Status__c, 'Still paid');
			Assert.areEqual(OLDER, Id.valueOf(after.Payment_Key__c), 'The paid link stays current');
			Assert.areEqual('Registered', after.Attendees__r[0].Status__c, 'The seat is kept');
			Assert.areEqual(0, warnings(), 'Nothing superseded');
		}
	}

	@IsTest
	static void aSecondPaidLinkIsWarnedAndItsRefundChangesNothing() {
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(waiting, NEWER);
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(waiting, NEWER, 'Paid', 0));
			// The registrant paid the older link too; staff refund it as the warning says.
			listener.call('paymentChanged', report(waiting, OLDER, 'Paid', 0));
			listener.call('paymentChanged', report(waiting, OLDER, 'Refunded', 25));
			Test.stopTest();

			Event_Registration__c after = reload(waiting);
			Assert.areEqual('Registered', after.Status__c, 'Still registered');
			Assert.areEqual(EventPayments.PAID, after.Payment_Status__c, 'Still paid');
			Assert.areEqual(NEWER, Id.valueOf(after.Payment_Key__c), 'The first paid link stays current');
			Assert.areEqual('Registered', after.Attendees__r[0].Status__c, 'The seat is kept');
			Assert.areEqual(1, warnings(), 'The second payment is logged to refund');
		}
	}

	@IsTest
	static void anotherRegistrationsPaymentIsNeverApplied() {
		System.runAs(staff()) {
			online(true);
			Id mine = register(EventRegistrationService.SOURCE_FORM, 25);
			Id theirs = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(mine, NEWER);
			linkSent(theirs, OLDER);
			Callable listener = new EventPaymentListener();

			Test.startTest();
			listener.call('paymentChanged', report(theirs, OLDER, 'Paid', 0));
			// A report names its own registration as the source, even for a key another one holds.
			listener.call('paymentChanged', report(theirs, NEWER, 'Cancelled', 0));
			Test.stopTest();

			Event_Registration__c untouched = reload(mine);
			Assert.areEqual('Pending Payment', untouched.Status__c, 'Still waits for its own payment');
			Assert.areEqual(EventPayments.LINK_SENT, untouched.Payment_Status__c, 'Its own link stands');
			Assert.areEqual(NEWER, Id.valueOf(untouched.Payment_Key__c), 'Its own key stands');
			Event_Registration__c paid = reload(theirs);
			Assert.areEqual('Registered', paid.Status__c, 'The paying registration is confirmed');
			Assert.areEqual(EventPayments.PAID, paid.Payment_Status__c, 'Paid');
		}
	}

	@IsTest
	static void staffSendALinkOnlyForWhatIsOwed() {
		makeTemplate();
		EventPayments.emailSender = new RecordingEmailSender();
		System.runAs(staff()) {
			online(true);
			Id byStaff = register(EventRegistrationService.SOURCE_STAFF, 25);
			Id free = register(EventRegistrationService.SOURCE_STAFF, 0);

			Test.startTest();
			String sent = EventRegistrationsController.sendPaymentLink(byStaff);
			Boolean refused = false;
			try {
				EventRegistrationsController.sendPaymentLink(free);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.areEqual(BarnHelp.text('Events', 'Events_Payment_LinkSent'), sent, 'Sent');
			Assert.isTrue(refused, 'Nothing owed is refused');
			Event_Registration__c after = reload(byStaff);
			Assert.areEqual('Registered', after.Status__c, 'Not held for payment');
			Assert.areEqual(EventPayments.LINK_SENT, after.Payment_Status__c, 'Link sent');
		}
	}

	@IsTest
	static void noNewLinkWhileAPaymentStandsAfterAPartialRefund() {
		makeTemplate();
		EventPayments.emailSender = new RecordingEmailSender();
		System.runAs(staff()) {
			FakePayments payments = online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			linkSent(waiting, OLDER);
			new EventPaymentListener().call('paymentChanged', report(waiting, OLDER, 'Paid', 10));

			Test.startTest();
			String refusal;
			try {
				EventPayments.sendLink(waiting);
			} catch (EventPayments.PaymentLinkException refused) {
				refusal = refused.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Events', 'Events_Payment_PaymentStands'),
				refusal,
				'The full amount is never asked for again'
			);
			Assert.areEqual(0, payments.started.size(), 'No checkout was started');
			Event_Registration__c after = reload(waiting);
			Assert.areEqual(EventPayments.PARTLY_REFUNDED, after.Payment_Status__c, 'The payment status stands');
			Assert.areEqual(15, after.Amount_Paid__c, 'What was kept stands');
			Assert.areEqual(OLDER, Id.valueOf(after.Payment_Key__c), 'The payment stays the current one');
			Assert.areEqual(
				BarnHelp.text('Events', 'Events_Portal_NoPaymentLink'),
				new EventsPortalExtension()
					.run(
						EventsPortalExtension.SEND_LINK,
						[SELECT Contact__c FROM Event_Registration__c WHERE Id = :waiting].Contact__c,
						waiting
					),
				'The portal sends no link that is already paid'
			);
		}
	}

	@IsTest
	static void thePortalResendsOnlyThePersonsOwnLink() {
		makeTemplate();
		EventPayments.emailSender = new RecordingEmailSender();
		System.runAs(staff()) {
			online(true);
			Id waiting = register(EventRegistrationService.SOURCE_FORM, 25);
			Event_Registration__c registration = [
				SELECT Contact__c
				FROM Event_Registration__c
				WHERE Id = :waiting
			];
			PortalActionExtension portal = new EventsPortalExtension();

			Test.startTest();
			String none = portal.run(EventsPortalExtension.SEND_LINK, registration.Contact__c, waiting);
			update as system new Event_Registration__c(Id = waiting, Payment_Link__c = LINK);
			String sent = portal.run(EventsPortalExtension.SEND_LINK, registration.Contact__c, waiting);
			Boolean refused = false;
			try {
				portal.run(EventsPortalExtension.SEND_LINK, UserInfo.getUserId(), waiting);
			} catch (QueryException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.areEqual(BarnHelp.text('Events', 'Events_Portal_NoPaymentLink'), none, 'No link');
			Assert.areEqual(BarnHelp.text('Events', 'Events_Portal_PaymentLinkSent'), sent, 'Sent');
			Assert.isTrue(refused, 'Another person is refused');
		}
	}

	@IsTest
	static void fiftyAbandonedCheckoutsInOneCallAreCancelledWithinTheQueryLimit() {
		System.runAs(staff()) {
			online(true);
			Id first = register(EventRegistrationService.SOURCE_FORM, 25);
			Event_Registration__c template = [
				SELECT Event__c, Contact__c
				FROM Event_Registration__c
				WHERE Id = :first
			];
			List<Event_Registration__c> registrations = new List<Event_Registration__c>();
			for (Integer i = 1; i < 50; i++) {
				registrations.add(
					new Event_Registration__c(
						Event__c = template.Event__c,
						Contact__c = template.Contact__c,
						Source__c = EventRegistrationService.SOURCE_FORM,
						Status__c = EventRegistrationService.STATUS_PENDING_PAYMENT
					)
				);
			}
			insert as system registrations;
			List<Id> ids = new List<Id>{ first };
			for (Event_Registration__c one : registrations) {
				ids.add(one.Id);
			}
			List<Event_Attendee__c> guests = new List<Event_Attendee__c>();
			List<Event_Registration__c> keyed = new List<Event_Registration__c>();
			for (Id registrationId : ids) {
				keyed.add(new Event_Registration__c(Id = registrationId, Payment_Key__c = OLDER));
				if (registrationId != first) {
					guests.add(
						new Event_Attendee__c(
							Name = 'Guest',
							Event_Registration__c = registrationId,
							Status__c = 'Registered'
						)
					);
				}
			}
			update as system keyed;
			insert as system guests;
			List<Map<String, Object>> told = new List<Map<String, Object>>();
			for (Id registrationId : ids) {
				told.add(report(registrationId, 'Cancelled', 0));
			}

			Test.startTest();
			Integer before = Limits.getQueries();
			new EventPaymentListener().call('paymentsChanged', new Map<String, Object>{ 'payments' => told });
			Integer used = Limits.getQueries() - before;
			Test.stopTest();

			Assert.isTrue(used < 20, 'One run of 50 payments uses a handful of queries, used ' + used);
			Assert.areEqual(
				50,
				[
					SELECT COUNT()
					FROM Event_Registration__c
					WHERE Id IN :ids AND Status__c = 'Cancelled' AND Payment_Status__c = :EventPayments.CANCELLED
				],
				'Every abandoned registration is cancelled'
			);
			Assert.areEqual(
				0,
				[
					SELECT COUNT()
					FROM Event_Attendee__c
					WHERE Event_Registration__c IN :ids AND Status__c != 'Cancelled'
				],
				'Every seat is freed'
			);
		}
	}

	@IsTest
	static void healthCheckWarnsWhenPaymentsAreNotReady() {
		System.runAs(staff()) {
			FakePayments fake = online(true);
			fake.ready = false;

			Test.startTest();
			String found = JSON.serialize(new EventsHealthCheckExtension().findings());
			Test.stopTest();

			Assert.isTrue(found.contains(EventsHealthCheckExtension.PAYMENTS_NOT_READY), found);
		}
	}
}
