/**
 * The one trigger on Commitment__c. Every handler is registered in
 * Automation_Registry__mdt and run by the Core dispatcher, so nothing is added here.
 *
 */
trigger CommitmentTrigger on Commitment__c(
	before insert,
	before update,
	before delete,
	after insert,
	after update,
	after delete,
	after undelete
) {
	TriggerDispatcher.run('Commitment__c');
}
