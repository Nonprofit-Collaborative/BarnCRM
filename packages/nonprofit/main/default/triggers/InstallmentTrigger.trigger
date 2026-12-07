/**
 * The one trigger on Scheduled_Payment__c. Handlers come from Automation_Registry__mdt through
 * the Core dispatcher.
 */
trigger InstallmentTrigger on Scheduled_Payment__c(
	before insert,
	before update,
	before delete,
	after insert,
	after update,
	after delete,
	after undelete
) {
	TriggerDispatcher.run('Scheduled_Payment__c');
}
