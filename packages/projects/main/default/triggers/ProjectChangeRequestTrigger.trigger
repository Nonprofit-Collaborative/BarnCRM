/**
 * The one trigger on Project_Change_Request__c: routes the saves through the Core dispatcher,
 * which runs the handlers in the automation registry. New change requests
 * need Track change requests on (`ProjectChangeRequestHandler`).
 */
trigger ProjectChangeRequestTrigger on Project_Change_Request__c(before insert) {
	TriggerDispatcher.run('Project_Change_Request__c');
}
