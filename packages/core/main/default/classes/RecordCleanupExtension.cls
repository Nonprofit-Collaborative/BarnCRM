/**
 * A module's pass of the nightly Record Cleanup (`RecordRetentionBatch`):
 * the module names its own rows past their retention, and Core deletes them after its own
 * passes, one pass per module, in catalog order. A module registers its class in its catalog
 * row's `Extensions__c` (`RecordCleanupExtension: <Class>`); Core finds it through
 * `ModuleExtensions` and names no module class. A module that is not installed, or whose class
 * fails, is skipped and the run goes on.
 */
@NamespaceAccessible
public interface RecordCleanupExtension {
	/**
	 * The module's rows to delete now, read in system mode (the run works for the organization), or null when it keeps every row this run. Only `Id` is needed.
	 */
	Database.QueryLocator expiredRecords();
}
