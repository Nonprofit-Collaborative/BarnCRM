/**
 * Money that comes in through another module, recorded as a Fundraising gift: online dues
 * (Memberships), paid event tickets (Event Management) and received grant payments (Grants).
 * Each module builds this class by name (`NamespaceUtil.build`) and calls `record` with what it
 * knows, so neither side depends on the other.
 *
 * Each gift is found again by its External ID (`<source>:<key>`), so being told twice is safe:
 * - `Paid`: writes the Received gift once (its amount, date, donor, payment method, benefit value
 *   and, for a grant, its fund), or brings an existing gift's amount and date in step; a refunded
 *   part (`amountRefunded`) is reversed as the staff Refund does it (`GivingDonations.reverse`);
 * - `Refunded`: reverses what no reversal holds yet, writing the gift first when there is none;
 * - `Removed`: deletes the gift, for money that did not come in after all (a grant payment that
 *   leaves Received or is deleted). A gift that cannot be deleted (receipted or posted) is kept
 *   and logged.
 *
 * A new gift is written only while its source's setting is on (Fundraising settings, each on by
 * default); a gift already written follows its source either way. User mode throughout, so the
 * person, or the Payments processing user, needs Fundraising access to write gifts. A failure is
 * logged and rolled back here; the source's own record is saved either way.
 */
