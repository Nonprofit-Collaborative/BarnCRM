/**
 * An appeal's online donation page: only an active appeal with Donation Page on is published, with no gift or total; the
 * checkout is asked of Payments with the answer `amount`; the gift is right whichever comes
 * first, form processing or the payment report, and neither writes it twice.
 */
@IsTest(testFor='ApexClass:GivingDonationPage, ApexClass:GivingDonations')
private class GivingDonationsTest {
	// A well-formed 18-character ID: the suffix is the checksum of the 15 (EAA, the B is upper case).
	private static final String FORM_KEY = 'a0B000000000001EAA';

	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.ensureDefaultFund();
		}
	}

	private static User admin() {
		return TestUsers.adminWith('Fundraising_Admin');
	}

	/** Stands in for BarnCRM Payments: one payment whose status the test sets. */
	private class FakePayments implements Callable {
		String status = 'Pending';
		Map<String, Object> asked;
		Integer recent = 0;

		public Object call(String action, Map<String, Object> args) {
			switch on action {
				when 'isReady' {
					return true;
				}
				when 'countRecent' {
					return recent;
				}
				when 'startCheckout' {
					asked = args;
					return new Map<String, Object>{
						'paymentId' => 'pay-1',
						'checkoutUrl' => 'https://checkout.example.com/1'
					};
				}
				when else {
					return new Map<String, Object>{
						'paymentId' => 'pay-1',
						'status' => status,
						'amount' => 40.00,
						'processor' => 'Stripe',
						'paidAt' => Datetime.newInstance(2026, 11, 2, 12, 0, 0)
					};
				}
			}
		}
	}

	private static Appeal__c appeal(Boolean published) {
		Appeal__c record = GivingTestDataFactory.buildAppeal('Winter Coats');
		record.Donation_Page__c = published;
		record.Donation_Form_Key__c = FORM_KEY;
		record.Goal__c = 5000;
		insert as user record;
		return record;
	}

	private static FormSubmissionReceipt receipt(Id appealId, Id personId) {
		FormSubmissionReceipt given = new FormSubmissionReceipt();
		given.contextRecordId = appealId;
		given.personId = personId;
		given.answers = new Map<String, Object>{ 'amount' => 40, '_payment' => 'pay-1' };
		return given;
	}

	private static Contact donor() {
		Contact person = TestDataFactory.person(new Contact(FirstName = 'Dana', LastName = 'Zzdonor'));
		insert as user person;
		return person;
	}

	private static Gift__c gift() {
		return [
			SELECT Status__c, Amount__c, Gift_Date__c, Appeal__c, Type__c
			FROM Gift__c
			WHERE Payment_Reference__c = 'pay-1'
			WITH USER_MODE
		];
	}

	@IsTest
	static void onlyAPublishedAppealHasAPageAndItShowsNoGifts() {
		System.runAs(admin()) {
			GivingDonations.paymentsForTest = new FakePayments();
			GivingDonationPage pages = new GivingDonationPage();
			Appeal__c open = appeal(true);
			Appeal__c hidden = appeal(false);

			Map<String, Object> page = pages.page(open.Id);

			Assert.areEqual('Winter Coats', page.get('title'));
			Assert.areEqual('Open', page.get('registration'), 'Payments is ready');
			Assert.areEqual(Id.valueOf(FORM_KEY), page.get('formId'));
			Assert.isFalse(JSON.serialize(page).contains('Gift'), 'No gift or total');
			Assert.isNull(pages.page(hidden.Id), 'Donation Page off');
			Assert.areEqual(Id.valueOf(FORM_KEY), pages.formFor(open.Id));
			Assert.isNull(pages.formFor(hidden.Id));
			Assert.isFalse(pages.signedClaim(open.Id));
			Assert.isTrue(pages.handles(Appeal__c.SObjectType));
			Assert.isNull(pages.listPage(), 'No public list');
		}
	}

	@IsTest
	static void withoutPaymentsThePageSaysGivingIsNotOpen() {
		System.runAs(admin()) {
			Map<String, Object> page = new GivingDonationPage().page(appeal(true).Id);

			Assert.areEqual('None', page.get('registration'), 'No Payments in this test');
			Assert.isNull(page.get('formId'));
			Assert.isNotNull(page.get('message'));
		}
	}

	@IsTest
	static void theCheckoutIsAskedForTheAnswerAmountWithThisClassListening() {
		System.runAs(admin()) {
			FakePayments payments = new FakePayments();
			GivingDonations.paymentsForTest = payments;
			Appeal__c open = appeal(true);

			Map<String, Object> started = new GivingDonationPage()
				.startCheckout(
					open.Id,
					new Map<String, Object>{ 'amount' => 40, 'email' => 'dana@example.org', 'firstName' => 'Dana' },
					'https://give.example.org/FormsPublic?record=' + open.Id
				);

			Assert.areEqual('https://checkout.example.com/1', started.get('checkoutUrl'));
			Assert.areEqual(40, payments.asked.get('amount'));
			Assert.areEqual('Winter Coats', payments.asked.get('description'));
			Assert.areEqual('Dana', payments.asked.get('payerName'));
			Assert.areEqual(GivingDonations.LISTENER, payments.asked.get('listener'));
			Assert.isTrue(String.valueOf(payments.asked.get('successUrl')).endsWith('payment=done'));
			Assert.isNull(
				new GivingDonationPage().startCheckout(appeal(false).Id, null, null),
				'An unpublished appeal takes no payment'
			);
		}
	}

	@IsTest
	static void processingFirstWritesAPendingGiftThatThePaymentSettles() {
		System.runAs(admin()) {
			FakePayments payments = new FakePayments();
			GivingDonations.paymentsForTest = payments;
			Appeal__c open = appeal(true);
			Contact person = donor();

			new GivingDonationPage().received(receipt(open.Id, person.Id));
			new GivingDonationPage().received(receipt(open.Id, person.Id));
			Gift__c pending = gift();
			new GivingDonations()
				.call(
					'paymentChanged',
					new Map<String, Object>{
						'paymentId' => 'pay-1',
						'status' => 'Paid',
						'paidAt' => Datetime.newInstance(2026, 11, 2, 12, 0, 0)
					}
				);
			Gift__c paid = gift();
			new GivingDonations()
				.call('paymentChanged', new Map<String, Object>{ 'paymentId' => 'pay-1', 'status' => 'Refunded' });

			Assert.areEqual('Pending', pending.Status__c, 'Written once, Pending');
			Assert.areEqual(open.Id, pending.Appeal__c);
			Assert.areEqual(40.00, pending.Amount__c);
			Assert.areEqual('Card', pending.Type__c);
			Assert.areEqual('Received', paid.Status__c);
			Assert.areEqual(Date.newInstance(2026, 11, 2), paid.Gift_Date__c, 'The paid date');
			Assert.areEqual('Refunded', gift().Status__c);
		}
	}

	/**
	 * A donation paid near midnight and processed by a user in a time zone far from the org's
	 * takes the org's date, both for the pending gift and once paid.
	 */
	@IsTest
	static void theGiftDateIsTheOrgDateNotTheProcessingUsersDate() {
		User processor = admin();
		Datetime paidAt = TestUsers.inAnotherTimeZone(processor);
		System.runAs(processor) {
			GivingDonations.paymentsForTest = new FakePayments();
			Appeal__c open = appeal(true);

			new GivingDonationPage().received(receipt(open.Id, donor().Id));
			Gift__c pending = gift();
			new GivingDonations()
				.call(
					'paymentChanged',
					new Map<String, Object>{ 'paymentId' => 'pay-1', 'status' => 'Paid', 'paidAt' => paidAt }
				);
			Gift__c paid = gift();

			Assert.areEqual(OrgDate.today(), pending.Gift_Date__c, 'Pending: the org date today');
			Assert.areEqual(OrgDate.dateOf(paidAt), paid.Gift_Date__c, 'Paid: the org date of the payment');
			Assert.areNotEqual(paidAt.date(), paid.Gift_Date__c, 'Not the processing user date');
		}
	}

	@IsTest
	static void thePaymentFirstLeavesTheGiftToProcessingWithItsStatus() {
		System.runAs(admin()) {
			FakePayments payments = new FakePayments();
			payments.status = 'Paid';
			GivingDonations.paymentsForTest = payments;
			Appeal__c open = appeal(true);

			Object answered = new GivingDonations()
				.call('paymentChanged', new Map<String, Object>{ 'paymentId' => 'pay-1', 'status' => 'Paid' });
			Integer before = [SELECT COUNT() FROM Gift__c WITH USER_MODE];
			new GivingDonationPage().received(receipt(open.Id, donor().Id));

			Assert.isNull(answered);
			Assert.areEqual(0, before, 'No gift until processing');
			Assert.areEqual('Received', gift().Status__c, 'Written as Received');
		}
	}

	@IsTest
	static void aSubmissionWithNoPaymentOrNoDonorWritesNoGift() {
		System.runAs(admin()) {
			GivingDonations.paymentsForTest = new FakePayments();
			Appeal__c open = appeal(true);
			FormSubmissionReceipt noPayment = receipt(open.Id, donor().Id);
			noPayment.answers.remove('_payment');

			new GivingDonationPage().received(noPayment);
			new GivingDonationPage().received(receipt(open.Id, null));

			Assert.areEqual(0, [SELECT COUNT() FROM Gift__c WITH USER_MODE]);
		}
	}

	private static Gift__c onlineGift(Id appealId, Id donorId, String reference, String status) {
		Gift__c record = GivingTestDataFactory.buildGift(donorId, 40);
		record.Appeal__c = appealId;
		record.Payment_Reference__c = reference;
		record.Status__c = status;
		return record;
	}

	@IsTest
	static void aLatePaymentAndARefundOfAPendingGiftStepThroughTheStatusRules() {
		System.runAs(admin()) {
			Appeal__c open = appeal(true);
			Id donorId = donor().Id;
			insert as user new List<Gift__c>{
				onlineGift(open.Id, donorId, 'pay-late', 'Cancelled'),
				onlineGift(open.Id, donorId, 'pay-back', 'Pending')
			};

			Object answered = new GivingDonations()
				.call(
					'paymentsChanged',
					new Map<String, Object>{
						'payments' => new List<Object>{
							new Map<String, Object>{ 'paymentId' => 'pay-late', 'status' => 'Paid' },
							new Map<String, Object>{ 'paymentId' => 'pay-back', 'status' => 'Refunded' }
						}
					}
				);

			Assert.areEqual(true, answered, 'The bulk form is handled');
			Map<String, String> statuses = new Map<String, String>();
			for (Gift__c gift : [
				SELECT Payment_Reference__c, Status__c
				FROM Gift__c
				WHERE Payment_Reference__c IN ('pay-late', 'pay-back')
				WITH USER_MODE
			]) {
				statuses.put(gift.Payment_Reference__c, gift.Status__c);
			}
			Assert.areEqual('Received', statuses.get('pay-late'), 'Cancelled, then Pending, then Received');
			Assert.areEqual('Refunded', statuses.get('pay-back'), 'Pending, then Received, then Refunded');
			Assert.areEqual(
				-40,
				[SELECT Amount__c FROM Gift__c WHERE Original_Gift__r.Payment_Reference__c = 'pay-back' WITH USER_MODE]
				.Amount__c,
				'Refunded with its reversal'
			);
		}
	}

	/** What a gift's allocations come to with those of its reversals. */
	private static Decimal fundNet(Id giftId) {
		List<AggregateResult> rows = [
			SELECT SUM(Amount__c) total
			FROM Gift_Allocation__c
			WHERE Gift__c = :giftId OR Gift__r.Original_Gift__c = :giftId
			WITH USER_MODE
		];
		return (Decimal) rows[0].get('total');
	}

	private static List<Gift__c> reversalsOf(Id giftId) {
		return [
			SELECT Amount__c, Status__c, Refund_Reason__c, Commitment__c
			FROM Gift__c
			WHERE Original_Gift__c = :giftId
			WITH USER_MODE
			ORDER BY CreatedDate, Id
		];
	}

	private static Map<String, Object> report(String reference, String status, Decimal refunded) {
		return new Map<String, Object>{
			'paymentId' => reference,
			'status' => status,
			'amount' => 100.00,
			'amountRefunded' => refunded
		};
	}

	/**
	 * An online refund records the negative gift the staff Refund records, so the
	 * fund nets to nothing and the pledge the gift completed reopens; a repeated report changes
	 * nothing.
	 */
	@IsTest
	static void aFullRefundRecordsItsReversalOnceAndReopensThePledge() {
		System.runAs(admin()) {
			Contact person = donor();
			Commitment__c pledge = new Commitment__c(
				Type__c = 'Pledge',
				Status__c = 'Active',
				Donor_Contact__c = person.Id,
				Amount__c = 100,
				Frequency__c = 'Monthly',
				Start_Date__c = Date.today(),
				Expected_Total__c = 100,
				Payments_Planned__c = 1
			);
			insert as user pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			Gift__c paid = GivingTestDataFactory.buildGift(person.Id, 100);
			paid.Commitment__c = pledge.Id;
			paid.Scheduled_Payment__c = [SELECT Id FROM Scheduled_Payment__c WHERE Commitment__c = :pledge.Id LIMIT 1]
			.Id;
			paid.Payment_Reference__c = 'pay-full';
			insert as user paid;
			Assert.areEqual(
				'Completed',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'Paid in full'
			);

			Test.startTest();
			new GivingDonations().call('paymentChanged', report('pay-full', 'Refunded', 100.00));
			new GivingDonations().call('paymentChanged', report('pay-full', 'Refunded', 100.00));
			Test.stopTest();

			List<Gift__c> reversals = reversalsOf(paid.Id);
			Assert.areEqual(1, reversals.size(), 'One reversal, however often it is reported');
			Assert.areEqual(-100, reversals[0].Amount__c, 'The whole gift back');
			Assert.areEqual(pledge.Id, reversals[0].Commitment__c, 'Taken off the pledge');
			Assert.areEqual(
				BarnHelp.text('Giving', 'Giving_Donate_RefundReason'),
				reversals[0].Refund_Reason__c,
				'Says where it came from'
			);
			Assert.areEqual('Refunded', [SELECT Status__c FROM Gift__c WHERE Id = :paid.Id].Status__c);
			Assert.areEqual(0, fundNet(paid.Id), 'The fund nets to nothing');
			Assert.areEqual(
				'Active',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'The pledge reopens'
			);
		}
	}

	/** A partial refund (the payment stays Paid) reverses only what is new each time. */
	@IsTest
	static void aPartialRefundReversesOnlyWhatIsNewEachTime() {
		System.runAs(admin()) {
			Appeal__c open = appeal(true);
			Gift__c paid = GivingTestDataFactory.buildGift(donor().Id, 100);
			paid.Appeal__c = open.Id;
			paid.Payment_Reference__c = 'pay-part';
			insert as user paid;

			Test.startTest();
			new GivingDonations().call('paymentChanged', report('pay-part', 'Paid', 40.00));
			new GivingDonations().call('paymentChanged', report('pay-part', 'Paid', 40.00));
			Decimal afterPartial = fundNet(paid.Id);
			String statusAfterPartial = [SELECT Status__c FROM Gift__c WHERE Id = :paid.Id].Status__c;
			Integer reversalsAfterPartial = reversalsOf(paid.Id).size();
			new GivingDonations().call('paymentChanged', report('pay-part', 'Refunded', 100.00));
			Test.stopTest();

			Assert.areEqual(1, reversalsAfterPartial, 'One reversal for the repeated partial report');
			Assert.areEqual(60, afterPartial, 'The fund keeps 60');
			Assert.areEqual('Received', statusAfterPartial, 'Part of it is still given');
			List<Gift__c> reversals = reversalsOf(paid.Id);
			Assert.areEqual(2, reversals.size(), 'Then the rest');
			Assert.areEqual(-40, reversals[0].Amount__c);
			Assert.areEqual(-60, reversals[1].Amount__c, 'Only what was not yet reversed');
			Assert.areEqual(0, fundNet(paid.Id));
			Assert.areEqual('Refunded', [SELECT Status__c FROM Gift__c WHERE Id = :paid.Id].Status__c);
		}
	}

	/** Processing that comes after the refund writes the gift and its reversal together. */
	@IsTest
	static void processingAfterARefundWritesTheGiftWithItsReversal() {
		System.runAs(admin()) {
			FakePayments payments = new FakePayments();
			payments.status = 'Refunded';
			GivingDonations.paymentsForTest = payments;
			Appeal__c open = appeal(true);

			Test.startTest();
			new GivingDonationPage().received(receipt(open.Id, donor().Id));
			Test.stopTest();

			Gift__c written = gift();
			Assert.areEqual('Refunded', written.Status__c);
			Assert.areEqual(40.00, written.Amount__c, 'Written for the payment');
			Assert.areEqual(
				-40,
				[SELECT Amount__c FROM Gift__c WHERE Original_Gift__r.Payment_Reference__c = 'pay-1' WITH USER_MODE]
				.Amount__c,
				'With its reversal'
			);
		}
	}

	@IsTest
	static void twentySixPaymentsSettleTheirGiftsInOneCall() {
		System.runAs(admin()) {
			Appeal__c open = appeal(true);
			Id donorId = donor().Id;
			List<Gift__c> gifts = new List<Gift__c>();
			List<Object> told = new List<Object>();
			for (Integer i = 0; i < 26; i++) {
				gifts.add(onlineGift(open.Id, donorId, 'pay-bulk-' + i, 'Pending'));
				told.add(new Map<String, Object>{ 'paymentId' => 'pay-bulk-' + i, 'status' => 'Paid' });
			}
			insert as user gifts;

			Test.startTest();
			Integer before = Limits.getQueries();
			new GivingDonations().call('paymentsChanged', new Map<String, Object>{ 'payments' => told });
			Integer used = Limits.getQueries() - before;
			Test.stopTest();

			Assert.areEqual(
				26,
				[SELECT COUNT() FROM Gift__c WHERE Status__c = 'Received' WITH USER_MODE],
				'Every gift settled'
			);
			Assert.isTrue(used < 40, 'Queries do not grow with the payments: ' + used);
		}
	}

	@IsTest
	static void aSmallAmountOrTooManyCheckoutsAreRefusedBeforeTheCheckout() {
		System.runAs(admin()) {
			FakePayments payments = new FakePayments();
			GivingDonations.paymentsForTest = payments;
			Appeal__c open = appeal(true);
			List<String> refused = new List<String>();
			for (Integer recent : new List<Integer>{ 0, GivingDonationPage.CHECKOUTS_PER_HOUR }) {
				payments.recent = recent;
				try {
					new GivingDonationPage()
						.startCheckout(
							open.Id,
							new Map<String, Object>{ 'amount' => recent == 0 ? 1 : 40 },
							'https://give.example.org/FormsPublic?record=' + open.Id
						);
				} catch (GivingDonationPage.DonationPageException expected) {
					refused.add(expected.getMessage());
				}
			}

			Assert.areEqual(
				new List<String>{
					BarnHelp.text(
						'Giving',
						'Giving_Donate_BelowMinimum',
						new List<Object>{ (5.0).setScale(2).format() }
					),
					BarnHelp.text('Giving', 'Giving_Donate_TooMany')
				},
				refused
			);
			Assert.isNull(payments.asked, 'No checkout started');
		}
	}
}
