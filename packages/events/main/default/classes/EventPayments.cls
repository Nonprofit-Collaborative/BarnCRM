/**
 * Paid event registration. Payments, a Core tool, is reached only by name:
 * this class builds `PaymentsApi` with `NamespaceUtil.build` (its `isReady` is false while
 * Payments is turned off), and Payments builds `EventPaymentListener` by the name stored on each
 * payment, so Core never names Events.
 *
 * The payment fields (Payment Status, Amount Paid, Payment Key, Payment Link) are written in
 * system mode: no person edits them, and they change only from a checkout this class started for
 * a registration the person could read, or from the processor's report about one of that
 * registration's own payments.
 */
public with sharing class EventPayments {
	public static final String UNPAID = 'Unpaid';
	public static final String LINK_SENT = 'Link Sent';
	public static final String PAID = 'Paid';
	public static final String FAILED = 'Failed';
	public static final String PARTLY_REFUNDED = 'Partly Refunded';
	public static final String REFUNDED = 'Refunded';
	public static final String CANCELLED = 'Cancelled';
	/** The listener Payments builds by name; permanent once released (ADR decision 5). */
	public static final String LISTENER = 'EventPaymentListener';
	private static final String CONTEXT = 'EventPayments';

	/** A link that cannot be sent, in words for the person asking. */
	public class PaymentLinkException extends Exception {
	}

	@TestVisible
	private static Callable apiForTest;
	@TestVisible
	private static EmailSender emailSender = new MessagingEmailSender();
	@TestVisible
	private static Boolean checkoutsQueued = false;

	/** Payments' seam, or null when it cannot be built. */
	public static Callable api() {
		return apiForTest != null ? apiForTest : (Callable) NamespaceUtil.build('PaymentsApi', Callable.class, CONTEXT);
	}

	/** Whether a form registration that owes money waits for payment now. */
	public static Boolean takesOnline() {
		if (!EventsSettings.onlinePayments()) {
			return false;
		}
		Callable payments = api();
		try {
			return payments != null && payments.call('isReady', new Map<String, Object>()) == true;
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT + '.takesOnline');
			return false;
		}
	}

	/** Queues the checkout job once in this transaction (ADR decision 3). */
	public static void queueCheckouts() {
		if (checkoutsQueued || Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs()) {
			return;
		}
		checkoutsQueued = true;
		// A test runs the job itself, with its stand-in for Payments.
		if (!Test.isRunningTest()) {
			System.enqueueJob(new EventCheckoutJob());
		}
	}

	/**
	 * Starts a checkout for the registration's amount owed and emails the registrant the link.
	 * The callout comes first, so nothing may be written before it in the transaction.
	 *
	 * A checkout always asks for the whole amount owed, so none starts while any payment stands:
	 * after a partial refund it would charge the registrant the full amount again.
	 *
	 * @return how the email went, an `EventTemplateMail` outcome
	 * @throws PaymentLinkException when there is nothing to pay, a payment still stands or no
	 * checkout can be started
	 */
	public static String sendLink(Id registrationId) {
		List<Event_Registration__c> found = [
			SELECT
				Id,
				Name,
				Status__c,
				Amount_Owed__c,
				Amount_Paid__c,
				Payment_Status__c,
				Contact__c,
				Contact__r.Name,
				Contact__r.Email,
				Event__c,
				Event__r.Name,
				Event__r.Registration_Form_Key__c
			FROM Event_Registration__c
			WHERE Id = :registrationId
			WITH USER_MODE
			LIMIT 1
		];
		if (
			found.isEmpty() ||
			found[0].Amount_Owed__c == null ||
			found[0].Amount_Owed__c <= 0 ||
			found[0].Payment_Status__c == PAID ||
			found[0].Status__c == EventRegistrationService.STATUS_CANCELLED
		) {
			throw new PaymentLinkException(BarnHelp.text('Events', 'Events_Payment_NothingToPay'));
		}
		if (found[0].Amount_Paid__c > 0) {
			throw new PaymentLinkException(BarnHelp.text('Events', 'Events_Payment_PaymentStands'));
		}
		Callable payments = api();
		if (payments == null) {
			throw new PaymentLinkException(BarnHelp.text('Events', 'Events_Payment_NotReady'));
		}
		Event_Registration__c registration = found[0];
		String back = returnUrl(registration.Event__r);
		Map<String, Object> started;
		try {
			started = (Map<String, Object>) payments.call(
				'startCheckout',
				new Map<String, Object>{
					'amount' => registration.Amount_Owed__c,
					'description' => BarnHelp.text(
							'Events',
							'Events_Payment_Description',
							new List<Object>{ registration.Event__r.Name, registration.Name }
						)
						.abbreviate(255),
					'successUrl' => back,
					'cancelUrl' => back,
					'payerName' => registration.Contact__r?.Name,
					'payerEmail' => registration.Contact__r?.Email,
					'personId' => registration.Contact__c,
					'sourceRecordId' => registration.Id,
					'listener' => LISTENER
				}
			);
		} catch (Exception refused) {
			ErrorLogger.log(refused, CONTEXT + '.sendLink', registration.Id);
			throw new PaymentLinkException(refused.getMessage());
		}
		registration.Payment_Key__c = String.valueOf(started.get('paymentId'));
		registration.Payment_Link__c = String.valueOf(started.get('checkoutUrl'));
		registration.Payment_Status__c = LINK_SENT;
		update as system new Event_Registration__c(
			Id = registration.Id,
			Payment_Key__c = registration.Payment_Key__c,
			Payment_Link__c = registration.Payment_Link__c,
			Payment_Status__c = LINK_SENT
		);
		return emailLink(registration);
	}

	/** Emails the registration's current link to its registrant. */
	public static String emailLink(Event_Registration__c registration) {
		return EventTemplateMail.send(
			emailSender,
			EventsSettings.paymentLinkTemplate(),
			registration.Contact__c,
			registration.Contact__r?.Email,
			registration.Id,
			CONTEXT + '.emailLink'
		);
	}

	/**
	 * Where the payer returns: the event's public page on the Site its registration form uses
	 * (`FormsPublic?record=<event>`), else the org's own address (ADR decision 3). The page is
	 * whatever the form's own link names, so the package prefix comes with it.
	 */
	@TestVisible
	private static String returnUrl(Event__c event) {
		String link;
		try {
			link = FormCatalogExtensions.publicLink(Id.valueOf(event.Registration_Form_Key__c.trim()), null);
		} catch (Exception noForm) {
			link = null;
		}
		return link != null && link.contains('FormsPublic?')
			? link.substringBefore('?') + '?record=' + event.Id
			: Url.getOrgDomainUrl().toExternalForm() + '/' + event.Id;
	}

	/**
	 * Applies what Payments reported about registrations' payments to them: one query for the
	 * registrations, one for the attendees of those that are cancelled, one update for each
	 * object, however many payments come. Payments names the registration as the payment's
	 * source, so another registration's payment never reaches it. The current payment (the
	 * Payment Key) counts in every status. An older link that was paid or refunded counts too
	 * while the current payment is not paid: the registration moves to that payment, with a
	 * warning. Once the current payment is paid, another link's payment is a second payment
	 * (warned, to refund) and its refund changes nothing. A Cancelled or Failed report about any
	 * other link changes nothing. Payments for one registration apply in order, each seeing what
	 * the one before left. Safe to call twice with the same status.
	 *
	 * @param payments the seam's payment maps
	 */
	public static void apply(List<Map<String, Object>> payments) {
		Set<Id> registrationIds = new Set<Id>();
		for (Map<String, Object> payment : payments) {
			Id registrationId = idOf(payment.get('sourceRecordId'));
			if (registrationId != null && idOf(payment.get('paymentId')) != null) {
				registrationIds.add(registrationId);
			}
		}
		if (registrationIds.isEmpty()) {
			return;
		}
		Map<Id, Event_Registration__c> registrations = new Map<Id, Event_Registration__c>(
			[
				SELECT Id, Status__c, Payment_Key__c, Payment_Status__c
				FROM Event_Registration__c
				WHERE Id IN :registrationIds
				WITH SYSTEM_MODE
			]
		);
		Map<Id, Event_Registration__c> changes = new Map<Id, Event_Registration__c>();
		Set<Id> cancelledIds = new Set<Id>();
		for (Map<String, Object> payment : payments) {
			Id registrationId = idOf(payment.get('sourceRecordId'));
			Id paymentId = idOf(payment.get('paymentId'));
			Event_Registration__c registration = registrations.get(registrationId);
			if (registration == null || paymentId == null) {
				continue;
			}
			Event_Registration__c change = changes.get(registration.Id);
			if (change == null) {
				change = new Event_Registration__c(Id = registration.Id);
			}
			if (applyOne(payment, paymentId, registration, change, cancelledIds)) {
				changes.put(registration.Id, change);
			}
		}
		if (changes.isEmpty()) {
			return;
		}
		if (!cancelledIds.isEmpty()) {
			List<Event_Attendee__c> attendees = new List<Event_Attendee__c>();
			for (Event_Attendee__c attendee : [
				SELECT Id
				FROM Event_Attendee__c
				WHERE Event_Registration__c IN :cancelledIds
				WITH SYSTEM_MODE
			]) {
				attendees.add(
					new Event_Attendee__c(Id = attendee.Id, Status__c = EventRegistrationService.STATUS_CANCELLED)
				);
			}
			if (!attendees.isEmpty()) {
				update as system attendees;
			}
		}
		update as system changes.values();
	}

	/**
	 * One payment against its registration. `registration` is the working copy (what the
	 * payments before it left) and `change` collects the fields to save. Answers whether the
	 * registration changes.
	 */
	private static Boolean applyOne(
		Map<String, Object> payment,
		Id paymentId,
		Event_Registration__c registration,
		Event_Registration__c change,
		Set<Id> cancelledIds
	) {
		Decimal amount = (Decimal) payment.get('amount');
		// Apex names ignore case, so this may not be called `refunded` (the REFUNDED constant).
		Decimal amountRefunded = payment.get('amountRefunded') == null ? 0 : (Decimal) payment.get('amountRefunded');
		String status = String.valueOf(payment.get('status'));
		Decimal none = 0;
		if (idOf(registration.Payment_Key__c) != paymentId) {
			if (status != PAID && status != REFUNDED) {
				return false;
			}
			// When the current payment is already paid, another link's payment is a second payment
			// (warn on Paid so staff refund it) and its refund changes nothing.
			Boolean currentPaid =
				registration.Payment_Status__c == PAID ||
				registration.Payment_Status__c == PARTLY_REFUNDED;
			if (currentPaid) {
				if (status == PAID) {
					warn(
						BarnHelp.text('Events', 'Events_Payment_PaidTwice', new List<Object>{ paymentId }),
						registration.Id
					);
				}
				return false;
			}
			warn(
				BarnHelp.text(
					'Events',
					'Events_Payment_OlderLinkApplied',
					new List<Object>{ status, paymentId, registration.Payment_Key__c }
				),
				registration.Id
			);
			// The newer link stays unpaid, so its address no longer belongs with the key.
			stage(registration, change, Event_Registration__c.Payment_Key__c, String.valueOf(paymentId));
			stage(registration, change, Event_Registration__c.Payment_Link__c, null);
		}
		Boolean cancel = false;
		Boolean waiting = registration.Status__c == EventRegistrationService.STATUS_PENDING_PAYMENT;
		if (status == PAID) {
			stage(
				registration,
				change,
				Event_Registration__c.Payment_Status__c,
				amountRefunded > 0 ? PARTLY_REFUNDED : PAID
			);
			stage(registration, change, Event_Registration__c.Amount_Paid__c, amount - amountRefunded);
			if (waiting) {
				stage(
					registration,
					change,
					Event_Registration__c.Status__c,
					EventRegistrationService.STATUS_REGISTERED
				);
			}
		} else if (status == REFUNDED) {
			stage(registration, change, Event_Registration__c.Payment_Status__c, REFUNDED);
			stage(registration, change, Event_Registration__c.Amount_Paid__c, none);
			cancel = true;
		} else if (status == FAILED) {
			stage(registration, change, Event_Registration__c.Payment_Status__c, FAILED);
		} else if (status == CANCELLED) {
			stage(registration, change, Event_Registration__c.Payment_Status__c, CANCELLED);
			cancel = waiting;
		} else {
			return false;
		}
		if (cancel && registration.Status__c != EventRegistrationService.STATUS_CANCELLED) {
			stage(registration, change, Event_Registration__c.Status__c, EventRegistrationService.STATUS_CANCELLED);
			stage(registration, change, Event_Registration__c.Amount_Owed__c, none);
			cancelledIds.add(registration.Id);
		}
		return true;
	}

	/** Records a field on the working copy, for the payments after it, and on the saved change. */
	private static void stage(
		Event_Registration__c registration,
		Event_Registration__c change,
		SObjectField field,
		Object value
	) {
		registration.put(field, value);
		change.put(field, value);
	}

	private static void warn(String message, Id registrationId) {
		ErrorLogger.logMessage(message, CONTEXT + '.apply', ErrorLogger.SEVERITY_WARNING, registrationId);
	}

	private static Id idOf(Object value) {
		try {
			return value == null ? null : Id.valueOf(String.valueOf(value));
		} catch (Exception notAnId) {
			return null;
		}
	}
}
