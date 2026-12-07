/**
 * The gifts online donation pages write. Two paths reach the same gift, found by Payment Reference
 * (the payment's identifier), and whichever comes second settles it:
 * - `record`, when Forms processes a donation page's submission as staff: writes the gift for
 *   the person Forms matched, with the status Payments reports then;
 * - `paymentsChanged` (or `paymentChanged` for one), the Payments listener (this class, built by
 *   name): moves an existing gift
 *   to Received or Cancelled; with no gift yet it does nothing, except for a donor
 *   portal payment on a commitment, whose Paid report writes the Received gift.
 * A refund, whole (Refunded) or partial (a Paid payment's Amount Refunded), is recorded on either
 * path as the staff Refund does it (`GiftService.refund`): a negative gift with mirrored
 * allocations for the part no reversal holds yet, the original Refunded once nothing is left.
 *
 * Both are safe to run twice. User mode throughout: the processing staff user, or the Payments
 * processing administrator. Gift dates are the org's date (`OrgDate`), never the processing
 * user's.
 *
 * Giving does not depend on Payments: the seam is `PaymentsApi`, built by name.
 */
@NamespaceAccessible
public with sharing class GivingDonations implements Callable {
	public static final String LISTENER = 'GivingDonations';
	private static final String RECEIVED = 'Received';
	private static final String REFUNDED = 'Refunded';
	private static final String WRITTEN_OFF = 'Written off';
	private static final String CANCELLED = 'Cancelled';
	private static final String CONTEXT = 'GivingDonations';
	private static final String CHARGE_SUCCEEDED = 'Charge Succeeded';
	/** Payments' subscription news as Recurring Gift Event types. */
	private static final Map<String, String> EVENT_TYPES = new Map<String, String>{
		'chargeSucceeded' => 'Charge Succeeded',
		'chargeFailed' => 'Charge Failed',
		'cardUpdated' => 'Card Updated',
		'cancelled' => 'Cancelled'
	};

	/** Stands in for BarnCRM Payments in tests. */
	@TestVisible
	private static Callable paymentsForTest;

	@NamespaceAccessible
	public GivingDonations() {
		// Built by name by BarnCRM Payments, so it needs a public constructor.
	}

	/** The Payments seam; raises when it cannot be built. */
	public static Callable payments() {
		Callable found = paymentsForTest != null
			? paymentsForTest
			: (Callable) NamespaceUtil.build('PaymentsApi', Callable.class, CONTEXT);
		if (found == null) {
			throw new CalloutException(BarnHelp.text('Giving', 'Giving_Donate_NoPayments'));
		}
		return found;
	}

	/** Whether Payments is turned on and its default processor's keys are entered. */
	public static Boolean paymentsReady() {
		try {
			return payments().call('isReady', new Map<String, Object>()) == true;
		} catch (Exception notReady) {
			return false;
		}
	}

	/** Writes a donation page's gift, once. */
	public static void record(FormSubmissionReceipt receipt) {
		Object paymentId = receipt?.answers?.get('_payment');
		if (paymentId == null || receipt.contextRecordId == null) {
			return;
		}
		String reference = String.valueOf(paymentId);
		if (!giftsFor(new Set<String>{ reference }).isEmpty()) {
			return;
		}
		Map<String, Object> payment = (Map<String, Object>) payments()
			.call('getPayment', new Map<String, Object>{ 'paymentId' => reference });
		if (payment == null || (receipt.personId == null && receipt.organizationId == null)) {
			ErrorLogger.logMessage(
				BarnHelp.text('Giving', 'Giving_Donate_NoGift', new List<Object>{ reference }),
				CONTEXT + '.record',
				ErrorLogger.SEVERITY_WARNING
			);
			return;
		}
		String status = giftStatus(String.valueOf(payment.get('status'))) ?? 'Pending';
		Gift__c gift = new Gift__c(
			Appeal__c = receipt.contextRecordId,
			Amount__c = (Decimal) payment.get('amount'),
			Gift_Date__c = OrgDate.today(),
			Type__c = String.valueOf(payment.get('processor')) == 'Stripe' ? 'Card' : 'Other',
			Payment_Reference__c = reference,
			// A refunded payment's gift is written Received, then reversed below.
			Status__c = status == REFUNDED ? RECEIVED : status
		);
		if (receipt.personId != null) {
			gift.Donor_Contact__c = receipt.personId;
		} else {
			gift.Donor_Account__c = receipt.organizationId;
		}
		settleDate(gift, payment);
		insert as user gift;
		Decimal back = refundedOf(payment, status, gift.Amount__c);
		if (back > 0) {
			reverse(new Map<Id, Decimal>{ gift.Id => back });
		}
	}

	/**
	 * The Payments listener: `paymentsChanged` with every
	 * changed payment of a run at once (answers true), or `paymentChanged` with one; and
	 * `subscriptionsChanged` with a run's subscription news.
	 */
	public Object call(String action, Map<String, Object> args) {
		List<Map<String, Object>> told = new List<Map<String, Object>>();
		String key = action == 'subscriptionsChanged' ? 'changes' : 'payments';
		if (
			(action == 'paymentsChanged' || action == 'subscriptionsChanged') && args?.get(key) instanceof List<Object>
		) {
			for (Object one : (List<Object>) args.get(key)) {
				if (one instanceof Map<String, Object>) {
					told.add((Map<String, Object>) one);
				}
			}
			if (key == 'changes') {
				subscriptionsChanged(told);
			} else {
				paymentsChanged(told);
			}
			return true;
		}
		if (action == 'paymentChanged' && args != null) {
			told.add(args);
			paymentsChanged(told);
		}
		return null;
	}

	/**
	 * Moves each payment's gifts to its status. A gift the status rules let move only through a
	 * step (Cancelled to Received through Pending) is moved one step per update. A refund
	 * (Refunded, or a Paid payment with an Amount Refunded) brings the gift to Received, then
	 * reverses what the processor has refunded and no reversal holds yet; a Refunded or
	 * Written off gift is already settled and left alone. A Paid payment with no gift may be a
	 * portal payment.
	 */
	private static void paymentsChanged(List<Map<String, Object>> payments) {
		Map<String, Map<String, Object>> byReference = new Map<String, Map<String, Object>>();
		for (Map<String, Object> payment : payments) {
			if (payment.get('paymentId') != null && giftStatus(String.valueOf(payment.get('status'))) != null) {
				byReference.put(String.valueOf(payment.get('paymentId')), payment);
			}
		}
		if (byReference.isEmpty()) {
			return;
		}
		Map<String, List<Gift__c>> gifts = giftsFor(byReference.keySet());
		List<Map<String, Object>> portal = new List<Map<String, Object>>();
		List<Gift__c> toPending = new List<Gift__c>();
		List<Gift__c> changed = new List<Gift__c>();
		Map<Id, Decimal> refunds = new Map<Id, Decimal>();
		for (String reference : byReference.keySet()) {
			Map<String, Object> payment = byReference.get(reference);
			String status = giftStatus(String.valueOf(payment.get('status')));
			if (!gifts.containsKey(reference)) {
				if (status == RECEIVED) {
					portal.add(payment);
				}
				continue;
			}
			// What the processor has refunded so far is shared out over the payment's gifts.
			Decimal refundedLeft = refundedOf(payment, status, null);
			for (Gift__c gift : gifts.get(reference)) {
				if (gift.Status__c == REFUNDED || gift.Status__c == WRITTEN_OFF) {
					continue;
				}
				String target = status == REFUNDED ? RECEIVED : status;
				Decimal back = refundedLeft == null ? gift.Amount__c : Math.min(refundedLeft, gift.Amount__c);
				if (refundedLeft != null) {
					refundedLeft -= back;
				}
				if (target == RECEIVED && back > 0) {
					refunds.put(gift.Id, back);
				}
				if (gift.Status__c == target) {
					continue;
				}
				if (gift.Status__c == CANCELLED) {
					toPending.add(new Gift__c(Id = gift.Id, Status__c = 'Pending'));
				}
				gift.Status__c = target;
				settleDate(gift, payment);
				changed.add(gift);
			}
		}
		update as user toPending;
		update as user changed;
		reverse(refunds);
		recordPortalPayments(portal);
	}

	/**
	 * How much of a payment has gone back: all of it (the `whole` amount, or null when the caller
	 * shares it out per gift) when Refunded, a Paid payment's Amount Refunded, else nothing.
	 */
	private static Decimal refundedOf(Map<String, Object> payment, String status, Decimal whole) {
		if (status == REFUNDED) {
			return whole;
		}
		Object refunded = payment.get('amountRefunded');
		return status == RECEIVED && refunded instanceof Decimal ? (Decimal) refunded : 0;
	}

	/**
	 * Records, through the staff Refund (`GiftService.refundEach`, `refund` for many), the part of each gift's refunded
	 * amount that its existing reversals do not hold yet; nothing when they already do, so a
	 * repeated report records nothing twice. `IncomeGifts` refunds its gifts the same way.
	 */
	public static void reverse(Map<Id, Decimal> refunded) {
		if (refunded.isEmpty()) {
			return;
		}
		Map<Id, Decimal> held = new Map<Id, Decimal>();
		for (Gift__c reversal : GiftSelector.selectReversalsFor(refunded.keySet())) {
			Decimal sum = held.get(reversal.Original_Gift__c) ?? 0;
			held.put(reversal.Original_Gift__c, sum - (reversal.Amount__c ?? 0));
		}
		Map<Id, Decimal> due = new Map<Id, Decimal>();
		for (Id giftId : refunded.keySet()) {
			Decimal now = refunded.get(giftId) - (held.get(giftId) ?? 0);
			if (now > 0) {
				due.put(giftId, now);
			}
		}
		GiftService.refundEach(due, BarnHelp.text('Giving', 'Giving_Donate_RefundReason'));
	}

	/**
	 * Donor portal payments: the
	 * first Paid report for a payment whose source is a commitment writes its Received gift, on
	 * the scheduled payment the checkout charged (its id is the payment's detail), else Giving's
	 * commitment rule links it to the earliest unpaid payment.
	 */
	private static void recordPortalPayments(List<Map<String, Object>> payments) {
		Set<Id> sources = new Set<Id>();
		Set<Id> installments = new Set<Id>();
		for (Map<String, Object> payment : payments) {
			Id source = idOf(payment.get('sourceRecordId'));
			Id installment = idOf(payment.get('detail'));
			if (source != null && source.getSObjectType() == Commitment__c.SObjectType) {
				sources.add(source);
			}
			if (installment != null && installment.getSObjectType() == Scheduled_Payment__c.SObjectType) {
				installments.add(installment);
			}
		}
		if (sources.isEmpty()) {
			return;
		}
		Map<Id, Commitment__c> commitments = new Map<Id, Commitment__c>(
			[
				SELECT Id, Donor_Contact__c, Appeal__c
				FROM Commitment__c
				WHERE Id IN :sources
				WITH USER_MODE
			]
		);
		Map<Id, Scheduled_Payment__c> scheduled = new Map<Id, Scheduled_Payment__c>(
			[
				SELECT Id, Commitment__c
				FROM Scheduled_Payment__c
				WHERE Id IN :installments AND Commitment__c IN :sources
				WITH USER_MODE
			]
		);
		List<Gift__c> gifts = new List<Gift__c>();
		for (Map<String, Object> payment : payments) {
			Id source = idOf(payment.get('sourceRecordId'));
			Commitment__c commitment = commitments.get(source);
			if (commitment == null) {
				continue;
			}
			String reference = String.valueOf(payment.get('paymentId'));
			Id person = idOf(payment.get('personId'));
			if (commitment.Donor_Contact__c != person) {
				ErrorLogger.logMessage(
					BarnHelp.text('Giving', 'Giving_Donate_NoGift', new List<Object>{ reference }),
					CONTEXT + '.recordPortalPayment',
					ErrorLogger.SEVERITY_WARNING
				);
				continue;
			}
			Scheduled_Payment__c charged = scheduled.get(idOf(payment.get('detail')));
			Gift__c gift = new Gift__c(
				Donor_Contact__c = person,
				Commitment__c = source,
				Scheduled_Payment__c = charged?.Commitment__c == source ? charged.Id : null,
				Appeal__c = commitment.Appeal__c,
				Amount__c = (Decimal) payment.get('amount'),
				Gift_Date__c = OrgDate.today(),
				Type__c = String.valueOf(payment.get('processor')) == 'Stripe' ? 'Card' : 'Other',
				Payment_Reference__c = reference,
				Status__c = 'Received'
			);
			settleDate(gift, payment);
			gifts.add(gift);
		}
		insert as user gifts;
	}

	/**
	 * Payments subscriptions: fills each commitment's processor ids when blank and records each
	 * failure, card update and cancellation once as a Recurring Gift Event (upsert by its event
	 * key), which the recurring gift health rules then apply. A successful charge writes no event:
	 * its gift and payment already record it, so it only resets the commitment's health here.
	 */
	private static void subscriptionsChanged(List<Map<String, Object>> changes) {
		Set<Id> sources = new Set<Id>();
		for (Map<String, Object> change : changes) {
			sources.add(idOf(change.get('sourceRecordId')));
		}
		Map<Id, Commitment__c> commitments = new Map<Id, Commitment__c>(
			[
				SELECT Id, Processor_Subscription_Id__c, Processor_Customer_Id__c
				FROM Commitment__c
				WHERE Id IN :sources
				WITH USER_MODE
			]
		);
		Map<Id, Commitment__c> filled = new Map<Id, Commitment__c>();
		Map<String, Recurring_Gift_Event__c> events = new Map<String, Recurring_Gift_Event__c>();
		Map<Id, Date> lastSucceeded = new Map<Id, Date>();
		for (Map<String, Object> change : changes) {
			Commitment__c commitment = commitments.get(idOf(change.get('sourceRecordId')));
			String type = EVENT_TYPES.get(String.valueOf(change.get('event')));
			String eventKey = (String) change.get('eventKey');
			if (commitment == null) {
				continue;
			}
			if (type == CHARGE_SUCCEEDED) {
				Date day = dayOf(change);
				Date known = lastSucceeded.get(commitment.Id);
				lastSucceeded.put(commitment.Id, known == null || known < day ? day : known);
				type = null;
			}
			String subscription = (String) change.get('subscriptionId');
			String customer = (String) change.get('customerId');
			if (
				(commitment.Processor_Subscription_Id__c == null && subscription != null) ||
				(commitment.Processor_Customer_Id__c == null &&
				customer != null)
			) {
				commitment.Processor_Subscription_Id__c = commitment.Processor_Subscription_Id__c ?? subscription;
				commitment.Processor_Customer_Id__c = commitment.Processor_Customer_Id__c ?? customer;
				filled.put(commitment.Id, commitment);
			}
			if (type != null && eventKey != null) {
				events.put(
					eventKey.left(100),
					new Recurring_Gift_Event__c(
						Commitment__c = commitment.Id,
						Event_Type__c = type,
						Event_Date__c = (Date) change.get('eventDate'),
						Subscription_Id__c = subscription?.left(100),
						Card_Expires__c = (Date) change.get('cardExpires'),
						Amount__c = (Decimal) change.get('amount'),
						Detail__c = ((String) change.get('detail'))?.abbreviate(255),
						External_Id__c = eventKey.left(100)
					)
				);
			}
		}
		update as user filled.values();
		upsert as user events.values() Recurring_Gift_Event__c.External_Id__c;
		resetHealth(lastSucceeded, changes);
	}

	/**
	 * What a successful charge does to a commitment's health (the Charge Succeeded rule of
	 * `RecurringGiftUpkeep`): Failed Charges back to 0 and Cancelled at Processor cleared. Runs
	 * after this run's events are applied, so a failure or cancellation dated after the latest
	 * success of the run still counts.
	 */
	private static void resetHealth(Map<Id, Date> lastSucceeded, List<Map<String, Object>> changes) {
		if (lastSucceeded.isEmpty()) {
			return;
		}
		Map<Id, Commitment__c> reset = new Map<Id, Commitment__c>();
		for (Id commitmentId : lastSucceeded.keySet()) {
			reset.put(
				commitmentId,
				new Commitment__c(Id = commitmentId, Failed_Charges__c = 0, Processor_Cancelled__c = null)
			);
		}
		Set<Object> counted = new Set<Object>();
		for (Map<String, Object> change : changes) {
			Id source = idOf(change.get('sourceRecordId'));
			Commitment__c target = reset.get(source);
			Object eventKey = change.get('eventKey');
			Boolean skip = target == null || eventKey == null || dayOf(change) <= lastSucceeded.get(source);
			if (skip || !counted.add(eventKey)) {
				continue;
			}
			String type = EVENT_TYPES.get(String.valueOf(change.get('event')));
			if (type == 'Charge Failed') {
				target.Failed_Charges__c += 1;
			} else if (type == 'Cancelled') {
				// Left out of the write, so the cancellation the event recorded stays.
				reset.put(source, new Commitment__c(Id = source, Failed_Charges__c = target.Failed_Charges__c));
			}
		}
		update as user reset.values();
	}

	private static Date dayOf(Map<String, Object> change) {
		Object day = change.get('eventDate');
		return day instanceof Date ? (Date) day : OrgDate.today();
	}

	/**
	 * Where a payer returns after an emailed checkout: the first active Salesforce Site's address,
	 * else the org's own (the Memberships Pay Dues pattern).
	 */
	public static String returnUrl() {
		for (Site found : [
			SELECT Id
			FROM Site
			WHERE Status = 'Active' AND SiteType = 'Visualforce'
			WITH SYSTEM_MODE
			ORDER BY MasterLabel
			LIMIT 1
		]) {
			Set<String> ids = new Set<String>{ String.valueOf(found.Id), String.valueOf(found.Id).left(15) };
			for (SiteDetail detail : [
				SELECT SecureUrl
				FROM SiteDetail
				WHERE DurableId IN :ids
				WITH SYSTEM_MODE
			]) {
				if (String.isNotBlank(detail.SecureUrl)) {
					return detail.SecureUrl;
				}
			}
		}
		return Url.getOrgDomainUrl().toExternalForm();
	}

	private static Id idOf(Object value) {
		try {
			return value == null ? null : Id.valueOf(String.valueOf(value));
		} catch (StringException notAnId) {
			return null;
		}
	}

	/** Paid is Received, Refunded and Cancelled are themselves; Pending and Failed change nothing. */
	private static String giftStatus(String paymentStatus) {
		switch on paymentStatus {
			when 'Paid' {
				return 'Received';
			}
			when 'Refunded' {
				return REFUNDED;
			}
			when 'Cancelled' {
				return CANCELLED;
			}
			when else {
				return null;
			}
		}
	}

	private static void settleDate(Gift__c gift, Map<String, Object> payment) {
		if (gift.Status__c == 'Received' && payment.get('paidAt') instanceof Datetime) {
			gift.Gift_Date__c = OrgDate.dateOf((Datetime) payment.get('paidAt'));
		}
	}

	/** The online gifts of each payment reference given, oldest first; never a reversal. */
	private static Map<String, List<Gift__c>> giftsFor(Set<String> references) {
		Map<String, List<Gift__c>> found = new Map<String, List<Gift__c>>();
		for (Gift__c gift : [
			SELECT Id, Status__c, Amount__c, Gift_Date__c, Payment_Reference__c
			FROM Gift__c
			WHERE
				Payment_Reference__c IN :references
				AND (Appeal__c != NULL
				OR Commitment__c != NULL)
				AND Original_Gift__c = NULL
			WITH USER_MODE
			ORDER BY CreatedDate, Id
			LIMIT 2000
		]) {
			if (!found.containsKey(gift.Payment_Reference__c)) {
				found.put(gift.Payment_Reference__c, new List<Gift__c>());
			}
			found.get(gift.Payment_Reference__c).add(gift);
		}
		return found;
	}
}
