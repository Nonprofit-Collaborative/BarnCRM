/**
 * The request rules (registry rows `Project_Request_Rules` on Request and
 * `Project_Request_Comment_Notices` on Request Comment, both Always Runs).
 *
 * Before save: the due date from the priority, the requesting organization from the requester,
 * and Resolved Date. After save: owners get a bell notice when a request is assigned to them,
 * requesters an email. Notices and emails never fail a save.
 */
@NamespaceAccessible
public with sharing class ProjectRequestHandler extends TriggerHandler {
	public static final String IN_PROGRESS = 'In Progress';
	public static final String RESOLVED = 'Resolved';
	private static final Set<String> FINISHED = new Set<String>{ RESOLVED, 'Closed' };
	/** Bell notices kept to this many a transaction, so a bulk load cannot flood the bell. */
	private static final Integer NOTICE_CAP = 50;
	private static final String NOTICE_TYPE = 'Projects_Request';
	private static final String CONTEXT = 'ProjectRequestHandler';

	/** Every notice title and email subject handed on this transaction, for the tests. */
	@TestVisible
	private static List<String> sent = new List<String>();

	@NamespaceAccessible
	public ProjectRequestHandler() {
		return;
	}

	public override void beforeInsert() {
		if (isComment()) {
			return;
		}
		// New requests need Track requests and issues; saved ones can still be worked.
		Boolean turnedOn = ProjectsSettings.requestsEnabled();
		List<Project_Request__c> needAccount = new List<Project_Request__c>();
		for (Project_Request__c row : (List<Project_Request__c>) newRecords()) {
			if (!turnedOn) {
				row.addError(BarnHelp.text('Projects', 'Projects_Requests_TurnedOff'));
				continue;
			}
			if (row.Due_Date__c == null) {
				row.Due_Date__c = addWeekdays(Date.today(), ProjectsSettings.requestDueDays(row.Priority__c));
			}
			if (row.Account__c == null && row.Requester__c != null) {
				needAccount.add(row);
			}
			stampResolved(row, null);
		}
		if (!needAccount.isEmpty()) {
			new Elevated().fillAccounts(needAccount);
		}
	}

	public override void beforeUpdate() {
		if (isComment()) {
			return;
		}
		Map<Id, SObject> before = oldRecordsById();
		for (Project_Request__c row : (List<Project_Request__c>) newRecords()) {
			stampResolved(row, (Project_Request__c) before.get(row.Id));
		}
	}

	public override void afterInsert() {
		if (isComment()) {
			emailSharedComments((List<Project_Request_Comment__c>) newRecords());
			return;
		}
		Map<Id, String> titles = new Map<Id, String>();
		for (Project_Request__c row : (List<Project_Request__c>) newRecords()) {
			if (isOthersUser(row.OwnerId)) {
				titles.put(row.Id, BarnHelp.text('Projects', 'Projects_Requests_Notice_Assigned', named(row)));
			}
		}
		notifyOwners(titles, (List<Project_Request__c>) newRecords());
	}

	public override void afterUpdate() {
		if (isComment()) {
			return;
		}
		Map<Id, SObject> before = oldRecordsById();
		Map<Id, String> titles = new Map<Id, String>();
		Set<Id> nowResolved = new Set<Id>();
		for (Project_Request__c row : (List<Project_Request__c>) newRecords()) {
			Project_Request__c old = (Project_Request__c) before.get(row.Id);
			if (row.OwnerId != old.OwnerId && isOthersUser(row.OwnerId)) {
				titles.put(row.Id, BarnHelp.text('Projects', 'Projects_Requests_Notice_Assigned', named(row)));
			}
			if (row.Status__c == RESOLVED && old.Status__c != RESOLVED) {
				nowResolved.add(row.Id);
			}
		}
		notifyOwners(titles, (List<Project_Request__c>) newRecords());
		if (!nowResolved.isEmpty()) {
			emailRequesters(nowResolved, null);
		}
	}

	/** Today plus a number of weekdays: Saturday and Sunday are not counted. */
	public static Date addWeekdays(Date start, Integer days) {
		Date day = start;
		Integer added = 0;
		while (added < days) {
			day = day.addDays(1);
			// 0 is Sunday and 6 Saturday, counted from a known Sunday.
			Integer weekday = Math.mod(Date.newInstance(1900, 1, 7).daysBetween(day), 7);
			if (weekday != 0 && weekday != 6) {
				added++;
			}
		}
		return day;
	}

	private Boolean isComment() {
		List<SObject> rows = newRecords();
		return rows != null && !rows.isEmpty() && rows[0] instanceof Project_Request_Comment__c;
	}

	private static void stampResolved(Project_Request__c row, Project_Request__c old) {
		if (FINISHED.contains(row.Status__c)) {
			if (row.Resolved_Date__c == null) {
				row.Resolved_Date__c = Datetime.now();
			}
		} else if (old != null && row.Status__c != 'Cancelled') {
			row.Resolved_Date__c = null;
		}
	}

	private static Boolean isUser(Id ownerId) {
		return ownerId != null && ownerId.getSObjectType() == User.SObjectType;
	}

	private static Boolean isOthersUser(Id ownerId) {
		return isUser(ownerId) && ownerId != UserInfo.getUserId();
	}

	/** The request number and subject, the two values every notice and email names. */
	private static List<Object> named(Project_Request__c row) {
		return new List<Object>{ row.Name == null ? '' : row.Name, row.Subject__c };
	}

	/**
	 * One bell notice per request, to its owner (a queue's members when a queue owns it), never
	 * to the person saving, up to the cap.
	 */
	private static void notifyOwners(Map<Id, String> titles, List<Project_Request__c> rows) {
		Set<Id> queueIds = new Set<Id>();
		for (Project_Request__c row : rows) {
			if (titles.containsKey(row.Id) && row.OwnerId != null && !isUser(row.OwnerId)) {
				queueIds.add(row.OwnerId);
			}
		}
		Map<Id, Set<String>> members = queueIds.isEmpty()
			? new Map<Id, Set<String>>()
			: new Elevated().queueMembers(queueIds);
		Integer count = 0;
		for (Project_Request__c row : rows) {
			String title = titles.get(row.Id);
			Set<String> recipients = isUser(row.OwnerId) ? new Set<String>{ row.OwnerId } : members.get(row.OwnerId);
			if (recipients != null) {
				recipients.remove(UserInfo.getUserId());
			}
			if (title == null || recipients == null || recipients.isEmpty() || count >= NOTICE_CAP) {
				continue;
			}
			count++;
			sent.add(title);
			JobNotifier.ownType(
				NOTICE_TYPE,
				recipients,
				title,
				row.Subject__c == null ? title : row.Subject__c,
				row.Id,
				CONTEXT + '.notifyOwners'
			);
		}
	}

	private static void emailSharedComments(List<Project_Request_Comment__c> comments) {
		Map<Id, String> bodies = new Map<Id, String>();
		for (Project_Request_Comment__c comment : comments) {
			if (comment.Shared__c) {
				bodies.put(comment.Request__c, comment.Body__c);
			}
		}
		if (!bodies.isEmpty()) {
			emailRequesters(bodies.keySet(), bodies);
		}
	}

	/**
	 * Emails each request's requester: a shared comment when `comments` names one, otherwise the
	 * resolution. A requester with no email address gets none.
	 */
	private static void emailRequesters(Set<Id> requestIds, Map<Id, String> comments) {
		List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
		for (Project_Request__c request : new Elevated().withRequesters(requestIds)) {
			String subject = comments == null
				? BarnHelp.text('Projects', 'Projects_Requests_Email_ResolvedSubject', named(request))
				: BarnHelp.text('Projects', 'Projects_Requests_Email_CommentSubject', named(request));
			String body = comments == null ? request.Resolution__c : comments.get(request.Id);
			Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
			email.setTargetObjectId(request.Requester__c);
			email.setSaveAsActivity(false);
			email.setSubject(subject);
			email.setPlainTextBody(body == null ? subject : body);
			emails.add(email);
			sent.add(subject);
		}
		if (emails.isEmpty() || Limits.getEmailInvocations() >= Limits.getLimitEmailInvocations()) {
			return;
		}
		try {
			Messaging.sendEmail(emails, false);
		} catch (Exception refused) {
			// An org with email turned off, or out of its daily allowance: the save still stands.
			ErrorLogger.log(refused, CONTEXT + '.emailRequesters');
		}
	}

	/**
	 * The reads a save needs when the saving user cannot read Contact or the queue's members
	 * themselves: system mode, only for the requests being saved.
	 */
	private without sharing class Elevated {
		void fillAccounts(List<Project_Request__c> rows) {
			Set<Id> contactIds = new Set<Id>();
			for (Project_Request__c row : rows) {
				contactIds.add(row.Requester__c);
			}
			Map<Id, Contact> contacts = new Map<Id, Contact>(
				[SELECT Id, AccountId FROM Contact WHERE Id IN :contactIds WITH SYSTEM_MODE]
			);
			for (Project_Request__c row : rows) {
				Contact requester = contacts.get(row.Requester__c);
				if (requester != null) {
					row.Account__c = requester.AccountId;
				}
			}
		}

		/** The users in each queue, directly named (not through roles or groups). */
		Map<Id, Set<String>> queueMembers(Set<Id> queueIds) {
			Map<Id, Set<String>> members = new Map<Id, Set<String>>();
			for (GroupMember member : [
				SELECT GroupId, UserOrGroupId
				FROM GroupMember
				WHERE GroupId IN :queueIds
				WITH SYSTEM_MODE
				LIMIT 500
			]) {
				if (isUser(member.UserOrGroupId)) {
					if (!members.containsKey(member.GroupId)) {
						members.put(member.GroupId, new Set<String>());
					}
					members.get(member.GroupId).add(member.UserOrGroupId);
				}
			}
			return members;
		}

		List<Project_Request__c> withRequesters(Set<Id> requestIds) {
			return [
				SELECT Id, Name, Subject__c, Resolution__c, Requester__c
				FROM Project_Request__c
				WHERE Id IN :requestIds AND Requester__c != NULL AND Requester__r.Email != NULL
				WITH SYSTEM_MODE
			];
		}
	}
}
