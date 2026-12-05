/**
 * The one trigger on Installment__c. Handlers come from Automation_Registry__mdt through
 * the Core dispatcher.
 */
trigger InstallmentTrigger on Installment__c(
	before insert,
	before update,
	before delete,
	after insert,
	after update,
	after delete,
	after undelete
) {
	TriggerDispatcher.run('Installment__c');
}
