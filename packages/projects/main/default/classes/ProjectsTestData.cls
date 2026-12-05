/** Records the Project Management tests share: users, an active project and its tasks. */
@IsTest
public class ProjectsTestData {
	public static final String ADMIN_SET = 'Projects_Admin';

	public static User admin() {
		return TestUsers.adminWith(ADMIN_SET);
	}

	/** A Team Member-like user: Projects Staff only, no Manage Projects. */
	public static User staff(String lastName) {
		return TestUsers.standardUserWith(lastName, new List<String>{ 'Projects_Staff' });
	}

	/**
	 * A Requests queue of the test's own, as the install makes it, used by requests from outside
	 * for the rest of the test. The org's queue is real data, and a package build org has none.
	 */
	public static Id createRequestsQueue() {
		ProjectRequestsQueue.queueName = 'Barn_Test_Requests_' + Math.abs(Crypto.getRandomInteger());
		Id created;
		// A queue is a setup object, so it is written in a context of its own (no mixed DML).
		System.runAs(TestUsers.setupRunner()) {
			created = ProjectRequestsQueue.ensure();
		}
		return created;
	}

	/**
	 * The test's Requests queue. A test compares a request's OwnerId with it rather than reading
	 * Owner.Type, which came back blank for a queue owner on the barn-platform gate run
	 * (2026-11-13).
	 */
	public static Id requestsQueueId() {
		return ProjectRequestsQueue.find();
	}

	public static Project__c project(String status, Decimal budgetHours) {
		Project__c project = new Project__c(
			Name = 'Test Rollout',
			Type__c = 'Salesforce Implementation',
			Status__c = status,
			Start_Date__c = Date.today().addDays(-30),
			Target_Date__c = Date.today().addDays(30),
			Budget_Hours__c = budgetHours,
			Hourly_Rate__c = 100
		);
		insert project;
		return project;
	}

	public static Project_Task__c task(Id projectId, String name, Date due, Boolean milestone) {
		Project_Task__c task = new Project_Task__c(
			Project__c = projectId,
			Name = name,
			Status__c = 'Not Started',
			Due_Date__c = due,
			Milestone__c = milestone,
			Assigned_To__c = UserInfo.getUserId()
		);
		insert task;
		return task;
	}

	public static Time_Entry__c time(Id projectId, Decimal hours, Boolean billable) {
		Time_Entry__c entry = new Time_Entry__c(
			Project__c = projectId,
			User__c = UserInfo.getUserId(),
			Date__c = Date.today(),
			Hours__c = hours,
			Billable__c = billable
		);
		insert entry;
		return entry;
	}
}
