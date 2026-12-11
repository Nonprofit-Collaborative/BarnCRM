/**
 * Paid tickets recorded as Fundraising gifts. After Events applies Payments' reports
 * (`EventPayments.apply`), each registration's current payment, Paid or Refunded, is told to
 * Fundraising's `IncomeGifts`, built by name, so Events never depends on Fundraising; without it
 * nothing happens. Fundraising's own setting decides whether tickets are recorded as gifts.
 *
 * The gift is the registrant's. Its benefit value is what the attendees receive: each attendee's
 * ticket type Fair Market Value, or the attendee's price when the ticket type has none, so a
 * receipt shows only the part above that as deductible. Read in system mode, as `apply` reads:
 * the processor reported about this registration's own payment.
 */
public with sharing class EventIncomeGifts {
	private static final String CONTEXT = 'EventIncomeGifts';

	/** Stands in for Fundraising in tests, since it is not in this package's org. */
	@TestVisible
	private static Callable giftsForTest;

	/** Tells Fundraising about each registration's current payment among these reports. */
	public static void record(List<Map<String, Object>> payments) {
		Callable gifts = giftsForTest != null
			? giftsForTest
			: (Callable) NamespaceUtil.build('IncomeGifts', Callable.class, CONTEXT);
		Set<Id> registrationIds = new Set<Id>();
		for (Map<String, Object> payment : payments) {
			if (counts(payment)) {
				registrationIds.add(idOf(payment.get('sourceRecordId')));
			}
		}
		registrationIds.remove(null);
		if (gifts == null || registrationIds.isEmpty()) {
			return;
		}
		try {
			Map<Id, Event_Registration__c> registrations = new Map<Id, Event_Registration__c>(
				[
					SELECT
						Id,
						Contact__c,
						Payment_Key__c,
						Event__r.Name,
						(
							SELECT Price__c, Status__c, Ticket_Type__r.Fair_Market_Value__c
							FROM Attendees__r
						)
					FROM Event_Registration__c
					WHERE Id IN :registrationIds
					WITH SYSTEM_MODE
				]
			);
			List<Object> told = new List<Object>();
			for (Map<String, Object> payment : payments) {
				Event_Registration__c registration = registrations.get(idOf(payment.get('sourceRecordId')));
				String paymentId = String.valueOf(payment.get('paymentId'));
				if (counts(payment) && registration != null && registration.Payment_Key__c == paymentId) {
					told.add(giftOf(registration, payment, paymentId));
				}
			}
			if (!told.isEmpty()) {
				gifts.call('record', new Map<String, Object>{ 'gifts' => told });
			}
		} catch (Exception failed) {
			ErrorLogger.log(failed, CONTEXT);
		}
	}

	private static Map<String, Object> giftOf(
		Event_Registration__c registration,
		Map<String, Object> payment,
		String paymentId
	) {
		Decimal benefit = 0;
		for (Event_Attendee__c attendee : registration.Attendees__r) {
			if (attendee.Status__c == EventRegistrationService.STATUS_CANCELLED) {
				continue;
			}
			Decimal value = attendee.Ticket_Type__r?.Fair_Market_Value__c ?? attendee.Price__c;
			benefit += value ?? 0;
		}
		return new Map<String, Object>{
			'source' => 'Events',
			'key' => paymentId,
			'status' => String.valueOf(payment.get('status')),
			'amount' => payment.get('amount'),
			'amountRefunded' => payment.get('amountRefunded'),
			'giftDate' => payment.get('paidAt') instanceof Datetime
				? OrgDate.dateOf((Datetime) payment.get('paidAt'))
				: null,
			'contactId' => registration.Contact__c,
			'paymentMethod' => String.valueOf(payment.get('processor')) == 'Stripe' ? 'Card' : 'Other',
			'benefitValue' => benefit,
			'benefitDescription' => BarnHelp.text(
				'Events',
				'Events_Gift_BenefitDescription',
				new List<Object>{ registration.Event__r?.Name }
			),
			'paymentReference' => paymentId,
			'sourceRecordId' => registration.Id
		};
	}

	/** A report about money: Paid (with any refunded part) or Refunded. */
	private static Boolean counts(Map<String, Object> payment) {
		String status = String.valueOf(payment?.get('status'));
		return status == EventPayments.PAID || status == EventPayments.REFUNDED;
	}

	private static Id idOf(Object value) {
		try {
			return value == null ? null : Id.valueOf(String.valueOf(value));
		} catch (Exception notAnId) {
			return null;
		}
	}
}
