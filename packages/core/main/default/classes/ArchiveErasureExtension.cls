/**
 * What erasing a person does to the archive. Archived rows cannot be deleted in the erasure's own
 * transaction (an immediate big object call cannot follow its DML), so `erase` queues
 * `ArchiveErasureJob` and reports the rows as counted, not listed. The job does nothing unless
 * the Erasure record exists once it runs, so a preview, which is rolled back, deletes nothing.
 *
 * `PersonErasureExtensions` asks it after the modules' extensions and before Contact Point
 * Sync's. It is Core's own, so it needs only `public`.
 */
public with sharing class ArchiveErasureExtension implements PersonErasureExtension {
	public ArchiveErasureExtension() {
		return;
	}

	/** The archive keeps nothing on the person's own record. */
	public Set<Schema.SObjectField> fieldsToKeep(Schema.SObjectType personType) {
		return new Set<Schema.SObjectField>();
	}

	/** Queues the archive scan when the archive holds any row. */
	public List<PersonErasure.Change> erase(Id personId) {
		List<PersonErasure.Change> changes = new List<PersonErasure.Change>();
		if (personId == null || BigObjectArchiveJob.archivedCount() <= 0) {
			return changes;
		}
		BigObjectArchiveJob.queue(new ArchiveErasureJob(personId));
		changes.add(
			new PersonErasure.Change(
				PersonErasure.DELETED,
				BarnHelp.text('Core', 'Core_ArchiveViewer_ErasureLabel'),
				0,
				BarnHelp.text('Core', 'Core_ArchiveViewer_ErasureNote')
			)
		);
		return changes;
	}
}
