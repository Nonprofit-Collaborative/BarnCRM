/**
 * The allocation reads and writes that are the gift save's own bookkeeping, whoever is saving.
 *
 * `without sharing` and system mode, because each is a fact about the gift, not about what the
 * saving user may see. A person may create a gift for an owner whose records they cannot see
 * afterwards: the gift's default allocation must still be written, and the check that its
 * allocations add up must still count it, or the save is refused for a reason the person can do
 * nothing about. Anyone who can see the gift can see all of its allocations (they are controlled
 * by the gift), so for every other save these answers are what the user would read anyway.
 * Nothing read here is shown: the total check answers only whether a gift's allocations add up.
 * The inputs are identifiers of gifts in the save; nothing reaches a dynamic query.
 */
public without sharing class GiftAllocationBookkeeping {
	/** Every allocation of these gifts, for the total check. */
	public static List<Gift_Allocation__c> allocationsOf(Set<Id> giftIds) {
		return [
			SELECT Gift__c, Amount__c
			FROM Gift_Allocation__c
			WHERE Gift__c IN :giftIds
			WITH SYSTEM_MODE
		];
	}

	/** The gifts among these that already have an allocation. */
	public static Set<Id> giftsWithAllocations(Set<Id> giftIds) {
		Set<Id> found = new Set<Id>();
		for (Gift_Allocation__c allocation : allocationsOf(giftIds)) {
			found.add(allocation.Gift__c);
		}
		return found;
	}

	/** Writes the default allocations the save requires. */
	public static void insertDefaultAllocations(List<Gift_Allocation__c> allocations) {
		Database.insert(allocations, AccessLevel.SYSTEM_MODE);
	}
}
