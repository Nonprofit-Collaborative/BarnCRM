/**
 * The one trigger on Payment_Event__c: routes the saves through the Core dispatcher, which runs the
 * handlers in the automation registry. Queue Key (`PaymentEventQueueKey`).
 */
trigger PaymentEventTrigger on Payment_Event__c(before insert, before update) {
	TriggerDispatcher.run('Payment_Event__c');
}
