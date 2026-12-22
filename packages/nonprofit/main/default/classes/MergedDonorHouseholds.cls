/**
 * Moves the giving of a person who is merged away to the household of the person kept, so that
 * the kept person's household statements and totals count it.
 *
 * The platform's merge changes the donor on every gift and commitment without saving them, so
 * no gift trigger runs and Household__c stays the merged-away person's. Which of them follow is
 * settled before the merge, while each still names its donor: only a gift or commitment whose
 * household is the donor's own is noted. One that somebody credited to a different household, one
 * given by an organization or by a household, and every one the kept person already had are left
 * as they are.
 *
 * Only Household__c is written. A receipt keeps the numbers, the wording and the household it was
 * issued with, and the posting lock and the receipt lock do not cover this field. Until the merge
 * is committed, though, a save shows the donor changing as well, so both locks ask `isSameDonor`
 * and let that one change by.
 *
 * DOCUMENTED EXCEPTION to the user-mode rule, on the ground GivingHouseholdDependentsExtension
 * gives: whose household a gift counts in is a fact about the org, not about what the person
 * merging two donors may see. Its only input is the records a merge names, it writes one field
 * the package derives, and it shows nothing. It never fails the merge: whatever it cannot do is
 * in the Error Log.
 */
public without sharing class MergedDonorHouseholds implements Queueable {
	private static final String CONTEXT = 'Household of giving after a merge';

	/** How many gifts, and how many commitments, of the people in one delete are followed. */
	@TestVisible
	private static Integer followedCap = 1000;

	/** How many records are saved inside the merge itself. More are saved by a job. */
	@TestVisible
	private static Integer savedInMergeCap = 200;

	/**
	 * What was noted about each person about to be deleted. Added to and read, never emptied: the
	 * dispatcher may run a delete again over fewer records.
	 */
	private static final Map<Id, Noted> NOTED_BY_PERSON = new Map<Id, Noted>();

	/** The person kept, by each person merged into them in this transaction. */
	private static final Map<Id, Id> SURVIVOR_BY_MERGED = new Map<Id, Id>();

	/** The record behind each id a gift may name one of these people by (`recordsByPerson`). */
	private static final Map<Id, Id> RECORD_BY_PERSON = new Map<Id, Id>();

	private class Noted {
		private final Id household;
		private final List<Id> giving = new List<Id>();
		private Boolean cutShort = false;

		private Noted(Id household) {
			this.household = household;
		}
	}

	private final Map<Id, Set<Id>> givingBySurvivor;

	private MergedDonorHouseholds(Map<Id, Set<Id>> givingBySurvivor) {
		this.givingBySurvivor = givingBySurvivor;
	}

	/**
	 * Before a delete that may be a merge (the platform says which only afterwards): notes the
	 * gifts and commitments these people gave that count in their own household.
	 */
	public static void note(List<SObject> records) {
		try {
			Map<Id, Id> recordByPerson = recordsByPerson(records);
			if (recordByPerson.isEmpty()) {
				return;
			}
			RECORD_BY_PERSON.putAll(recordByPerson);
			Map<Id, Id> householdByRecord = HouseholdService.getHouseholdIdsFor(new Set<Id>(recordByPerson.values()));
			Set<Id> households = new Set<Id>(householdByRecord.values());
			households.remove(null);
			if (households.isEmpty()) {
				return;
			}
			for (Id recordId : householdByRecord.keySet()) {
				if (householdByRecord.get(recordId) != null) {
					NOTED_BY_PERSON.put(recordId, new Noted(householdByRecord.get(recordId)));
				}
			}
			Set<Id> people = recordByPerson.keySet();
			noteAll(
				[
					SELECT Id, Donor_Contact__c, Donor_Account__c, Household__c
					FROM Gift__c
					WHERE Household__c IN :households AND (Donor_Contact__c IN :people OR Donor_Account__c IN :people)
					WITH SYSTEM_MODE
					ORDER BY Gift_Date__c DESC
					LIMIT :rowsToRead()
				],
				recordByPerson
			);
			noteAll(
				[
					SELECT Id, Donor_Contact__c, Donor_Account__c, Household__c
					FROM Commitment__c
					WHERE Household__c IN :households AND (Donor_Contact__c IN :people OR Donor_Account__c IN :people)
					WITH SYSTEM_MODE
					ORDER BY CreatedDate DESC
					LIMIT :rowsToRead()
				],
				recordByPerson
			);
		} catch (Exception caught) {
			ErrorLogger.log(caught, CONTEXT);
		}
	}

	/**
	 * After the delete: what was noted about each person who was merged follows the person kept,
	 * once every handler has run and the kept person's household is settled.
	 */
	public static void follow(List<SObject> records) {
		Set<Id> merged = new Set<Id>();
		List<SObject> survivors = new List<SObject>();
		for (SObject record : records) {
			Id survivorId = (Id) record.get('MasterRecordId');
			if (survivorId != null && NOTED_BY_PERSON.containsKey(record.Id)) {
				SURVIVOR_BY_MERGED.put(record.Id, survivorId);
				survivors.add(survivorId.getSObjectType().newSObject(survivorId));
				merged.add(record.Id);
			}
		}
		if (!merged.isEmpty()) {
			RECORD_BY_PERSON.putAll(recordsByPerson(survivors));
			TriggerDispatcher.afterHandlers(new Follow(merged, false));
		}
	}

	/**
	 * Whether two donors are one: the same id, or a person merged away in this transaction and
	 * the person kept. The platform makes that change of donor itself, past every trigger, but
	 * until the merge is committed a save of the gift shows it as if the save had made it.
	 */
	public static Boolean isSameDonor(Id before, Id after) {
		if (before == after) {
			return true;
		}
		Id person = RECORD_BY_PERSON.get(before);
		// The person kept by one merge may be merged away by the next.
		while (SURVIVOR_BY_MERGED.containsKey(person)) {
			person = SURVIVOR_BY_MERGED.get(person);
		}
		return person != null && person == RECORD_BY_PERSON.get(after);
	}

	/**
	 * A merge may also give the kept person another household, by choosing the merged-away
	 * person's account. The platform saves that after the delete, so the giving that followed
	 * them follows again.
	 */
	public static void followAgain(List<Contact> contacts, Map<Id, Contact> previousById) {
		if (SURVIVOR_BY_MERGED.isEmpty()) {
			return;
		}
		Set<Id> merged = new Set<Id>();
		for (Id mergedId : SURVIVOR_BY_MERGED.keySet()) {
			Contact previous = previousById.get(SURVIVOR_BY_MERGED.get(mergedId));
			if (previous == null) {
				continue;
			}
			for (Contact contact : contacts) {
				if (contact.Id == previous.Id && contact.AccountId != previous.AccountId) {
					merged.add(mergedId);
				}
			}
		}
		if (!merged.isEmpty()) {
			TriggerDispatcher.afterHandlers(new Follow(merged, true));
		}
	}

	/** Saves the giving of a person with more than one merge saves itself. */
	public void execute(QueueableContext jobContext) {
		try {
			save(givingBySurvivor, true);
		} catch (Exception caught) {
			ErrorLogger.log(caught, CONTEXT);
		}
	}

	private class Follow implements TriggerDispatcher.Deferred {
		private final Set<Id> merged;
		private final Boolean again;

		private Follow(Set<Id> merged, Boolean again) {
			this.merged = merged;
			this.again = again;
		}

		public void run() {
			try {
				move(merged, again);
			} catch (Exception caught) {
				ErrorLogger.log(caught, CONTEXT);
			}
		}
	}

	private static void move(Set<Id> merged, Boolean again) {
		Set<Id> survivors = new Set<Id>();
		for (Id mergedId : merged) {
			survivors.add(SURVIVOR_BY_MERGED.get(mergedId));
		}
		Map<Id, Id> householdBySurvivor = HouseholdService.getHouseholdIdsFor(survivors);
		Map<Id, Set<Id>> moving = new Map<Id, Set<Id>>();
		Integer total = 0;
		for (Id mergedId : merged) {
			Noted noted = NOTED_BY_PERSON.get(mergedId);
			Id survivorId = SURVIVOR_BY_MERGED.get(mergedId);
			Id household = householdBySurvivor.get(survivorId);
			// A kept person with no household has nowhere to move the giving to, and one already in
			// the merged-away person's household needs no move, unless an earlier one is put right.
			if (noted.giving.isEmpty() || household == null || (!again && household == noted.household)) {
				continue;
			}
			if (!moving.containsKey(survivorId)) {
				moving.put(survivorId, new Set<Id>());
			}
			moving.get(survivorId).addAll(noted.giving);
			total += noted.giving.size();
			if (noted.cutShort && !again) {
				ErrorLogger.logMessage(
					BarnHelp.text('Giving', 'Giving_Merge_HouseholdOverflow', new List<Object>{ followedCap }),
					CONTEXT,
					ErrorLogger.SEVERITY_WARNING,
					survivorId
				);
			}
		}
		if (moving.isEmpty()) {
			return;
		}
		// Where no job can be queued (a batch has one, which the merge's own upkeep takes) or the one
		// job belongs to the caller's next step (inside a Queueable), the transaction has the longer
		// limits of background work, and saves them all itself.
		if (
			total > savedInMergeCap &&
			!System.isFuture() &&
			!System.isQueueable() &&
			Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()
		) {
			AsyncStarter.queue(new MergedDonorHouseholds(moving), CONTEXT);
			return;
		}
		// The change of household that brings `again` has its own recompute for both households.
		save(moving, !again);
	}

	/**
	 * Writes the household each kept person has as this runs. The gift and commitment triggers do
	 * the rest: the totals of both households are recalculated, and mirrored records follow.
	 */
	private static void save(Map<Id, Set<Id>> givingBySurvivor, Boolean recomputeCredits) {
		Map<Id, Id> householdBySurvivor = HouseholdService.getHouseholdIdsFor(givingBySurvivor.keySet());
		// By id, so a record noted for two people merged into one is in the statement once.
		Map<Id, SObject> gifts = new Map<Id, SObject>();
		Map<Id, SObject> commitments = new Map<Id, SObject>();
		Set<Id> households = new Set<Id>();
		for (Id survivorId : givingBySurvivor.keySet()) {
			Id household = householdBySurvivor.get(survivorId);
			if (household == null) {
				continue;
			}
			households.add(household);
			for (Id recordId : givingBySurvivor.get(survivorId)) {
				if (recordId.getSObjectType() == Gift__c.SObjectType) {
					gifts.put(recordId, new Gift__c(Id = recordId, Household__c = household));
				} else {
					commitments.put(recordId, new Commitment__c(Id = recordId, Household__c = household));
				}
			}
		}
		write(gifts);
		write(commitments);
		if (recomputeCredits && !gifts.isEmpty()) {
			HouseholdSoftCreditRecompute.enqueue(households);
		}
	}

	private static void write(Map<Id, SObject> rowsById) {
		if (rowsById.isEmpty()) {
			return;
		}
		ErrorLogger.logFailures(
			Database.update(rowsById.values(), false, AccessLevel.SYSTEM_MODE),
			new List<Id>(rowsById.keySet()),
			CONTEXT,
			ErrorLogger.SEVERITY_WARNING
		);
	}

	/**
	 * The deleted record behind each person id a gift may name: a contact is itself, a person
	 * stored as an account is named by the account or by the contact the platform keeps behind it.
	 * An organization or a household is no person, and is absent.
	 */
	private static Map<Id, Id> recordsByPerson(List<SObject> records) {
		Map<Id, Id> result = new Map<Id, Id>();
		Set<Id> accountIds = new Set<Id>();
		for (SObject record : records) {
			if (record.getSObjectType() == Contact.SObjectType) {
				result.put(record.Id, record.Id);
			} else {
				accountIds.add(record.Id);
			}
		}
		Map<Id, Id> contactByAccount = PersonRecordSelector.getPersonContactIds(accountIds);
		for (Id accountId : contactByAccount.keySet()) {
			result.put(accountId, accountId);
			result.put(contactByAccount.get(accountId), accountId);
		}
		return result;
	}

	/** Notes the rows that count in their donor's own household. */
	private static void noteAll(List<SObject> rows, Map<Id, Id> recordByPerson) {
		Boolean cutShort = rows.size() > followedCap;
		for (Integer i = 0; i < Math.min(rows.size(), followedCap); i++) {
			Id contactId = (Id) rows[i].get('Donor_Contact__c');
			Id donorId = contactId != null ? contactId : (Id) rows[i].get('Donor_Account__c');
			Noted noted = NOTED_BY_PERSON.get(recordByPerson.get(donorId));
			if (noted != null && noted.household == rows[i].get('Household__c')) {
				noted.giving.add(rows[i].Id);
			}
		}
		if (cutShort) {
			for (Id recordId : recordByPerson.values()) {
				if (NOTED_BY_PERSON.containsKey(recordId)) {
					NOTED_BY_PERSON.get(recordId).cutShort = true;
				}
			}
		}
	}

	/**
	 * One more than is followed, to know when there are more; fewer once a large delete, which
	 * calls this for every 200 people, has read most of what its transaction may.
	 */
	private static Integer rowsToRead() {
		return Math.min(followedCap + 1, (Limits.getLimitQueryRows() - Limits.getQueryRows()) / 10);
	}
}
