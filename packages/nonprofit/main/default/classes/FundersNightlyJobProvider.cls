/**
 * The class Core finds by name (registered in its catalog row) to add the Funders step to the
 * one nightly run: the grant requirement reminder run.
 */
@NamespaceAccessible
public with sharing class FundersNightlyJobProvider implements NightlyStepProvider {
	@NamespaceAccessible
	public FundersNightlyJobProvider() {
		// Built by name from Core (NightlyJobs), so it needs a public constructor.
	}

	public List<NightlyStep> nightlySteps() {
		return new List<NightlyStep>{ GrantReminderScheduler.step() };
	}
}
