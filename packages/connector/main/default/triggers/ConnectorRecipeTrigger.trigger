/**
 * One trigger for Connector_Recipe__c. It does nothing itself: the Core dispatcher reads the
 * automation registry and runs the handlers registered for this object, in order, each of them
 * bypassable from the settings console unless its row always runs.
 */
trigger ConnectorRecipeTrigger on Connector_Recipe__c(before insert, before update) {
	TriggerDispatcher.run('Connector_Recipe__c');
}
