/**
 * The class Core finds by name (registered in its catalog row) to add the Programs step to
 * the one nightly run: the run that keeps repeating session
 * schedules' sessions created to the horizon.
 */
@NamespaceAccessible
public with sharing class ProgramsNightlyJobProvider implements NightlyStepProvider {
	@NamespaceAccessible
	public ProgramsNightlyJobProvider() {
		// Built by name from Core (NightlyJobs), so it needs a public constructor.
	}

	public List<NightlyStep> nightlySteps() {
		return new List<NightlyStep>{ SessionScheduleBatch.step() };
	}
}
