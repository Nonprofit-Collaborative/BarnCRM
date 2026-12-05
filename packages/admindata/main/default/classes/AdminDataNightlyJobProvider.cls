/**
 * The archive and backup steps of BarnCRM's nightly run (`NightlyStepProvider`): Backup Sets at
 * two in the morning and Archive Rules at three. Found through the module catalog, so Core's
 * nightly run names neither step's class.
 */
@NamespaceAccessible
public with sharing class AdminDataNightlyJobProvider implements NightlyStepProvider {
	@NamespaceAccessible
	public AdminDataNightlyJobProvider() {
		return;
	}

	public List<NightlyStep> nightlySteps() {
		return new List<NightlyStep>{ BackupSetSchedule.step(), ArchiveRulesStep.step() };
	}
}
