/**
 * The one trigger on Time_Entry__c: routes the saves through the Core dispatcher, which runs the
 * handlers in the automation registry. Rate snapshot and Open status,
 * both off unless their setting is on.
 */
trigger TimeEntryTrigger on Time_Entry__c(before insert, before update) {
	TriggerDispatcher.run('Time_Entry__c');
}
