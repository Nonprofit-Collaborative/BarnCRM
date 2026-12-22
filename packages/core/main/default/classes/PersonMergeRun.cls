/**
 * A background run that merges many people, a few in each transaction.
 *
 * A batch transaction may queue one job, and Core's own upkeep after a merge takes it. So a
 * module whose upkeep needs a job of its own leaves it out while a run is under way
 * (`isUnderWay`) and does it for everyone the run kept, once, when the run ends
 * (`PersonMergeExtension`).
 */
@NamespaceAccessible
public with sharing class PersonMergeRun {
	private static final String CONTEXT = 'Upkeep after a merge run';

	private static Boolean underWay = false;

	/** Says that the merges that follow in this transaction are a run's. Always paired with `stop`. */
	@NamespaceAccessible
	public static void start() {
		underWay = true;
	}

	@NamespaceAccessible
	public static void stop() {
		underWay = false;
	}

	/** Whether the merge being saved is one of a run's, whose end calls `PersonMergeExtension`. */
	@NamespaceAccessible
	public static Boolean isUnderWay() {
		return underWay;
	}

	/** Calls every installed module's extension with the people the run kept. Never throws. */
	@NamespaceAccessible
	public static void finish(Set<Id> survivorIds) {
		if (survivorIds == null || survivorIds.isEmpty()) {
			return;
		}
		for (Object extension : ModuleExtensions.all(PersonMergeExtension.class)) {
			try {
				((PersonMergeExtension) extension).afterMergeRun(survivorIds);
			} catch (Exception caught) {
				ErrorLogger.log(caught, CONTEXT);
			}
		}
	}
}
