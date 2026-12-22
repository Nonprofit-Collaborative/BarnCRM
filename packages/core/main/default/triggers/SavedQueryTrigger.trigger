/**
 * The one trigger on Saved_Query__c. It does nothing itself: the Core dispatcher reads the
 * automation registry and runs the handlers registered for this object.
 */
trigger SavedQueryTrigger on Saved_Query__c(before insert, before update, after undelete) {
	TriggerDispatcher.run('Saved_Query__c');
}
