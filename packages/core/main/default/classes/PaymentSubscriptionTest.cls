/**
 * Payments subscriptions: a checkout with an
 * interval is a Stripe subscription only with the setting on, and a PayPal checkout is always one
 * order; Stripe renewals become new Paid payments copied from the first, once each; failed
 * charges, card updates and cancellations change no payment and reach the listener once per run;
 * Update Card opens Stripe's own page, and a completed Stripe setup session makes the new card the
 * subscription's default.
 */
@IsTest(testFor='ApexClass:PaymentService, ApexClass:PaymentsApi, ApexClass:PaymentStripe, ApexClass:PaymentPayPal')
private class PaymentSubscriptionTest {
	private static final String LISTENER = 'PaymentSubscriptionTest.Listener';
	private static List<String> told = new List<String>();
	private static List<Map<String, Object>> news = new List<Map<String, Object>>();

	static {
		// Core builds a listener by name, and cannot see a test class once the packages are installed.
		PaymentService.listenersForTest.put(LISTENER, new Listener());
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(PaymentsTestData.ADMIN);
	}

	/** A consumer's listener with both bulk forms: keeps what it is told. */
	public class Listener implements Callable {
		public Object call(String action, Map<String, Object> args) {
			if (action == 'paymentsChanged') {
				for (Object one : (List<Object>) args.get('payments')) {
					Map<String, Object> payment = (Map<String, Object>) one;
					told.add(payment.get('previousStatus') + '>' + payment.get('status'));
				}
			} else if (action == 'subscriptionsChanged') {
				for (Object one : (List<Object>) args.get('changes')) {
					news.add((Map<String, Object>) one);
				}
			}
			return true;
		}
	}

	private static void recurringOn() {
		ModuleSettings.setForTest('Payments_Recurring', true);
	}

	private static Map<String, Object> checkout() {
		return new Map<String, Object>{
			'amount' => 20,
			'description' => 'Monthly gift',
			'successUrl' => 'https://example.org/thanks',
			'cancelUrl' => 'https://example.org/sorry',
			'interval' => 'month',
			'intervalCount' => 3
		};
	}

	/** The subscription's first payment, Pending, with the test listener. */
	private static Payment__c first(String processor, String subscriptionId) {
		Payment__c payment = PaymentsTestData.payment(processor, PaymentService.PENDING, 20);
		payment.Listener__c = LISTENER;
		payment.Source_Record_Id__c = '001000000000001AAA';
		payment.Subscription_Id__c = subscriptionId;
		// In system mode, as the checkout writes these fields.
		update as system payment;
		return payment;
	}

	private static void stripe(String id, String type, Map<String, Object> obj) {
		PaymentsTestData.event(
			PaymentService.STRIPE,
			'stripe:' + id,
			PaymentsTestData.stripeEvent(id, type, obj),
			null
		);
	}

	private static Map<String, Object> invoice(String id, String ref, Integer cents) {
		return new Map<String, Object>{
			'id' => id,
			'customer' => 'cus_1',
			'currency' => 'usd',
			'amount_paid' => cents,
			// The newer API's shape: no payment intent, the subscription under parent.
			'parent' => new Map<String, Object>{
				'subscription_details' => new Map<String, Object>{
					'subscription' => 'sub_1',
					'metadata' => new Map<String, Object>{ 'barncrm_reference' => ref }
				}
			}
		};
	}

	private static List<Payment__c> payments() {
		return [
			SELECT Status__c, Amount__c, Processor_Payment_Id__c, Subscription_Id__c, Listener__c
			FROM Payment__c
			WITH SYSTEM_MODE
			ORDER BY CreatedDate ASC, Id ASC
		];
	}

	private static List<String> events() {
		List<String> found = new List<String>();
		for (Map<String, Object> change : news) {
			found.add(String.valueOf(change.get('event')));
		}
		return found;
	}

	@IsTest
	static void withTheSettingOffAnIntervalIsIgnored() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('checkout/sessions', 200, '{"id":"cs_1","url":"https://checkout.stripe.com/c/1"}');
			PaymentsApi api = new PaymentsApi();

			Test.startTest();
			api.call('startCheckout', checkout());
			Test.stopTest();

