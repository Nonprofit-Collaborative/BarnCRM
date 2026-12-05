/**
 * Asks every installed `HouseholdDependentsExtension` which of a set of households it still
 * credits records to, so the empty household tidy-up keeps them.
 *
 * Each module registers its class in its catalog row (`ModuleExtensions`). An
 * extension that is not installed is absent and asks nothing. One that is installed but cannot
 * be built, does not implement the interface, or throws while answering reports every household
 * it was asked about as dependent, and the failure is logged: not being able to answer is not
 * answering no, and a household kept by mistake costs far less than history cleared by mistake
 * (the empty household delete rule).
 */
@NamespaceAccessible
public with sharing class HouseholdDependentsExtensions {
	/**
	 * Of these households, the ones any installed extension still credits records to. Never
	 * null.
	 */
	@NamespaceAccessible
	public static Set<Id> householdsWithDependents(Set<Id> householdIds) {
		Set<Id> dependent = new Set<Id>();
		if (householdIds == null || householdIds.isEmpty()) {
			return dependent;
		}
		List<Object> extensions = ModuleExtensions.all(HouseholdDependentsExtension.class);
		if (!ModuleExtensions.unusable(HouseholdDependentsExtension.class).isEmpty()) {
			extensions.add(new EveryHouseholdDependent());
		}
		for (Object extension : extensions) {
			dependent.addAll(ask((HouseholdDependentsExtension) extension, householdIds));
		}
		return dependent;
	}

	/** One extension's answer; every household when it cannot answer. */
	private static Set<Id> ask(HouseholdDependentsExtension extension, Set<Id> householdIds) {
		try {
			Set<Id> answer = extension.householdsWithDependents(new Set<Id>(householdIds));
			return answer == null ? new Set<Id>() : answer;
		} catch (Exception cannotAnswer) {
			ErrorLogger.log(cannotAnswer, 'HouseholdDependentsExtensions.householdsWithDependents');
			return householdIds;
		}
	}

	/** Stands in for an installed extension that cannot be used: it keeps every household. */
	@TestVisible
	private class EveryHouseholdDependent implements HouseholdDependentsExtension {
		public Set<Id> householdsWithDependents(Set<Id> householdIds) {
			return householdIds;
		}
	}
}
