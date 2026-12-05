/**
 * The Requests queue (`Project_Requests`), where a request from outside lands. A queue
 * cannot ship in a package, so the first install creates it; one an admin deletes later stays
 * deleted, and such requests then stay with the user that saved them.
 *
 * System mode, `without sharing`: a queue and its object are setup records no user edits from
 * Projects. It writes only that one queue and its Request object row.
 */
public without sharing class ProjectRequestsQueue implements Queueable {
	public static final String QUEUE_NAME = 'Project_Requests';
	/** The queue's label in Setup. */
	public static final String QUEUE_LABEL = 'Requests';
	private static final String CONTEXT = 'ProjectRequestsQueue';
	/** The queue's API name; a test sets a queue of its own. */
	@TestVisible
	private static String queueName = QUEUE_NAME;

	/** Each queue looked up in this transaction, by API name, so a load of requests reads it once. */
	private static Map<String, Id> found = new Map<String, Id>();

	/** The Requests queue, or null where there is none. */
	public static Id find() {
		if (!found.containsKey(queueName)) {
			List<Group> queues = [
				SELECT Id
				FROM Group
				WHERE DeveloperName = :queueName AND Type = 'Queue'
				WITH SYSTEM_MODE
				LIMIT 1
			];
			found.put(queueName, queues.isEmpty() ? null : queues[0].Id);
		}
		return found.get(queueName);
	}

	/** Queues the job that creates the queue. A queue is a setup object, so it is written apart. */
	public static void requestCreate() {
		try {
			AsyncStarter.queue(new ProjectRequestsQueue(), CONTEXT);
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT);
		}
	}

	public void execute(QueueableContext jobContext) {
		ensure();
	}

	/** Creates the queue for requests when it is missing; null, with the reason logged, when refused. */
	public static Id ensure() {
		Id existing = find();
		// A test never writes the org's queue: it makes one of its own (ProjectsTestData).
		if (existing != null || (Test.isRunningTest() && queueName == QUEUE_NAME)) {
			return existing;
		}
		Group queue = new Group(
			Name = QUEUE_LABEL,
			DeveloperName = queueName,
			Type = 'Queue',
			DoesSendEmailToMembers = false
		);
		try {
			Database.insert(queue, AccessLevel.SYSTEM_MODE);
			Database.insert(
				new QueueSobject(QueueId = queue.Id, SobjectType = Schema.SObjectType.Project_Request__c.getName()),
				AccessLevel.SYSTEM_MODE
			);
		} catch (DmlException refused) {
			ErrorLogger.log(refused, CONTEXT);
			return null;
		}
		found.put(queueName, queue.Id);
		return queue.Id;
	}
}