@NamespaceAccessible
public with sharing class IncomeGifts implements Callable {
	public static final String MEMBERSHIPS = 'Memberships';
	public static final String EVENTS = 'Events';
	public static final String GRANTS = 'Grants';
	public static final String PAID = 'Paid';
	public static final String REFUNDED = 'Refunded';
	public static final String REMOVED = 'Removed';
	private static final String SETTINGS_OBJECT = 'Giving_Settings__c';
	/** Fundraising's module key, as Module Manager turns it off. */
	private static final String MODULE = 'giving';
	private static final String CONTEXT = 'IncomeGifts';
	private static final String RECEIVED = 'Received';
	private static final Set<String> SETTLED = new Set<String>{ 'Refunded', 'Written off' };
	/** The setting that records each source's money as gifts. */
	private static final Map<String, String> SETTINGS = new Map<String, String>{
		MEMBERSHIPS => 'Record_Dues_As_Gifts__c',
		EVENTS => 'Record_Tickets_As_Gifts__c',
		GRANTS => 'Record_Grant_Payments_As_Gifts__c'
	};

	@NamespaceAccessible
	public IncomeGifts() {
		// Built by name by the other modules, so it needs a public constructor.
	}

	/**
	 * `record` with `{ gifts: [ { source, key, status, amount, amountRefunded, giftDate, contactId,
	 * accountId, paymentMethod, benefitValue, benefitDescription, paymentReference, fundId,
	 * sourceRecordId } ] }`: answers each key's gift identifier, for the gifts there after the call.
	 */
	public Object call(String action, Map<String, Object> args) {
		if (action != 'record' || !(args?.get('gifts') instanceof List<Object>)) {
			return null;
		}
		List<Map<String, Object>> told = new List<Map<String, Object>>();
		for (Object one : (List<Object>) args.get('gifts')) {
			if (one instanceof Map<String, Object>) {
				told.add((Map<String, Object>) one);
			}
		}
		return record(told);
	}

	/** Whether the source's money is recorded as gifts now: Fundraising on and its setting on. */
	public static Boolean isOn(String source) {
		String key = SETTINGS.get(source);
		return key != null &&
			!ModuleManagerService.turnedOff().contains(MODULE) &&
			SettingsService.flag(SETTINGS_OBJECT, key);
	}

	/** Applies each report to its gift; answers each source key's gift identifier. */
	public static Map<String, Id> record(List<Map<String, Object>> told) {
		Map<String, Map<String, Object>> byKey = new Map<String, Map<String, Object>>();
		for (Map<String, Object> one : told) {
			String key = externalKey(one);
			String status = (String) one.get('status');
			if (key != null && (status == PAID || status == REFUNDED || status == REMOVED)) {
				byKey.put(key, one);
			}
		}
		Map<String, Id> giftIds = new Map<String, Id>();
		if (byKey.isEmpty()) {
			return giftIds;
		}
		System.Savepoint before = Database.setSavepoint();
		try {
			apply(byKey, giftIds);
		} catch (Exception failed) {
			Database.rollback(before);
			ErrorLogger.log(failed, CONTEXT);
			giftIds.clear();
		}
		return giftIds;
	}

	private static void apply(Map<String, Map<String, Object>> byKey, Map<String, Id> giftIds) {
		Map<String, Gift__c> existing = giftsFor(byKey.keySet());
		List<Gift__c> fresh = new List<Gift__c>();
		List<Id> freshSources = new List<Id>();
		List<Gift__c> changed = new List<Gift__c>();
		List<Gift__c> gone = new List<Gift__c>();
		for (String key : byKey.keySet()) {
			Map<String, Object> one = byKey.get(key);
			String status = (String) one.get('status');
			Gift__c gift = existing.get(key);
			if (status == REMOVED) {
				if (gift != null) {
					gone.add(gift);
				}
				continue;
			}
			if (gift == null) {
				Gift__c made = isOn((String) one.get('source')) ? newGift(key, one) : null;
				if (made != null) {
					fresh.add(made);
					freshSources.add(idOf(one.get('sourceRecordId')));
				}
				continue;
			}
			// A source whose amount or date was corrected (a grant payment) brings its gift in step,
			// while nothing of it has been refunded.
			Decimal amount = decimalOf(one.get('amount'));
			Date giftDate = one.get('giftDate') instanceof Date ? (Date) one.get('giftDate') : gift.Gift_Date__c;
			Boolean moved = (amount > 0 && amount != gift.Amount__c) || giftDate != gift.Gift_Date__c;
			if (status == PAID && gift.Status__c == RECEIVED && moved && decimalOf(one.get('amountRefunded')) == 0) {
				changed.add(
					new Gift__c(Id = gift.Id, Amount__c = amount > 0 ? amount : gift.Amount__c, Gift_Date__c = giftDate)
				);
			}
		}
		save(fresh, freshSources, byKey);
		if (!changed.isEmpty()) {
			ErrorLogger.logFailures(
				Database.update(changed, false, AccessLevel.USER_MODE),
				null,
				CONTEXT,
				ErrorLogger.SEVERITY_WARNING
			);
		}
		remove(gone);
		for (Gift__c gift : fresh) {
			if (gift.Id != null) {
				existing.put(gift.External_Id__c, gift);
			}
		}
		Map<Id, Decimal> refunds = new Map<Id, Decimal>();
		for (String key : byKey.keySet()) {
			Map<String, Object> one = byKey.get(key);
			Gift__c gift = existing.get(key);
			if (gift == null || gift.Id == null || one.get('status') == REMOVED) {
				continue;
			}
			giftIds.put(String.valueOf(one.get('key')), gift.Id);
			if (SETTLED.contains(gift.Status__c)) {
				continue;
			}
			Decimal back = one.get('status') == REFUNDED ? gift.Amount__c : decimalOf(one.get('amountRefunded'));
			if (back > 0) {
				refunds.put(gift.Id, Math.min(back, gift.Amount__c));
			}
		}
		GivingDonations.reverse(refunds);
	}

	/** Inserts the new gifts one by one, then books each grant's gift to the grant's fund. */
	private static void save(List<Gift__c> fresh, List<Id> sources, Map<String, Map<String, Object>> byKey) {
		if (fresh.isEmpty()) {
			return;
		}
		ErrorLogger.logFailures(
			Database.insert(fresh, false, AccessLevel.USER_MODE),
			sources,
			CONTEXT,
			ErrorLogger.SEVERITY_WARNING
		);
		List<Gift__c> saved = new List<Gift__c>();
		Map<Id, Id> fundByGift = new Map<Id, Id>();
		for (Gift__c gift : fresh) {
			Id fund = idOf(byKey.get(gift.External_Id__c).get('fundId'));
			if (gift.Id != null && fund != null && fund.getSObjectType() == Fund__c.SObjectType) {
				saved.add(gift);
				fundByGift.put(gift.Id, fund);
			}
		}
		if (saved.isEmpty()) {
			return;
		}
		Map<Id, String> notApplied = GiftService.applyChosenFundsEach(saved, fundByGift);
		List<String> messages = new List<String>();
		List<Id> ids = new List<Id>();
		for (Id giftId : notApplied.keySet()) {
			messages.add(notApplied.get(giftId) ?? BarnHelp.text('Giving', 'Giving_IncomeGifts_FundNotApplied'));
			ids.add(giftId);
		}
		ErrorLogger.logMessages(messages, ids, CONTEXT, ErrorLogger.SEVERITY_WARNING);
	}

	/** Deletes the gifts whose money did not come in; one that cannot go is kept and logged. */
	private static void remove(List<Gift__c> gone) {
		if (gone.isEmpty()) {
			return;
		}
		List<String> messages = new List<String>();
		List<Id> ids = new List<Id>();
		List<Database.DeleteResult> results = Database.delete(gone, false, AccessLevel.USER_MODE);
		for (Integer i = 0; i < results.size(); i++) {
			if (!results[i].isSuccess()) {
				messages.add(
					BarnHelp.text(
						'Giving',
						'Giving_IncomeGifts_NotRemoved',
						new List<Object>{ results[i].getErrors()[0].getMessage() }
					)
				);
				ids.add(gone[i].Id);
			}
		}
		ErrorLogger.logMessages(messages, ids, CONTEXT, ErrorLogger.SEVERITY_WARNING);
	}

	/** A Received gift for the report, or null when it names no amount or no donor. */
	private static Gift__c newGift(String key, Map<String, Object> one) {
		Decimal amount = decimalOf(one.get('amount'));
		Id contactId = idOf(one.get('contactId'));
		Id accountId = idOf(one.get('accountId'));
		if (amount <= 0) {
			return null;
		}
		if (contactId == null && accountId == null) {
			ErrorLogger.logMessage(
				BarnHelp.text('Giving', 'Giving_IncomeGifts_NoDonor', new List<Object>{ one.get('key') }),
				CONTEXT,
				ErrorLogger.SEVERITY_WARNING,
				idOf(one.get('sourceRecordId'))
			);
			return null;
		}
		Object benefit = one.get('benefitValue');
		Gift__c gift = new Gift__c(
			Amount__c = amount,
			Gift_Date__c = one.get('giftDate') instanceof Date ? (Date) one.get('giftDate') : OrgDate.today(),
			Type__c = (String) one.get('paymentMethod') ?? 'Other',
			Status__c = RECEIVED,
			Payment_Reference__c = ((String) one.get('paymentReference'))?.left(255),
			// What the donor received, never more than what they paid.
			Benefit_Value__c = benefit instanceof Decimal ? Math.max(0, Math.min((Decimal) benefit, amount)) : null,
			Benefit_Description__c = (String) one.get('benefitDescription'),
			External_Id__c = key
		);
		if (contactId != null) {
			gift.Donor_Contact__c = contactId;
		} else {
			gift.Donor_Account__c = accountId;
		}
		return gift;
	}

	/** `<source>:<key>`, or null when either is missing. */
	private static String externalKey(Map<String, Object> one) {
		Object source = one.get('source');
		Object key = one.get('key');
		if (!SETTINGS.containsKey(String.valueOf(source)) || key == null || String.isBlank(String.valueOf(key))) {
			return null;
		}
		return (String.valueOf(source).toLowerCase() + ':' + String.valueOf(key)).left(100);
	}

	private static Map<String, Gift__c> giftsFor(Set<String> keys) {
		Map<String, Gift__c> found = new Map<String, Gift__c>();
		for (Gift__c gift : [
			SELECT Id, Amount__c, Gift_Date__c, Status__c, External_Id__c
			FROM Gift__c
			WHERE External_Id__c IN :keys
			WITH USER_MODE
		]) {
			found.put(gift.External_Id__c, gift);
		}
		return found;
	}

	private static Decimal decimalOf(Object value) {
		return value instanceof Decimal ? (Decimal) value : 0;
	}

	private static Id idOf(Object value) {
		try {
			return value == null ? null : Id.valueOf(String.valueOf(value));
		} catch (StringException notAnId) {
			return null;
		}
	}
}
