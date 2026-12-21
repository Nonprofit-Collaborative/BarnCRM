/**
 * The org's own Stripe account:
 * Checkout Sessions, fetching each received event back from Stripe and reading that copy into a
 * `PaymentService.Change`; subscriptions and the setup-mode card update. Stripe API version: the account's default.
 *
 * Every call goes through the `Barn_Stripe` Named Credential; the secret key is its External
 * Credential's principal parameter, merged into the header by Salesforce, never read by Apex.
 */
public with sharing class PaymentStripe {
	public static final String CREDENTIAL = NamespaceUtil.qualify('Barn_Stripe');
	public static final String ENDPOINT = 'callout:' + CREDENTIAL + '/v1/';
	/** The event types `read` acts on: the receiver stores no other. Kept beside its switch. */
	public static final Set<String> EVENT_TYPES = new Set<String>{
		'invoice.paid',
		'invoice.payment_failed',
		'customer.subscription.deleted',
		'checkout.session.completed',
		'checkout.session.async_payment_succeeded',
		'checkout.session.async_payment_failed',
		'checkout.session.expired',
		'payment_intent.payment_failed',
		'charge.refunded'
	};
	private static final String CONTEXT = 'PaymentStripe';

	/** What a connection check found: whether Stripe answered, and in which mode the key is. */
	public class Connection {
		public Boolean ok = false;
		public Boolean live;
		public Integer statusCode;
		public Exception failure;
	}

	/** Starts a Checkout Session and sets its id and page address on the payment. */
	public static void startCheckout(
		Payment__c payment,
		String successUrl,
		String cancelUrl,
		String interval,
		Integer intervalCount
	) {
		String ref = payment.Reference__c;
		String item = 'line_items[0][price_data]';
		Map<String, String> form = new Map<String, String>{
			'mode' => interval == null ? 'payment' : 'subscription',
			'success_url' => successUrl,
			'cancel_url' => cancelUrl,
			'client_reference_id' => ref,
			'line_items[0][quantity]' => '1',
			item + '[currency]' => payment.Currency_Code__c.toLowerCase(),
			item + '[unit_amount]' => String.valueOf(
				PaymentService.minorUnits(payment.Amount__c, payment.Currency_Code__c)
			),
			item + '[product_data][name]' => payment.Description__c,
			'metadata[barncrm_reference]' => ref
		};
		if (interval == null) {
			form.put('payment_intent_data[metadata][barncrm_reference]', ref);
		} else {
			// The reference rides on the subscription, so its invoices and cancellation carry it.
			form.put(item + '[recurring][interval]', interval);
			form.put(item + '[recurring][interval_count]', String.valueOf(intervalCount));
			form.put('subscription_data[metadata][barncrm_reference]', ref);
		}
		if (String.isNotBlank(payment.Payer_Email__c)) {
			form.put('customer_email', payment.Payer_Email__c);
		}
		Map<String, Object> body = send('POST', 'checkout/sessions', form, ref);
		payment.Checkout_Id__c = text(body.get('id'));
		payment.Checkout_Url__c = text(body.get('url'));
	}

	/**
	 * A Checkout Session in setup mode for the customer, with the subscription in its metadata:
	 * Stripe's own card form, valid 24 hours.
	 */
	public static String updateCardUrl(String customerId, String subscriptionId, String back) {
		return text(
			send(
					'POST',
					'checkout/sessions',
					new Map<String, String>{
						'mode' => 'setup',
						'customer' => customerId,
						'currency' => PaymentService.currencyCode().toLowerCase(),
						'success_url' => back,
						'cancel_url' => back,
						'metadata[barncrm_subscription]' => subscriptionId
					},
					null
				)
				.get('url')
		);
	}

	/**
	 * The request for one Stripe API call through the Named Credential. The Authorization header
	 * is a merge field Salesforce fills from the External Credential's principal, so Apex never
	 * holds the key; the running user needs principal access (a Payments permission set).
	 */
	private static HttpRequest request(String method, String path) {
		HttpRequest request = new HttpRequest();
		request.setEndpoint(ENDPOINT + path);
		request.setMethod(method);
		request.setTimeout(20000);
		request.setHeader('Authorization', 'Bearer {!$Credential.' + CREDENTIAL + '.SecretKey}');
		return request;
	}

	/** One Stripe API call. Throws a PaymentException unless Stripe answers 200 with an id. */
	private static Map<String, Object> send(
		String method,
		String path,
		Map<String, String> form,
		String idempotencyKey
	) {
		HttpRequest request = request(method, path);
		if (form != null) {
			List<String> pairs = new List<String>();
			for (String key : form.keySet()) {
				pairs.add(
					EncodingUtil.urlEncode(key, 'UTF-8') + '=' + EncodingUtil.urlEncode(form.get(key) ?? '', 'UTF-8')
				);
			}
			request.setHeader('Content-Type', 'application/x-www-form-urlencoded');
			request.setBody(String.join(pairs, '&'));
		}
		if (idempotencyKey != null) {
			request.setHeader('Idempotency-Key', idempotencyKey);
		}
		HttpResponse response = new Http().send(request);
		Map<String, Object> body = parse(response.getBody());
		if (response.getStatusCode() != 200 || !(body.get('id') instanceof String)) {
			ErrorLogger.logMessage(
				'Stripe answered ' + response.getStatusCode() + ': ' + errorOf(body),
				CONTEXT + '.' + path.substringBefore('/'),
				ErrorLogger.SEVERITY_ERROR
			);
			throw PaymentService.problem(
				BarnHelp.text('Payments', 'Payments_Error_Processor', new List<Object>{ 'Stripe' })
			);
		}
		return body;
	}

	/**
	 * The event as Stripe has it (`GET /v1/events/{id}`), or null when Stripe has no such event in
	 * this account (404, or an id that cannot be one). Any other answer throws a CalloutException,
	 * so the processing job logs it and leaves the event Received for its next run.
	 */
	@TestVisible
	private static Map<String, Object> fetch(String eventId) {
		if (String.isBlank(eventId) || !eventId.startsWith('evt_')) {
			return null;
		}
		HttpResponse response = new Http().send(request('GET', 'events/' + EncodingUtil.urlEncode(eventId, 'UTF-8')));
		Map<String, Object> body = parse(response.getBody());
		if (response.getStatusCode() == 404) {
			return null;
		}
		if (response.getStatusCode() != 200 || text(body.get('id')) != eventId) {
			throw new CalloutException('Stripe answered ' + response.getStatusCode() + ': ' + errorOf(body));
		}
		return body;
	}

	/**
	 * A test call through the Named Credential (`GET /v1/balance`, which reads nothing private
	 * and says whether the key is live). Never throws and writes nothing, so a caller can still
	 * write after it: a failure is `ok` false with Stripe's status, or with the exception (no
	 * principal access, or no key entered on the principal) for the caller to log.
	 */
	public static Connection checkConnection() {
		Connection result = new Connection();
		try {
			HttpResponse response = new Http().send(request('GET', 'balance'));
			result.statusCode = response.getStatusCode();
			Map<String, Object> body = parse(response.getBody());
			result.ok = result.statusCode == 200 && body.get('livemode') instanceof Boolean;
			result.live = result.ok ? (Boolean) body.get('livemode') : null;
		} catch (Exception failed) {
			result.failure = failed;
		}
		return result;
	}

	/**
	 * Reads a received event: fetches it back from Stripe by its id and uses only that copy, so a
	 * forged post changes nothing. One Stripe does not have is Rejected.
	 */
	public static PaymentService.Outcome read(Payment_Event__c event) {
		PaymentService.Outcome outcome = new PaymentService.Outcome(event);
		Map<String, Object> body = fetch(text(parse(event.Payload__c).get('id')));
		if (body == null) {
			return outcome.nothing('Rejected', BarnHelp.text('Payments', 'Payments_Event_NotFoundAtStripe'));
		}
		event.Event_Key__c = 'stripe:' + text(body.get('id'));
		event.Event_Type__c = text(body.get('type'))?.left(100);
		Map<String, Object> data = mapOf(body.get('data'));
		Map<String, Object> obj = mapOf(data.get('object'));
		Map<String, Object> metadata = mapOf(obj.get('metadata'));
		String type = text(body.get('type'));
		PaymentService.Change change = new PaymentService.Change();
		change.reference = text(metadata.get('barncrm_reference'));
		Datetime eventTime = body.get('created') instanceof Long || body.get('created') instanceof Integer
			? Datetime.newInstance(Long.valueOf(String.valueOf(body.get('created'))) * 1000)
			: null;
		if (type != null && type.startsWith('checkout.session.')) {
			change.reference = text(obj.get('client_reference_id')) ?? change.reference;
			change.checkoutId = text(obj.get('id'));
			change.processorPaymentId = text(obj.get('payment_intent'));
			change.subscriptionId = text(obj.get('subscription'));
		}
		change.customerId = text(obj.get('customer'));
		if (type == 'checkout.session.completed' && obj.get('mode') == 'setup') {
			outcome.change = cardUpdated(obj, text(metadata.get('barncrm_subscription')));
			return outcome;
		}
		if (type != null && type.startsWith('invoice.')) {
			// Older API versions name the subscription on the invoice, newer ones under parent.
			Map<String, Object> details = mapOf(
				mapOf(obj.get('parent')).get('subscription_details') ?? obj.get('subscription_details')
			);
			change.subscriptionId = text(obj.get('subscription')) ?? text(details.get('subscription'));
			change.reference = text(mapOf(details.get('metadata')).get('barncrm_reference'));
			if (change.subscriptionId == null) {
				return outcome;
			}
		}
		switch on type {
			when 'invoice.paid' {
				// The payment intent, which a refund (charge.refunded) names; the invoice's own id
				// stands in when nothing was charged through Stripe.
				change.processorPaymentId = invoicePaymentIntent(obj) ?? text(obj.get('id'));
				change.amount = PaymentService.fromMinorUnits(obj.get('amount_paid'), text(obj.get('currency')));
				change.status = PaymentService.PAID;
				change.paidAt = eventTime;
				change.subscriptionEvent = PaymentService.CHARGE_SUCCEEDED;
			}
			when 'invoice.payment_failed' {
				change.subscriptionEvent = PaymentService.CHARGE_FAILED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_ChargeFailed');
			}
			when 'customer.subscription.deleted' {
				change.subscriptionId = text(obj.get('id'));
				change.subscriptionEvent = PaymentService.SUBSCRIPTION_CANCELLED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Cancelled');
			}
			when 'checkout.session.completed', 'checkout.session.async_payment_succeeded' {
				String paymentStatus = text(obj.get('payment_status'));
				if (paymentStatus == 'paid' || paymentStatus == 'no_payment_required') {
					change.status = PaymentService.PAID;
					change.paidAt = eventTime;
				}
			}
			when 'checkout.session.async_payment_failed' {
				change.status = PaymentService.FAILED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_BankFailed');
			}
			when 'checkout.session.expired' {
				change.status = PaymentService.CANCELLED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Expired');
			}
			when 'payment_intent.payment_failed' {
				change.processorPaymentId = text(obj.get('id'));
				change.status = PaymentService.FAILED;
				change.detail = text(mapOf(obj.get('last_payment_error')).get('message'));
			}
			when 'charge.refunded' {
				change.processorPaymentId = text(obj.get('payment_intent'));
				change.amountRefunded = PaymentService.fromMinorUnits(
					obj.get('amount_refunded'),
					text(obj.get('currency'))
				);
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Refunded');
			}
			when else {
				return outcome;
			}
		}
		outcome.change = change;
		return outcome;
	}

	/**
	 * The payment intent that paid an invoice, or null when none did (nothing charged, or paid
	 * outside Stripe). Older API versions name it on the invoice (`payment_intent`). Newer ones
	 * drop that field and list the invoice's payments instead, a property events do not include,
	 * so it is read with `GET /v1/invoice_payments` (one callout, before any write). Stripe busy or
	 * down (429, 5xx) throws a CalloutException, so the event is read again on the next run.
	 */
	@TestVisible
	private static String invoicePaymentIntent(Map<String, Object> invoice) {
		if (invoice.containsKey('payment_intent')) {
			return idOf(invoice.get('payment_intent'));
		}
		Object paid = invoice.get('amount_paid');
		String invoiceId = text(invoice.get('id'));
		if (
			invoiceId == null ||
			!(paid instanceof Integer || paid instanceof Long) ||
			Long.valueOf(String.valueOf(paid)) <= 0
		) {
			return null;
		}
		Map<String, Object> payments = mapOf(invoice.get('payments'));
		if (!(payments.get('data') instanceof List<Object>)) {
			HttpResponse response = new Http()
				.send(
					request('GET', 'invoice_payments?status=paid&invoice=' + EncodingUtil.urlEncode(invoiceId, 'UTF-8'))
				);
			Integer code = response.getStatusCode();
			payments = parse(response.getBody());
			if (code == 429 || code >= 500) {
				throw new CalloutException('Stripe answered ' + code + ': ' + errorOf(payments));
			}
		}
		for (
			Object item : payments.get('data') instanceof List<Object>
				? (List<Object>) payments.get('data')
				: new List<Object>()
		) {
			Map<String, Object> one = mapOf(item);
			Map<String, Object> payment = mapOf(one.get('payment'));
			if (one.get('status') == 'paid' && payment.get('type') == 'payment_intent') {
				return idOf(payment.get('payment_intent'));
			}
		}
		return null;
	}

	/** An id given as itself or as its expanded object. */
	private static String idOf(Object value) {
		return value instanceof Map<String, Object> ? text(mapOf(value).get('id')) : text(value);
	}

	/**
	 * A completed setup-mode session: reads the card it saved and makes it the subscription's
	 * default (two callouts, before any write).
	 */
	private static PaymentService.Change cardUpdated(Map<String, Object> obj, String subscription) {
		if (subscription == null || text(obj.get('setup_intent')) == null) {
			return null;
		}
		Map<String, Object> method = mapOf(
			send(
					'GET',
					'setup_intents/' +
						EncodingUtil.urlEncode(text(obj.get('setup_intent')), 'UTF-8') +
						'?expand%5B%5D=payment_method',
					null,
					null
				)
				.get('payment_method')
		);
		send(
			'POST',
			'subscriptions/' + EncodingUtil.urlEncode(subscription, 'UTF-8'),
			new Map<String, String>{ 'default_payment_method' => text(method.get('id')) },
			null
		);
		PaymentService.Change change = new PaymentService.Change();
		change.subscriptionId = subscription;
		change.customerId = text(obj.get('customer'));
		change.subscriptionEvent = PaymentService.CARD_UPDATED;
		Map<String, Object> card = mapOf(method.get('card'));
		if (card.get('exp_year') instanceof Integer && card.get('exp_month') instanceof Integer) {
			change.cardExpires = Date.newInstance((Integer) card.get('exp_year'), (Integer) card.get('exp_month'), 1)
				.addMonths(1)
				.addDays(-1);
		}
		return change;
	}

	public static Map<String, Object> parse(String json) {
		try {
			return mapOf(System.JSON.deserializeUntyped(json));
		} catch (Exception notJson) {
			return new Map<String, Object>();
		}
	}

	public static Map<String, Object> mapOf(Object value) {
		return value instanceof Map<String, Object> ? (Map<String, Object>) value : new Map<String, Object>();
	}

	public static String text(Object value) {
		return value instanceof String ? (String) value : null;
	}

	private static String errorOf(Map<String, Object> body) {
		return String.valueOf(mapOf(body.get('error')).get('message')).abbreviate(200);
	}
}
