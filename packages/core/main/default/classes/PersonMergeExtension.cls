/**
 * The seam a dependent package uses to finish its own upkeep once, after a background run that
 * merged many people, in the shape of `HouseholdDependentsExtension`. Registered in the module's
 * catalog row and called by `PersonMergeRun`.
 */
@NamespaceAccessible
public interface PersonMergeExtension {
	/**
	 * Called once the run has ended, outside any trigger and as the person who started it, with
	 * the people the run kept. A throw is logged and stops nothing.
	 */
	void afterMergeRun(Set<Id> survivorIds);
}
