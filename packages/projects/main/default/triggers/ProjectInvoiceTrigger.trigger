/**
 * The one trigger on Project_Invoice__c: routes the deletes through the Core dispatcher, which
 * runs the handlers in the automation registry. Only a Draft can be deleted.
 *
 */
trigger ProjectInvoiceTrigger on Project_Invoice__c(before delete) {
	TriggerDispatcher.run('Project_Invoice__c');
}
