/**
 * One trigger for Service_Delivery__c. It does nothing itself: the Core dispatcher reads the
 * automation registry and runs the handlers registered for this object, in order, each of them
 * bypassable from the settings console unless its row always runs.
 */
trigger ServiceDeliveryTrigger on Service_Delivery__c(
	before insert,
	before update,
	before delete,
	after insert,
	after update,
	after delete,
	after undelete
) {
	TriggerDispatcher.run('Service_Delivery__c');
}
