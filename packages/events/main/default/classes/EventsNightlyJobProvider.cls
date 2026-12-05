/**
 * The class Core finds by name (registered in its catalog row) to add the Event Management
 * steps to the one nightly run: the morning event email run and, only when
 * Summit Events is installed, the Summit Events import.
 */
@NamespaceAccessible
public with sharing class EventsNightlyJobProvider implements NightlyStepProvider {
	@NamespaceAccessible
	public EventsNightlyJobProvider() {
		// Built by name from Core (NightlyJobs), so it needs a public constructor.
	}

	public List<NightlyStep> nightlySteps() {
		List<NightlyStep> steps = new List<NightlyStep>{ EventEmailScheduler.step() };
		if (SummitEventsAdapter.isInstalled()) {
			steps.add(SummitEventsScheduler.step());
		}
		return steps;
	}
}
