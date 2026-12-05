/**
 * Where an archive rule moves its records. Core ships all three: Files (`ArchiveToFiles`), BigObject (`ArchiveToBigObject`)
 * and OffPlatform (`OffPlatformArchiveDestination`), which `ArchiveDestinations` names directly; the
 * off-platform send itself is a module's `OffPlatformDestination`.
 *
 * The caller has already checked the person's permissions, the object and the count
 * before `start` is asked. A destination checks what only it knows.
 */
public interface ArchiveDestination {
	/** The destination's value in the rule's `destination` key: Files, BigObject or OffPlatform. */
	String key();

	/**
	 * Why this destination cannot be used in this org now, as a sentence for the person, or null
	 * when it can. Asked before a rule is saved or run.
	 */
	String unavailableReason();

	/**
	 * Starts moving the run's records and returns its data job (`Import_Batch__c`), already saved.
	 * Throws an exception whose message is for the person when it refuses.
	 */
	Import_Batch__c start(ArchiveRun run);
}
