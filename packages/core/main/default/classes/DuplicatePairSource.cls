/**
 * The seam a module uses to add its own pairs to the duplicate scan (`DuplicateScanBatch`), after
 * the org's duplicate rules and the match sources. A module registers its class in its catalog
 * row's `Extensions__c` (`DuplicatePairSource: <Class>`); Core finds it through
 * `ModuleExtensions` and names no module class. A source that fails is logged and counted as a
 * failed source; the scan goes on.
 */
@NamespaceAccessible
public interface DuplicatePairSource {
	/**
	 * The pairs this source finds among these records, all of one object, read as the person
	 * running the scan. Each pair carries a reason and no rule; the scan folds repeats. Never
	 * null.
	 */
	List<DuplicateService.Pair> pairsFor(List<Id> recordIds);
}
