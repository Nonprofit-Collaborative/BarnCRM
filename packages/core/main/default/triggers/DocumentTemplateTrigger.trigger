/**
 * One trigger for Document_Template__c. It does nothing itself: the Core dispatcher reads the
 * automation registry and runs the handlers registered for this object.
 */
trigger DocumentTemplateTrigger on Document_Template__c(
	before insert,
	before update,
	before delete,
	after insert,
	after update
) {
	TriggerDispatcher.run('Document_Template__c');
}
