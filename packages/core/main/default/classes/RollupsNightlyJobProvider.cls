/**
 * The class Core finds by name (registered in its catalog row) to add the nightly rollup
 * recalculation to the one nightly run. While Rollup Builder is turned off in BarnCRM Settings
 * there is no rollup step.
 */
public with sharing class RollupsNightlyJobProvider implements NightlyStepProvider {
	public RollupsNightlyJobProvider() {
		// Built by name from Core (NightlyJobs), so it needs a public constructor.
	}

	public List<NightlyStep> nightlySteps() {
		return new List<NightlyStep>{ RollupScheduler.step() };
	}
}
