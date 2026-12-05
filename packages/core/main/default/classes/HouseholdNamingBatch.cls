/**
 * Rewrites the name and greetings of every household the org has not taken over by hand, and
 * fills only the blank greetings of a custom-named one. Started from the settings page
 * after a naming pattern changes.
 */
public with sharing class HouseholdNamingBatch implements Database.Batchable<SObject>, Database.Stateful {
	public Integer householdsRead = 0;
	public Integer householdsChanged = 0;

	/**
	 * Households left untouched because they already carry a native Nonprofit Cloud
	 * household group, mutual exclusion: BarnCRM
	 * never rewrites the name or greetings of an Account somebody else's household model
	 * owns.
	 */
	public Integer householdsSkippedNative = 0;

	public Database.QueryLocator start(Database.BatchableContext context) {
		return HouseholdSelector.getHouseholdsForRecomputeLocator();
	}

	public void execute(Database.BatchableContext context, List<SObject> scope) {
		Set<Id> householdIds = new Map<Id, SObject>(scope).keySet();
		householdsRead += householdIds.size();
		// applyNaming leaves out the native households, asking once for the whole scope, and
		// says which they were.
		Set<Id> nativeHouseholds = new Set<Id>();
		householdsChanged += HouseholdNamingService.applyNaming(householdIds, nativeHouseholds);
		householdsSkippedNative += nativeHouseholds.size();
	}

	/**
	 * The counts stay on the job (read, rewritten, and left alone because the household is a
	 * native Nonprofit Cloud one) so that the settings page can report what happened, and the
	 * person who started the recompute is told.
	 */
	public void finish(Database.BatchableContext context) {
		// A chunk stopped by a limit is in none of the counts, and no catch saw it.
		Boolean stopped = DataJobs.chunkStopped(context, null);
		JobNotifier.aboutSettings(
			UserInfo.getUserId(),
			System.Label.Core_JobNotice_HouseholdNaming,
			stopped,
			String.format(
				BarnHelp.text('Core', 'Core_JobNotice_HouseholdNamingBody'),
				new List<Object>{
					householdsRead.format(),
					householdsChanged.format(),
					householdsSkippedNative.format()
				}
			) + (stopped ? ' ' + BarnHelp.text('Core', 'Core_DataJobs_PartStopped') : ''),
			JobNotifier.SECTION_HOUSEHOLD_NAMES
		);
	}
}
