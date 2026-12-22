/**
 * The class Core finds by name (in the module catalog's `Extensions__c`) and calls when a
 * background run that merged many people ends: the automatic household soft credits of every
 * household those merges touched are recomputed once.
 *
 * A household is touched when it is the kept person's own, when it holds a gift they gave, or
 * when it holds a gift they are credited on: the merges have already moved the gifts and credits
 * of the people merged away onto them.
 *
 * `@NamespaceAccessible` with a public no-argument constructor because Core resolves it with
 * `Type.forName`. `without sharing` and `WITH SYSTEM_MODE`, as in
 * `GivingHouseholdDependentsExtension`: it reads household identifiers only, for package upkeep,
 * and shows nothing.
 */
@NamespaceAccessible
public without sharing class GivingPersonMergeExtension implements PersonMergeExtension {
	/** The most households one query names: an aggregate query returns no more rows than this. */
	private static final Integer HOUSEHOLD_CAP = 2000;

	@NamespaceAccessible
	public GivingPersonMergeExtension() {
		return;
	}

	public void afterMergeRun(Set<Id> survivorIds) {
		if (survivorIds == null || survivorIds.isEmpty()) {
			return;
		}
		HouseholdSoftCreditRecompute.enqueue(householdsTouched(survivorIds));
	}

	@TestVisible
	private static Set<Id> householdsTouched(Set<Id> survivorIds) {
		Set<Id> households = new Set<Id>(HouseholdService.getHouseholdIdsFor(survivorIds).values());
		for (AggregateResult given : [
			SELECT Household__c household
			FROM Gift__c
			WHERE Household__c != NULL AND (Donor_Contact__c IN :survivorIds OR Donor_Account__c IN :survivorIds)
			WITH SYSTEM_MODE
			GROUP BY Household__c
			LIMIT :HOUSEHOLD_CAP
		]) {
			households.add((Id) given.get('household'));
		}
		for (AggregateResult credited : [
			SELECT Gift__r.Household__c household
			FROM Soft_Credit__c
			WHERE
				Is_Automatic__c = TRUE
				AND Gift__r.Household__c != NULL
				AND (Contact__c IN :survivorIds
				OR Account__c IN :survivorIds)
			WITH SYSTEM_MODE
			GROUP BY Gift__r.Household__c
			LIMIT :HOUSEHOLD_CAP
		]) {
			households.add((Id) credited.get('household'));
		}
		households.remove(null);
		return households;
	}
}
