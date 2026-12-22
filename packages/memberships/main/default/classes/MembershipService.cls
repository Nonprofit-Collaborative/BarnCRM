/**
 * Membership terms: what a new term fills on save and how a term is renewed. Every
 * renewal path, staff, gifts, recurring gifts and online payments, comes through `renew`, so a
 * new term is always made the same way.
 */
public with sharing class MembershipService {
	public static final String PENDING = 'Pending';
	public static final String CURRENT = 'Current';
	public static final String GRACE = 'Grace';
	public static final String LAPSED = 'Lapsed';
	public static final String RENEWED = 'Renewed';
	public static final String CANCELLED = 'Cancelled';
	public static final String MODULE = 'Memberships';

	/** A renewal or payment that cannot be made, with a message fit to show. */
	public class MembershipException extends Exception {
	}

	/** One renewal: the term renewed and, optionally, what pays for the next one. */
	public class Renewal {
		public Id termId;
		public Id levelId;
		public Date onDate;
		public String source = 'Staff';
		public Decimal amountPaid;
		public String giftId;
		public String commitmentId;
		public String paymentId;

		public Renewal(Id termId) {
			this.termId = termId;
		}
	}

	/** A test sets the date. */
	@TestVisible
	private static Date todayOverride;

	/**
	 * Today for every Memberships date rule (dues dates, renewal and lapse, expiry, reminders):
	 * the org's date in its default time zone (`OrgDate`), never the running
	 * user's, so a renewal processed near midnight by someone in another time zone gets the same
	 * dates as anyone else's.
	 */
	public static Date today() {
		return todayOverride != null ? todayOverride : OrgDate.today();
	}

	/** Whether the module is on in the Module Manager. */
	public static Boolean moduleOn() {
		return !ModuleManagerService.turnedOff().contains(MODULE.toLowerCase());
	}

	/** Dues, start, end and member since, for what is blank on new terms. */
	public static void fill(List<Membership_Term__c> terms) {
		Set<Id> levelIds = new Set<Id>();
		Set<Id> previousIds = new Set<Id>();
		for (Membership_Term__c term : terms) {
			levelIds.add(term.Level__c);
			previousIds.add(term.Previous_Term__c);
		}
		Map<Id, Membership_Level__c> levels = levels(levelIds);
		Map<Id, Membership_Term__c> previous = new Map<Id, Membership_Term__c>(
			[
				SELECT Id, Member_Since__c, Start_Date__c
				FROM Membership_Term__c
				WHERE Id IN :previousIds
				WITH SYSTEM_MODE
			]
		);
		for (Membership_Term__c term : terms) {
			Membership_Level__c level = levels.get(term.Level__c);
			if (term.Dues__c == null && level != null) {
				term.Dues__c = level.Dues__c;
			}
			if (term.Start_Date__c == null && term.Status__c == CURRENT) {
				term.Start_Date__c = today();
			}
			if (term.End_Date__c == null && term.Start_Date__c != null && level != null) {
				term.End_Date__c = endOf(term.Start_Date__c, level);
			}
			Membership_Term__c before = previous.get(term.Previous_Term__c);
			if (term.Member_Since__c == null) {
				term.Member_Since__c = before == null
					? term.Start_Date__c
					: (before.Member_Since__c != null ? before.Member_Since__c : before.Start_Date__c);
			}
		}
	}

	/**
	 * The last day of a term starting on `starts`, or null when the level does not expire: the day
	 * before its anniversary. When the anniversary day does not exist in that month (a term from
	 * 31 January or 29 February), the term ends on that month's last day instead, so the next
	 * term starts on the 1st rather than a day early.
	 */
	public static Date endOf(Date starts, Membership_Level__c level) {
		Integer months = level == null || level.Term_Months__c == null ? 12 : level.Term_Months__c.intValue();
		if (starts == null || months <= 0) {
			return null;
		}
		Date anniversary = starts.addMonths(months);
		return anniversary.day() < starts.day() ? anniversary : anniversary.addDays(-1);
	}

	/**
	 * A term's status by its dates under the lapse rules: Current through its end date (always,
	 * when it has none), then Grace for the level's grace days, then Lapsed.
	 */
	public static String statusByDates(Date endDate, Decimal graceDays) {
		Date today = today();
		if (endDate == null || endDate >= today) {
			return CURRENT;
		}
		Integer allowed = graceDays == null ? 0 : graceDays.intValue();
		return endDate.addDays(allowed) >= today ? GRACE : LAPSED;
	}

	/**
	 * A new term for each renewal, the renewed term marked Renewed. `asSystem` is true
	 * for the nightly run and the payment listener, which act for the organization; staff renew
	 * in user mode, and what a request says paid for the term is used only when `asSystem` is
	 * true, because staff can read those links but not set them. Returns the new terms in the
	 * order asked.
	 */
	public static List<Membership_Term__c> renew(List<Renewal> requests, Boolean asSystem) {
		List<Membership_Term__c> made = new List<Membership_Term__c>();
		List<Membership_Term__c> closed = new List<Membership_Term__c>();
		plan(requests, asSystem, made, closed, null, null);
		if (asSystem) {
			insert as system made;
			update as system closed;
		} else {
			insert as user made;
			carryCommitments(made);
			update as user closed;
		}
		return made;
	}

	/**
	 * Copies the recurring gift behind each renewed term to the term staff just made from it. In
	 * system mode: the link is BarnCRM's own, staff can only read it, and it is copied from a term
	 * the person renewed in user mode to one they created.
	 */
	private static void carryCommitments(List<Membership_Term__c> made) {
		List<Membership_Term__c> linked = [
			SELECT Id, Previous_Term__r.Commitment_Id__c
			FROM Membership_Term__c
			WHERE Id IN :made AND Previous_Term__r.Commitment_Id__c != NULL
			WITH SYSTEM_MODE
		];
		for (Membership_Term__c term : linked) {
			term.Commitment_Id__c = term.Previous_Term__r.Commitment_Id__c;
		}
		update as system linked;
	}

	/**
	 * The nightly form of `renew`, in system mode: each renewal stands alone. One that cannot be
	 * made, or whose terms cannot be saved, is logged under `context` with its term and the rest
	 * go on. Returns how many were made.
	 */
	public static Integer renewEach(List<Renewal> requests, String context) {
		List<Membership_Term__c> made = new List<Membership_Term__c>();
		List<Membership_Term__c> closed = new List<Membership_Term__c>();
		List<String> messages = new List<String>();
		List<Id> failedIds = new List<Id>();
		plan(requests, true, made, closed, messages, failedIds);
		List<Database.SaveResult> inserted = Database.insert(made, false, AccessLevel.SYSTEM_MODE);
		List<Membership_Term__c> closing = new List<Membership_Term__c>();
		List<Membership_Term__c> closingMade = new List<Membership_Term__c>();
		for (Integer i = 0; i < inserted.size(); i++) {
			if (inserted[i].isSuccess()) {
				closing.add(closed[i]);
				closingMade.add(made[i]);
			} else {
				messages.add(inserted[i].getErrors()[0].getMessage());
				failedIds.add(closed[i].Id);
			}
		}
		List<Database.SaveResult> updated = Database.update(closing, false, AccessLevel.SYSTEM_MODE);
		// A renewed term that cannot be marked Renewed keeps its status, so its new term is taken
		// back: the member never holds two current terms, and the next run tries again.
		List<Membership_Term__c> undo = new List<Membership_Term__c>();
		for (Integer i = 0; i < updated.size(); i++) {
			if (!updated[i].isSuccess()) {
				messages.add(updated[i].getErrors()[0].getMessage());
				failedIds.add(closing[i].Id);
				undo.add(new Membership_Term__c(Id = closingMade[i].Id));
			}
		}
		Database.delete(undo, false, AccessLevel.SYSTEM_MODE);
		ErrorLogger.logMessages(messages, failedIds, context, ErrorLogger.SEVERITY_ERROR);
		return closing.size() - undo.size();
	}

	/**
	 * The new term and the closed renewed term of each request, in order. With `refusals` null a
	 * request that cannot be made throws; otherwise its message and term are added there and it
	 * is left out.
	 */
	private static void plan(
		List<Renewal> requests,
		Boolean asSystem,
		List<Membership_Term__c> made,
		List<Membership_Term__c> closed,
		List<String> refusals,
		List<Id> refusedIds
	) {
		Set<Id> termIds = new Set<Id>();
		Set<Id> levelIds = new Set<Id>();
		for (Renewal request : requests) {
			termIds.add(request.termId);
			levelIds.add(request.levelId);
		}
		Map<Id, Membership_Term__c> olds = new Map<Id, Membership_Term__c>(
			(List<Membership_Term__c>) Database.queryWithBinds(
				'SELECT Id, Status__c, Level__c, Contact__c, Account__c, End_Date__c, Start_Date__c,' +
					' Member_Since__c, Commitment_Id__c, Directory_Opt_In__c, Directory_Location__c,' +
					' Directory_Bio__c FROM Membership_Term__c WHERE Id IN :termIds',
				new Map<String, Object>{ 'termIds' => termIds },
				asSystem ? AccessLevel.SYSTEM_MODE : AccessLevel.USER_MODE
			)
		);
		for (Membership_Term__c old : olds.values()) {
			levelIds.add(old.Level__c);
		}
		Map<Id, Membership_Level__c> levels = levels(levelIds);
		for (Renewal request : requests) {
			Membership_Term__c old = olds.get(request.termId);
			Membership_Level__c level = old == null
				? null
				: levels.get(request.levelId != null ? request.levelId : old.Level__c);
			String refusal = refusalOf(old, level);
			if (refusal != null) {
				if (refusals == null) {
					throw new MembershipException(refusal);
				}
				refusals.add(refusal);
				refusedIds.add(request.termId);
				continue;
			}
			Boolean continues = old.Status__c != LAPSED && old.End_Date__c != null;
			Date starts = continues ? old.End_Date__c.addDays(1) : (request.onDate != null ? request.onDate : today());
			Membership_Term__c next = new Membership_Term__c(
				Level__c = level.Id,
				Contact__c = old.Contact__c,
				Account__c = old.Account__c,
				Status__c = CURRENT,
				Start_Date__c = starts,
				End_Date__c = endOf(starts, level),
				Member_Since__c = old.Member_Since__c != null ? old.Member_Since__c : old.Start_Date__c,
				Previous_Term__c = old.Id,
				Origin__c = continues ? 'Renewal' : 'Rejoin',
				Source__c = request.source,
				Dues__c = level.Dues__c,
				Amount_Paid__c = request.amountPaid,
				Directory_Opt_In__c = old.Directory_Opt_In__c,
				Directory_Location__c = old.Directory_Location__c,
				Directory_Bio__c = old.Directory_Bio__c
			);
			if (asSystem) {
				// Staff cannot set these, and naming one, even empty, would refuse their save.
				next.Gift_Id__c = request.giftId;
				next.Commitment_Id__c = request.commitmentId != null ? request.commitmentId : old.Commitment_Id__c;
				next.Payment_Id__c = request.paymentId;
			}
			made.add(next);
			closed.add(new Membership_Term__c(Id = old.Id, Status__c = RENEWED));
		}
	}

	/** Why a term cannot be renewed, fit to show, or null when it can. */
	private static String refusalOf(Membership_Term__c old, Membership_Level__c level) {
		if (old == null) {
			return BarnHelp.text('Memberships', 'Memberships_Error_NotFound');
		}
		if (old.Status__c != CURRENT && old.Status__c != GRACE && old.Status__c != LAPSED) {
			return BarnHelp.text('Memberships', 'Memberships_Error_CannotRenew');
		}
		return level == null ? BarnHelp.text('Memberships', 'Memberships_Error_NoLevel') : null;
	}

	/** Levels by id, read in system mode: levels are reference data every member's term names. */
	public static Map<Id, Membership_Level__c> levels(Set<Id> levelIds) {
		return new Map<Id, Membership_Level__c>(
			[
				SELECT Id, Name, Dues__c, Term_Months__c, Grace_Days__c, Active__c, Fund_Id__c
				FROM Membership_Level__c
				WHERE Id IN :levelIds
				WITH SYSTEM_MODE
			]
		);
	}
}
