/**
 * The one trigger on Project_Request_Comment__c: routes the saves through the Core dispatcher.
 * Emails the requester a shared comment.
 */
trigger ProjectRequestCommentTrigger on Project_Request_Comment__c(after insert) {
	TriggerDispatcher.run('Project_Request_Comment__c');
}
