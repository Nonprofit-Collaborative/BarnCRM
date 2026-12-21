/**
 * The org's own PayPal account, for one-time payments:
 * Orders with an approve link, PayPal's own webhook verification, and capture of an approved
 * order. Every callout here runs before any write of the transaction it is in.
 */
public with sharing class PaymentPayPal {
	/** The External Credential behind both Named Credentials. */
	public static final String CREDENTIAL = NamespaceUtil.qualify('Barn_PayPal');
	public static final String LIVE_BASE = 'callout:' + NamespaceUtil.qualify('Barn_PayPal_Live');
	public static final String TEST_BASE = 'callout:' + NamespaceUtil.qualify('Barn_PayPal_Sandbox');
	/** The headers PayPal signs an event with, kept on the event for verification. */
	public static final List<String> HEADERS = new List<String>{
		'paypal-auth-algo',
		'paypal-cert-url',
		'paypal-transmission-id',
		'paypal-transmission-sig',
		'paypal-transmission-time'
	};
	/** The event types `read` acts on: the receiver stores no other. Kept beside its switch. */
	public static final Set<String> EVENT_TYPES = new Set<String>{
		'CHECKOUT.ORDER.APPROVED',
		'PAYMENT.CAPTURE.COMPLETED',
		'PAYMENT.CAPTURE.DENIED',
		'PAYMENT.CAPTURE.DECLINED',
		'PAYMENT.CAPTURE.REFUNDED',
		'PAYMENT.CAPTURE.REVERSED'
	};
	private static final String CONTEXT = 'PaymentPayPal';
	/** One access token per transaction. */
	private static String token;

	private static String base() {
		return PaymentService.mode() == PaymentService.LIVE ? LIVE_BASE : TEST_BASE;
	}

	/** Creates the Order and sets its id and approve link on the payment. */
	public static void startCheckout(Payment__c payment, String successUrl, String cancelUrl) {
		// A decimal string, with no decimals where PayPal refuses them (HUF, JPY, TWD).
		String value = String.valueOf(
			payment.Amount__c.setScale(PaymentService.decimals(PaymentService.PAYPAL, payment.Currency_Code__c))
		);
		String ref = payment.Reference__c;
		Map<String, Object> order = new Map<String, Object>{
			'intent' => 'CAPTURE',
			'purchase_units' => new List<Object>{
				new Map<String, Object>{
					'reference_id' => payment.Reference__c,
					'custom_id' => payment.Reference__c,
					'description' => payment.Description__c.abbreviate(127),
					'amount' => new Map<String, Object>{ 'currency_code' => payment.Currency_Code__c, 'value' => value }
				}
			},
			'payment_source' => new Map<String, Object>{
				'paypal' => new Map<String, Object>{
					'experience_context' => new Map<String, Object>{
						'return_url' => successUrl,
						'cancel_url' => cancelUrl,
						'user_action' => 'PAY_NOW',
						'shipping_preference' => 'NO_SHIPPING'
					}
				}
			}
		};
		approve(payment, send('/v2/checkout/orders', JSON.serialize(order), ref));
	}

	/** Sets the order's id and approve link on the payment, or refuses. */
	private static void approve(Payment__c payment, HttpResponse response) {
		Map<String, Object> body = PaymentStripe.parse(response.getBody());
		String link;
		for (
			Object item : body.get('links') instanceof List<Object>
				? (List<Object>) body.get('links')
				: new List<Object>()
		) {
			Map<String, Object> one = PaymentStripe.mapOf(item);
			if (one.get('rel') == 'payer-action' || one.get('rel') == 'approve') {
				link = PaymentStripe.text(one.get('href'));
			}
		}
		if (response.getStatusCode() > 201 || link == null) {
			refuse(response);
		}
		payment.Checkout_Id__c = PaymentStripe.text(body.get('id'));
		payment.Checkout_Url__c = link;
	}

	private static void refuse(HttpResponse response) {
		ErrorLogger.logMessage(
			'PayPal answered ' + response.getStatusCode() + ': ' + response.getBody().abbreviate(200),
			CONTEXT + '.startCheckout',
			ErrorLogger.SEVERITY_ERROR
		);
		throw PaymentService.problem(
			BarnHelp.text('Payments', 'Payments_Error_Processor', new List<Object>{ 'PayPal' })
		);
	}

	/**
	 * Verifies a stored event with PayPal, then reads it; an approved order is captured. Callouts
	 * only: the caller writes the outcome afterwards.
	 */
	public static PaymentService.Outcome read(Payment_Event__c event) {
		PaymentService.Outcome outcome = new PaymentService.Outcome(event);
		if (!verify(event)) {
			return outcome.nothing('Rejected', BarnHelp.text('Payments', 'Payments_Event_NotVerified'));
		}
		Map<String, Object> body = PaymentStripe.parse(event.Payload__c);
		event.Event_Key__c = 'paypal:' + PaymentStripe.text(body.get('id'));
		Map<String, Object> resource = PaymentStripe.mapOf(body.get('resource'));
		PaymentService.Change change = new PaymentService.Change();
		change.reference = PaymentStripe.text(resource.get('custom_id'));
		// Every type handled here is in EVENT_TYPES, which the receiver stores by.
		switch on PaymentStripe.text(body.get('event_type')) {
			when 'CHECKOUT.ORDER.APPROVED' {
				List<Object> units = resource.get('purchase_units') instanceof List<Object>
					? (List<Object>) resource.get('purchase_units')
					: new List<Object>();
				change.reference = units.isEmpty()
					? null
					: PaymentStripe.text(PaymentStripe.mapOf(units[0]).get('custom_id'));
				change.checkoutId = PaymentStripe.text(resource.get('id'));
				capture(change);
			}
			when 'PAYMENT.CAPTURE.COMPLETED' {
				change.processorPaymentId = PaymentStripe.text(resource.get('id'));
				change.status = PaymentService.PAID;
			}
			when 'PAYMENT.CAPTURE.DENIED', 'PAYMENT.CAPTURE.DECLINED' {
				change.processorPaymentId = PaymentStripe.text(resource.get('id'));
				change.status = PaymentService.FAILED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Declined');
			}
			when 'PAYMENT.CAPTURE.REFUNDED' {
				Map<String, Object> breakdown = PaymentStripe.mapOf(resource.get('seller_payable_breakdown'));
				Map<String, Object> total = PaymentStripe.mapOf(breakdown.get('total_refunded_amount'));
				if (total.isEmpty()) {
					total = PaymentStripe.mapOf(resource.get('amount'));
				}
				change.amountRefunded = SettingsService.toNumber(total.get('value'));
				change.processorPaymentId = refundedCapture(resource);
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Refunded');
			}
			when 'PAYMENT.CAPTURE.REVERSED' {
				change.processorPaymentId = PaymentStripe.text(resource.get('id'));
				change.status = PaymentService.REFUNDED;
				change.detail = BarnHelp.text('Payments', 'Payments_Detail_Reversed');
			}
			when else {
				return outcome;
			}
		}
		outcome.change = change;
		return outcome;
	}

	/** Captures an approved order; the capture's result becomes the change's status. */
	private static void capture(PaymentService.Change change) {
		HttpResponse response = send(
			'/v2/checkout/orders/' + EncodingUtil.urlEncode(change.checkoutId, 'UTF-8') + '/capture',
			'{}',
			change.reference + '-capture'
		);
		Map<String, Object> body = PaymentStripe.parse(response.getBody());
		if (response.getStatusCode() > 201) {
			// Already captured, or declined: the capture event that follows says which.
			change.detail = PaymentStripe.text(body.get('message'));
			return;
		}
		List<Object> units = body.get('purchase_units') instanceof List<Object>
			? (List<Object>) body.get('purchase_units')
			: new List<Object>();
		Map<String, Object> payments = units.isEmpty()
			? new Map<String, Object>()
			: PaymentStripe.mapOf(PaymentStripe.mapOf(units[0]).get('payments'));
		List<Object> captures = payments.get('captures') instanceof List<Object>
			? (List<Object>) payments.get('captures')
			: new List<Object>();
		Map<String, Object> first = captures.isEmpty() ? new Map<String, Object>() : PaymentStripe.mapOf(captures[0]);
		change.processorPaymentId = PaymentStripe.text(first.get('id'));
		String status = PaymentStripe.text(first.get('status'));
		change.status = status == 'COMPLETED'
			? PaymentService.PAID
			: (status == 'DECLINED' ? PaymentService.FAILED : null);
	}

	/** True when PayPal confirms the stored event was signed by it for this webhook. */
	@TestVisible
	private static Boolean verify(Payment_Event__c event) {
		// Apex names ignore case, so this cannot be called `headers` beside HEADERS.
		Map<String, Object> sent = PaymentStripe.parse(event.Headers__c);
		String webhookId = PaymentService.stateText(PaymentService.PAYPAL_WEBHOOK_ID);
		if (String.isBlank(webhookId) || String.isBlank(event.Payload__c)) {
			return false;
		}
		List<String> fields = new List<String>();
		for (String name : HEADERS) {
			String value = PaymentStripe.text(sent.get(name));
			if (String.isBlank(value)) {
				return false;
			}
			fields.add(JSON.serialize(name.removeStart('paypal-').replace('-', '_')) + ':' + JSON.serialize(value));
		}
		fields.add('"webhook_id":' + JSON.serialize(webhookId));
		// The event goes back exactly as received, so PayPal checks the bytes it signed.
		String request = '{' + String.join(fields, ',') + ',"webhook_event":' + event.Payload__c + '}';
		HttpResponse response = send('/v1/notifications/verify-webhook-signature', request, null);
		return response.getStatusCode() == 200 &&
			PaymentStripe.parse(response.getBody()).get('verification_status') == 'SUCCESS';
	}

	// Every call goes through the Barn_PayPal_Live or Barn_PayPal_Sandbox Named Credential (base);
	// after sign-in, with the short-lived access token PayPal issued for this transaction. The
	// named credential rule flags any Authorization header; this one holds no stored secret.
	@SuppressWarnings('PMD.ApexSuggestUsingNamedCred')
	private static HttpResponse send(String path, String body, String requestId) {
		HttpRequest request = new HttpRequest();
		request.setEndpoint(base() + path);
		request.setMethod('POST');
		request.setTimeout(20000);
		request.setHeader('Authorization', 'Bearer ' + accessToken());
		request.setHeader('Content-Type', 'application/json');
		if (requestId != null) {
			request.setHeader('PayPal-Request-Id', requestId);
		}
		request.setBody(body);
		return new Http().send(request);
	}

	/**
	 * Signs in with the client credentials grant. The client id and secret are the Barn_PayPal
	 * External Credential's principal parameters: the Basic header is a merge-field formula that
	 * Salesforce fills, so Apex never holds them. The running user needs principal access.
	 */
	private static String accessToken() {
		if (token != null) {
			return token;
		}
		HttpResponse response = signIn();
		token = PaymentStripe.text(PaymentStripe.parse(response.getBody()).get('access_token'));
		if (token == null) {
			throw new CalloutException('PayPal sign-in failed: ' + response.getStatusCode());
		}
		return token;
	}

	// The Basic header is an External Credential merge field Salesforce fills, so Apex
	// holds no secret; the named credential rule flags the header anyway.
	@SuppressWarnings('PMD.ApexSuggestUsingNamedCred')
	private static HttpResponse signIn() {
		String credential = '$Credential.' + CREDENTIAL;
		HttpRequest request = new HttpRequest();
		request.setEndpoint(base() + '/v1/oauth2/token');
		request.setMethod('POST');
		request.setTimeout(20000);
		request.setHeader(
			'Authorization',
			'Basic {!BASE64ENCODE(BLOB(' + credential + '.ClientId & ":" & ' + credential + '.ClientSecret))}'
		);
		request.setHeader('Content-Type', 'application/x-www-form-urlencoded');
		request.setBody('grant_type=client_credentials');
		return new Http().send(request);
	}

	/**
	 * A test sign-in for Check Connection on Payments Setup, in the current mode. Never throws
	 * and writes nothing: `ok` when PayPal issued a token, else PayPal's status or the exception
	 * (no principal access, or nothing entered on the principal) for the caller to log.
	 */
	public static PaymentStripe.Connection checkConnection() {
		PaymentStripe.Connection result = new PaymentStripe.Connection();
		try {
			HttpResponse response = signIn();
			result.statusCode = response.getStatusCode();
			result.ok =
				result.statusCode == 200 &&
				PaymentStripe.text(PaymentStripe.parse(response.getBody()).get('access_token')) != null;
		} catch (Exception failed) {
			result.failure = failed;
		}
		return result;
	}

	/** A refund's capture id, from its `up` link (`.../v2/payments/captures/{id}`), or null. */
	@TestVisible
	private static String refundedCapture(Map<String, Object> refund) {
		for (
			Object item : refund.get('links') instanceof List<Object>
				? (List<Object>) refund.get('links')
				: new List<Object>()
		) {
			Map<String, Object> link = PaymentStripe.mapOf(item);
			String href = PaymentStripe.text(link.get('href'));
			if (link.get('rel') == 'up' && href != null && href.contains('/captures/')) {
				return href.substringAfterLast('/captures/').substringBefore('/');
			}
		}
		return null;
	}
}