			String sent = mock.last('checkout/sessions').getBody();
			Assert.isTrue(sent.contains('mode=payment'), 'One payment, as before: ' + sent);
			Assert.isFalse(sent.contains('recurring'), sent);
			Assert.isFalse(
				(Boolean) api.call('isReady', new Map<String, Object>{ 'recurring' => true }),
				'Not ready for recurring while off'
			);
		}
	}

	@IsTest
	static void withTheSettingOnAnIntervalStartsAStripeSubscription() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			recurringOn();
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('checkout/sessions', 200, '{"id":"cs_1","url":"https://checkout.stripe.com/c/1"}');
			PaymentsApi api = new PaymentsApi();

			Test.startTest();
			api.call('startCheckout', checkout());
			Test.stopTest();

			String sent = mock.last('checkout/sessions').getBody();
			Assert.isTrue(
				(Boolean) api.call('isReady', new Map<String, Object>{ 'recurring' => true }),
				'Ready once on'
			);
			Assert.isTrue(sent.contains('mode=subscription'), sent);
			Assert.isTrue(sent.contains('%5Brecurring%5D%5Binterval%5D=month'), sent);
			Assert.isTrue(sent.contains('%5Brecurring%5D%5Binterval_count%5D=3'), sent);
			Assert.isTrue(sent.contains('subscription_data%5Bmetadata%5D'), sent);
			Assert.isFalse(sent.contains('payment_intent_data'), 'Not allowed in subscription mode');
		}
	}

	@IsTest
	static void withPayPalAnIntervalIsOneOrderAndRecurringIsNotReady() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.PAYPAL);
			recurringOn();
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('oauth2/token', 200, '{"access_token":"tok"}')
				.answer(
					'checkout/orders',
					201,
					'{"id":"ORDER1","links":[{"rel":"payer-action","href":"https://www.sandbox.paypal.com/checkoutnow?token=ORDER1"}]}'
				);
			PaymentsApi api = new PaymentsApi();
			Map<String, Object> args = checkout();
			args.put('processor', PaymentService.PAYPAL);

			Test.startTest();
			Payment__c payment = PaymentService.startCheckout(args);
			Test.stopTest();

			Assert.areEqual('ORDER1', payment.Checkout_Id__c, 'One order');
			Assert.isNull(payment.Subscription_Id__c, 'No subscription');
			Assert.isNotNull(mock.last('checkout/orders'), 'An order, not a plan');
			Assert.isFalse(
				(Boolean) api.call(
					'isReady',
					new Map<String, Object>{ 'processor' => PaymentService.PAYPAL, 'recurring' => true }
				),
				'Recurring payments go through Stripe'
			);
			Assert.isTrue(
				(Boolean) api.call('isReady', new Map<String, Object>{ 'processor' => PaymentService.PAYPAL }),
				'PayPal is ready for one-time payments'
			);
		}
	}

	@IsTest
	static void stripeRenewalsFailuresAndCancellationReachTheListenerOnce() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			Payment__c payment = first(PaymentService.STRIPE, null);
			String ref = payment.Reference__c;
			stripe(
				'evt_1',
				'checkout.session.completed',
				new Map<String, Object>{
					'id' => payment.Checkout_Id__c,
					'client_reference_id' => ref,
					'payment_status' => 'paid',
					'mode' => 'subscription',
					'subscription' => 'sub_1',
					'customer' => 'cus_1'
				}
			);
			Map<String, Object> firstInvoice = invoice('in_1', ref, 2000);
			firstInvoice.put('payment_intent', 'pi_1');
			stripe('evt_2', 'invoice.paid', firstInvoice);
			stripe('evt_3', 'invoice.paid', invoice('in_2', ref, 2500));
			stripe('evt_4', 'invoice.payment_failed', invoice('in_3', ref, 0));
			stripe(
				'evt_5',
				'customer.subscription.deleted',
				new Map<String, Object>{
					'id' => 'sub_1',
					'customer' => 'cus_1',
					'metadata' => new Map<String, Object>{ 'barncrm_reference' => ref }
				}
			);
			stripe('evt_6', 'invoice.paid', invoice('in_2', ref, 2500));
			stripe('evt_7', 'invoice.paid', new Map<String, Object>{ 'id' => 'in_9' });

			Test.startTest();
			new PaymentEventProcessor.Run().execute(null);
			Test.stopTest();

			List<Payment__c> all = payments();
			Assert.areEqual(2, all.size(), 'The first payment and one renewal: ' + all);
			Assert.areEqual(PaymentService.PAID, all[0].Status__c);
			Assert.areEqual('sub_1', all[0].Subscription_Id__c, 'Gained its subscription');
			Assert.areEqual('pi_1', all[0].Processor_Payment_Id__c, 'Took the first charge');
			Assert.areEqual(PaymentService.PAID, all[1].Status__c, 'The renewal is Paid');
			Assert.areEqual(25.00, all[1].Amount__c, 'At the charged amount');
			Assert.areEqual('in_2', all[1].Processor_Payment_Id__c, 'The invoice stands in');
			Assert.areEqual(LISTENER, all[1].Listener__c, 'Copied from the first');
			Assert.areEqual(new List<String>{ 'Pending>Paid', 'Pending>Paid' }, told, 'Each payment told once');
			Assert.areEqual(
				new List<String>{
					PaymentService.CHARGE_SUCCEEDED,
					PaymentService.CHARGE_SUCCEEDED,
					PaymentService.CHARGE_FAILED,
					PaymentService.SUBSCRIPTION_CANCELLED
				},
				events(),
				'Every change once, the resent invoice not again'
			);
			Assert.areEqual('cus_1', news[0].get('customerId'));
			Assert.areEqual('stripe:evt_2', news[0].get('eventKey'));
			Assert.areEqual('001000000000001AAA', news[0].get('sourceRecordId'));
			Assert.areEqual(
				'Ignored',
				[
					SELECT Status__c
					FROM Payment_Event__c
					WHERE Event_Key__c = 'stripe:evt_7'
					WITH SYSTEM_MODE
				]
				.Status__c,
				'An invoice with no subscription is not used'
			);
		}
	}

	@IsTest
	static void aCompletedSetupSessionMakesTheNewCardTheSubscriptionsDefault() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			first(PaymentService.STRIPE, 'sub_1');
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer(
					'setup_intents/seti_1',
					200,
					'{"id":"seti_1","payment_method":{"id":"pm_1","card":{"exp_month":12,"exp_year":2034}}}'
				)
				.answer('subscriptions/sub_1', 200, '{"id":"sub_1"}');
			stripe(
				'evt_8',
				'checkout.session.completed',
				new Map<String, Object>{
					'id' => 'cs_setup',
					'mode' => 'setup',
					'payment_status' => 'no_payment_required',
					'setup_intent' => 'seti_1',
					'customer' => 'cus_1',
					'metadata' => new Map<String, Object>{ 'barncrm_subscription' => 'sub_1' }
				}
			);

			Test.startTest();
			new PaymentEventProcessor.Run().execute(null);
			Test.stopTest();

			Assert.isTrue(
				mock.last('subscriptions/sub_1').getBody().contains('default_payment_method=pm_1'),
				'The new card is the default'
			);
			Assert.areEqual(new List<String>{ PaymentService.CARD_UPDATED }, events());
			Assert.areEqual(Date.newInstance(2034, 12, 31), news[0].get('cardExpires'));
			Assert.areEqual(PaymentService.PENDING, payments()[0].Status__c, 'No payment moved');
		}
	}

	@IsTest
	static void updateCardOpensTheProcessorsOwnPage() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('checkout/sessions', 200, '{"id":"cs_s","url":"https://checkout.stripe.com/c/s"}');
			PaymentsApi api = new PaymentsApi();
			Map<String, Object> args = new Map<String, Object>{
				'subscriptionId' => 'sub_1',
				'customerId' => 'cus_1',
				'returnUrl' => 'https://example.org/back'
			};

			Test.startTest();
			Map<String, Object> stripePage = (Map<String, Object>) api.call('updateCard', args);
			Test.stopTest();

			Assert.areEqual('https://checkout.stripe.com/c/s', stripePage.get('url'));
			String sent = mock.last('checkout/sessions').getBody();
			Assert.isTrue(sent.contains('mode=setup') && sent.contains('customer=cus_1'), sent);
			Assert.isTrue(sent.contains('barncrm_subscription%5D=sub_1'), sent);
			Map<String, Object> notStripe = args.clone();
			notStripe.put('subscriptionId', 'I-1');
			try {
				api.call('updateCard', notStripe);
				Assert.fail('Only a Stripe subscription has a card page');
			} catch (PaymentsApi.PaymentException e) {
				Assert.isTrue(String.isNotBlank(e.getMessage()), 'Refused');
			}
			for (String missing : new List<String>{ 'customerId', 'returnUrl' }) {
				Map<String, Object> bad = args.clone();
				bad.put('subscriptionId', 'sub_1');
				bad.remove(missing);
				try {
					api.call('updateCard', bad);
					Assert.fail('Refused without ' + missing);
				} catch (PaymentsApi.PaymentException e) {
					Assert.isTrue(String.isNotBlank(e.getMessage()), missing);
				}
			}
		}
	}

	@IsTest
	static void aRenewalOnANewerApiVersionKeepsItsPaymentIntentSoItsRefundIsRecorded() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			Payment__c payment = first(PaymentService.STRIPE, 'sub_1');
			payment.Processor_Payment_Id__c = 'pi_first';
			payment.Status__c = PaymentService.PAID;
			update as system payment;
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer(
					'invoice_payments',
					200,
					'{"object":"list","data":[{"status":"paid","payment":{"type":"payment_intent","payment_intent":"pi_2"}}]}'
				);
			// The newer API's invoice: no payment_intent field, its payments not included.
			stripe('evt_r1', 'invoice.paid', invoice('in_2', payment.Reference__c, 2500));

			Test.startTest();
			new PaymentEventProcessor.Run().execute(null);
			stripe(
				'evt_r2',
				'charge.refunded',
				new Map<String, Object>{ 'payment_intent' => 'pi_2', 'amount_refunded' => 2500, 'currency' => 'usd' }
			);
			// Its own transaction, as each queued run is: no callout may follow the first run's writes.
			System.enqueueJob(new PaymentEventProcessor.Run());
			Test.stopTest();

			List<Payment__c> all = payments();
			Assert.areEqual(2, all.size(), 'The first payment and its renewal: ' + all);
			Assert.areEqual('pi_2', all[1].Processor_Payment_Id__c, 'The renewal keeps the payment intent');
			Assert.areEqual(PaymentService.REFUNDED, all[1].Status__c, 'The refund naming it is recorded');
			Assert.areEqual(PaymentService.PAID, all[0].Status__c, 'The first payment is untouched');
			Assert.isTrue(
				mock.last('invoice_payments').getEndpoint().contains('invoice=in_2'),
				'Asked Stripe for the invoice payments: ' + mock.last('invoice_payments').getEndpoint()
			);
			Assert.areEqual(
				'Applied',
				[SELECT Status__c FROM Payment_Event__c WHERE Event_Key__c = 'stripe:evt_r2' WITH SYSTEM_MODE]
				.Status__c,
				'The refund event found its payment'
			);
		}
	}

	@IsTest
	static void anInvoiceThatNamesItsPaymentIntentNeedsNoLookup() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('invoice_payments', 503, '{"error":{"message":"down"}}');
			Map<String, Object> older = new Map<String, Object>{
				'id' => 'in_1',
				'amount_paid' => 2000,
				'payment_intent' => 'pi_1'
			};
			Map<String, Object> expanded = new Map<String, Object>{
				'id' => 'in_2',
				'amount_paid' => 2000,
				'payments' => new Map<String, Object>{
					'data' => new List<Object>{
						new Map<String, Object>{
							'status' => 'canceled',
							'payment' => new Map<String, Object>{
								'type' => 'payment_intent',
								'payment_intent' => 'pi_x'
							}
						},
						new Map<String, Object>{
							'status' => 'paid',
							'payment' => new Map<String, Object>{
								'type' => 'payment_intent',
								'payment_intent' => new Map<String, Object>{ 'id' => 'pi_3' }
							}
						}
					}
				}
			};

			Test.startTest();
			String fromOlder = PaymentStripe.invoicePaymentIntent(older);
			String fromExpanded = PaymentStripe.invoicePaymentIntent(expanded);
			String nothingCharged = PaymentStripe.invoicePaymentIntent(
				new Map<String, Object>{ 'id' => 'in_4', 'amount_paid' => 0 }
			);
			Boolean retried = false;
			try {
				PaymentStripe.invoicePaymentIntent(new Map<String, Object>{ 'id' => 'in_5', 'amount_paid' => 2000 });
			} catch (CalloutException e) {
				retried = true;
			}
			Test.stopTest();

			Assert.areEqual('pi_1', fromOlder, 'An older API version names it on the invoice');
			Assert.areEqual('pi_3', fromExpanded, 'The paid payment of an included list');
			Assert.isNull(nothingCharged, 'Nothing charged: no payment intent');
			Assert.isTrue(retried, 'Stripe down: the event is read again on the next run');
			Assert.areEqual(1, mock.requests.size(), 'Only the invoice with no field and no list asked Stripe');
		}
	}

	@IsTest
	static void aRunOfRenewalsIsWrittenInOneInsert() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			Payment__c payment = first(PaymentService.STRIPE, 'sub_1');
			payment.Processor_Payment_Id__c = 'pi_first';
			payment.Status__c = PaymentService.PAID;
			update as system payment;
			for (Integer i = 0; i < 20; i++) {
				stripe('evt_b' + i, 'invoice.paid', invoice('in_b' + i, payment.Reference__c, 2000));
			}

			Test.startTest();
			new PaymentEventProcessor.Run().execute(null);
			Integer dml = Limits.getDmlStatements();
			Test.stopTest();

			Assert.areEqual(21, payments().size(), 'Twenty renewals');
			Assert.isTrue(dml < 10, 'Not one write per renewal: ' + dml);
			Assert.areEqual(20, told.size(), 'Told once, together');
			Assert.areEqual(20, news.size());
		}
	}
}
