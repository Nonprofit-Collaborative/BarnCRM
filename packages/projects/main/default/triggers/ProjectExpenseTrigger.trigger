/**
 * The one trigger on Project_Expense__c: routes the saves through the Core dispatcher, which runs
 * the handlers in the automation registry. Open status with approvals on.
 *
 */
trigger ProjectExpenseTrigger on Project_Expense__c(before insert, before update) {
	TriggerDispatcher.run('Project_Expense__c');
}
