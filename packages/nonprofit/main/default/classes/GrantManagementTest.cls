/**
 * Grant management: checklist tasks by
 * stage, in bulk and once each; ticking a task done; documents with their files; budget lines
 * against spending; the renewal requirement, Start Renewal and the history; a reader changes
 * nothing.
 */
@IsTest(
	testFor='ApexClass:GrantManagementService, ApexClass:GrantManagementController, ApexClass:GrantChecklistHandler, ApexClass:GrantRenewalHandler'
)
private class GrantManagementTest {
	@TestSetup
	static void createTestUsers() {
		TestUsers.adminWith(GrantTestData.ADMIN);
		TestUsers.standardUserWith('Gmreader', new List<String>{ 'BarnCRM_Read_Only', 'Funders_Read_Only' });
		TestUsers.setupRunner();
	}

	private static User reader() {
		return [SELECT Id FROM User WHERE LastName = 'Gmreader' WITH SYSTEM_MODE LIMIT 1];
	}

	private static List<Grant_Requirement__c> requirementsOf(Id grantId, String type) {
		return [
			SELECT Id, Name, Status__c, Due_Date__c, Assigned_To__c, Checklist_Item__c
			FROM Grant_Requirement__c
			WHERE Grant__c = :grantId AND Type__c = :type
			WITH SYSTEM_MODE
			ORDER BY Due_Date__c
		];
	}

	@IsTest
	static void checklistTasksFollowTheStageOncePerGrant() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Date today = Date.today();
			insert new List<Grant_Checklist_Item__c>{
				new Grant_Checklist_Item__c(
					Name = 'Call the program officer',
					Stage__c = 'Prospect',
					Days_Before_Deadline__c = 7,
					Assigned_To__c = UserInfo.getUserId()
				),
				new Grant_Checklist_Item__c(Name = 'Attach the budget', Stage__c = 'Applied'),
				new Grant_Checklist_Item__c(Name = 'Retired step', Stage__c = 'Prospect', Active__c = false)
			};
			Account funder = GrantTestData.funder('Lakeside Foundation');
			List<Grant__c> grants = new List<Grant__c>();
			for (Integer i = 0; i < 60; i++) {
				Grant__c grant = GrantTestData.grant('Grant ' + i, funder.Id, GrantService.STAGE_PROSPECT);
				grant.Application_Deadline__c = today.addDays(30);
				grants.add(grant);
			}

			Test.startTest();
			insert grants;
			Grant__c first = grants[0];
			first.Stage__c = GrantService.STAGE_APPLIED;
			update first;
			Integer added = GrantManagementController.addChecklistTasks(first.Id);
			Test.stopTest();

			List<Grant_Requirement__c> tasks = requirementsOf(first.Id, 'Task');
			Assert.areEqual(2, tasks.size(), 'One task per active item of each stage reached');
			Assert.areEqual(today.addDays(23), tasks[0].Due_Date__c, 'Seven days before the deadline');
			Assert.areEqual(UserInfo.getUserId(), tasks[0].Assigned_To__c, 'The item names who does it');
			Assert.areEqual(today.addDays(30), tasks[1].Due_Date__c, 'Blank days: the deadline');
			Assert.areEqual(0, added, 'Nothing missing, nothing added');
			Assert.areEqual(
				60,
				[
					SELECT COUNT()
					FROM Grant_Requirement__c
					WHERE Name = 'Call the program officer'
					WITH SYSTEM_MODE
				],
				'Every grant inserted at Prospect got its task'
			);
		}
	}

	@IsTest
	static void aTaskIsNeverDueBeforeTodayAndNoDeadlineGivesTwoWeeks() {
		System.runAs(reader()) {
			Date today = Date.today();
			Assert.areEqual(today, GrantManagementService.dueDate(today.addDays(3), 10, today), 'Not in the past');
			Assert.areEqual(today.addDays(14), GrantManagementService.dueDate(null, 10, today), 'No deadline');
			Assert.areEqual(today.addDays(5), GrantManagementService.dueDate(today.addDays(5), null, today), 'On it');
		}
	}

	@IsTest
	static void aTaskIsTickedDoneAndOpenAgain() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Grant__c grant = GrantTestData.grant('Literacy', GrantTestData.funder('Lakeside').Id, 'Prospect');
			insert grant;
			Grant_Requirement__c task = GrantTestData.requirement('Call', grant.Id, Date.today());
			task.Type__c = 'Task';
			insert task;

			Test.startTest();
			GrantManagementController.setTaskDone(task.Id, true);
			Map<String, Object> done = GrantManagementController.getChecklist(grant.Id);
			GrantManagementController.setTaskDone(task.Id, false);
			Test.stopTest();

			Map<String, Object> row = (Map<String, Object>) ((List<Object>) done.get('tasks'))[0];
			Assert.isTrue((Boolean) row.get('done'), 'Done is a done status');
			Assert.isTrue((Boolean) done.get('canEdit'), 'An admin can tick');
			Assert.areEqual('Not Started', requirementsOf(grant.Id, 'Task')[0].Status__c, 'Open again');
		}
	}

	@IsTest
	static void documentsShowTheirLatestFile() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Grant__c grant = GrantTestData.grant('Literacy', GrantTestData.funder('Lakeside').Id, 'Prospect');
			insert grant;
			Grant_Requirement__c letter = GrantTestData.requirement('Letter', grant.Id, Date.today());
			letter.Type__c = 'Letter of Inquiry';
			Grant_Requirement__c visit = GrantTestData.requirement('Visit', grant.Id, Date.today());
			visit.Type__c = 'Site Visit';
			insert new List<Grant_Requirement__c>{ letter, visit };
			insert as system new ContentVersion(
				Title = 'loi',
				PathOnClient = 'loi.pdf',
				VersionData = Blob.valueOf('draft'),
				FirstPublishLocationId = letter.Id
			);

			Test.startTest();
			Map<String, Object> card = GrantManagementController.getDocuments(grant.Id);
			Test.stopTest();

			List<Object> documents = (List<Object>) card.get('documents');
			Assert.areEqual(1, documents.size(), 'A site visit is not a document');
			Map<String, Object> document = (Map<String, Object>) documents[0];
			Assert.areEqual(1, document.get('fileCount'), 'Its file');
			Assert.areEqual('loi', document.get('fileTitle'), 'The latest file');
			Assert.areEqual('1', document.get('fileVersion'), 'Its version number');
		}
	}

	@IsTest
	static void theBudgetComparesLinesWithSpending() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Account funder = GrantTestData.funder('Lakeside');
			Grant__c grant = GrantTestData.grant('Literacy', funder.Id, 'Awarded');
			grant.Amount_Awarded__c = 25000;
			Grant__c other = GrantTestData.grant('Other', funder.Id, 'Awarded');
			insert new List<Grant__c>{ grant, other };
			Grant_Budget_Line__c staff = new Grant_Budget_Line__c(
				Grant__c = grant.Id,
				Name = 'Staff',
				Amount_Requested__c = 20000,
				Amount_Awarded__c = 18000
			);
			insert staff;
			insert new List<Restricted_Fund_Entry__c>{
				new Restricted_Fund_Entry__c(
					Grant__c = grant.Id,
					Type__c = 'Spent',
					Amount__c = 4000,
					Budget_Line__c = staff.Id
				),
				new Restricted_Fund_Entry__c(Grant__c = grant.Id, Type__c = 'Spent', Amount__c = 1000),
				new Restricted_Fund_Entry__c(
					Grant__c = grant.Id,
					Type__c = 'Received',
					Amount__c = 9000,
					Budget_Line__c = staff.Id
				)
			};

			Test.startTest();
			Map<String, Object> budget = GrantManagementController.getBudget(grant.Id);
			Boolean refused = false;
			try {
				insert new Restricted_Fund_Entry__c(
					Grant__c = other.Id,
					Type__c = 'Spent',
					Amount__c = 5,
					Budget_Line__c = staff.Id
				);
			} catch (DmlException e) {
				refused = true;
			}
			Test.stopTest();

			Map<String, Object> line = (Map<String, Object>) ((List<Object>) budget.get('lines'))[0];
			Assert.areEqual(4000, (Decimal) line.get('spent'), 'Only Spent entries count toward a line');
			Assert.areEqual(1000, (Decimal) budget.get('unassignedSpent'), 'Spent on no line');
			Assert.areEqual(25000, (Decimal) budget.get('amountAwarded'), 'The grant amount to compare');
			Assert.isTrue(refused, 'A line of another grant is refused');
		}
	}

	@IsTest
	static void aRenewableAwardGetsItsRenewalAndStartsTheNextCycle() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Date today = Date.today();
			Grant__c grant = GrantTestData.grant('Literacy', GrantTestData.funder('Lakeside').Id, 'Awarded');
			grant.Amount_Requested__c = 30000;
			grant.Amount_Awarded__c = 25000;
			grant.Award_Start_Date__c = today;
			grant.Award_End_Date__c = today.addDays(200);
			grant.Purpose__c = 'Tutoring';
			insert grant;
			insert new Grant_Budget_Line__c(
				Grant__c = grant.Id,
				Name = 'Staff',
				Amount_Requested__c = 20000,
				Amount_Awarded__c = 18000
			);
			Integer beforeRenewable = requirementsOf(grant.Id, 'Renewal').size();

			Test.startTest();
			update new Grant__c(Id = grant.Id, Renewable__c = true);
			Date firstDue = requirementsOf(grant.Id, 'Renewal')[0].Due_Date__c;
			update new Grant__c(Id = grant.Id, Award_End_Date__c = today.addDays(230));
			Id nextId = GrantManagementController.startRenewal(grant.Id);
			Test.stopTest();

			Assert.areEqual(0, beforeRenewable, 'Not renewable, no requirement');
			Assert.areEqual(today.addDays(110), firstDue, 'Ninety days before the end');
			List<Grant_Requirement__c> renewals = requirementsOf(grant.Id, 'Renewal');
			Assert.areEqual(1, renewals.size(), 'One, moved rather than added');
			Assert.areEqual(today.addDays(140), renewals[0].Due_Date__c, 'Moved with the end date');
			Assert.areEqual('Done', renewals[0].Status__c, 'Done once renewed');
			Grant__c next = [
				SELECT
					Stage__c,
					Renewal_Of__c,
					Renewable__c,
					Amount_Requested__c,
					Purpose__c,
					(SELECT Amount_Requested__c FROM Budget_Lines__r)
				FROM Grant__c
				WHERE Id = :nextId
				WITH SYSTEM_MODE
			];
			Assert.areEqual('Prospect', next.Stage__c, 'Starts at Prospect');
			Assert.areEqual(grant.Id, next.Renewal_Of__c, 'Linked to the award');
			Assert.areEqual(25000, next.Amount_Requested__c, 'The award is the new request');
			Assert.areEqual('Tutoring', next.Purpose__c, 'Copied');
			Assert.areEqual(18000, next.Budget_Lines__r[0].Amount_Requested__c, 'Lines ask the awarded amounts');
			try {
				GrantManagementService.startRenewal(grant.Id);
				Assert.fail('A second renewal is refused');
			} catch (GrantService.GrantException expected) {
				Assert.isNotNull(expected.getMessage(), 'Told why');
			}
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Grant__c WHERE Renewal_Of__c = :grant.Id WITH SYSTEM_MODE],
				'Still one renewal'
			);
			Map<String, Object> history = GrantManagementController.getRenewals(nextId);
			Assert.areEqual(2, ((List<Object>) history.get('chain')).size(), 'Both years');
			Assert.isFalse((Boolean) GrantManagementController.getRenewals(grant.Id).get('canStart'), 'Renewed once');
		}
	}

	@IsTest
	static void aReaderChangesNothing() {
		Grant__c grant;
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			grant = GrantTestData.grant('Literacy', GrantTestData.funder('Lakeside').Id, 'Awarded');
			insert grant;
		}
		System.runAs(reader()) {
			Test.startTest();
			Map<String, Object> checklist = GrantManagementController.getChecklist(grant.Id);
			Boolean refused = false;
			try {
				GrantManagementController.startRenewal(grant.Id);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();
			Assert.isFalse((Boolean) checklist.get('canEdit'), 'Cannot tick');
			Assert.isFalse((Boolean) GrantManagementController.getRenewals(grant.Id).get('canStart'), 'Not offered');
			Assert.isTrue(refused, 'Start Renewal is refused');
			Assert.areEqual(0, GrantManagementController.addChecklistTasks(grant.Id), 'Adds nothing');
		}
	}

	/**
	 * A person who may create requirements but cannot edit the grant adds no checklist tasks:
	 * the tasks are written in system mode, so the grant's own edit access is checked first.
	 */
	@IsTest
	static void checklistTasksNeedEditAccessToTheGrant() {
		User admin = TestUsers.adminWith(GrantTestData.ADMIN);
		Grant__c grant;
		System.runAs(admin) {
			grant = GrantTestData.grant('Literacy', GrantTestData.funder('Lakeside').Id, GrantService.STAGE_PROSPECT);
			insert grant;
			// Added after the grant, so the stage automation has not already made its task.
			insert new Grant_Checklist_Item__c(
				Name = 'Call the program officer',
				Stage__c = GrantService.STAGE_PROSPECT
			);
		}
		User narrow = TestUsers.standardUserWith(
			'Gmnarrow',
			new List<String>{ 'BarnCRM_Read_Only', 'Funders_Read_Only' }
		);
		System.runAs(TestUsers.setupRunner()) {
			PermissionSet entry = new PermissionSet(Name = 'Gm_Requirement_Entry', Label = 'Gm Requirement Entry');
			insert as system entry;
			// Read on the master is a dependency of any access to its detail object.
			insert as system new ObjectPermissions(
				ParentId = entry.Id,
				SobjectType = String.valueOf(Grant__c.SObjectType),
				PermissionsRead = true
			);
			insert as system new ObjectPermissions(
				ParentId = entry.Id,
				SobjectType = String.valueOf(Grant_Requirement__c.SObjectType),
				PermissionsRead = true,
				PermissionsCreate = true
			);
			insert as system new PermissionSetAssignment(AssigneeId = narrow.Id, PermissionSetId = entry.Id);
		}

		Test.startTest();
		Integer narrowAdded;
		System.runAs(narrow) {
			Assert.isTrue(Schema.SObjectType.Grant_Requirement__c.isCreateable(), 'May create requirements');
			narrowAdded = GrantManagementController.addChecklistTasks(grant.Id);
		}
		Integer adminAdded;
		System.runAs(admin) {
			adminAdded = GrantManagementController.addChecklistTasks(grant.Id);
		}
		Test.stopTest();

		Assert.areEqual(0, narrowAdded, 'No edit access to the grant: nothing added');
		Assert.areEqual(1, adminAdded, 'Someone who can edit the grant adds the missing task');
		Assert.areEqual(1, requirementsOf(grant.Id, 'Task').size(), 'Only the editor\'s task was written');
	}

	/**
	 * A person who may create grants but cannot edit this one starts its renewal, and its Renewal
	 * requirement stays open: that requirement is closed in system mode, so the grant's own edit
	 * access is checked first (plan P2).
	 */
	@IsTest
	static void aRenewalBySomeoneWhoCannotEditTheGrantLeavesItsRequirementOpen() {
		User renewer = TestUsers.standardUserWith(
			'Gmrenewer',
			new List<String>{ 'BarnCRM_Read_Only', 'Funders_Read_Only' }
		);
		Grant__c grant;
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			Account funder = GrantTestData.funder('Lakeside');
			grant = GrantTestData.grant('Literacy', funder.Id, 'Awarded');
			grant.Amount_Awarded__c = 25000;
			grant.Award_Start_Date__c = Date.today();
			grant.Award_End_Date__c = Date.today().addDays(200);
			grant.Renewable__c = true;
			insert grant;
			// The renewal names the funder, which a private Account default would hide.
			update new Account(Id = funder.Id, OwnerId = renewer.Id);
		}
		System.runAs(TestUsers.setupRunner()) {
			PermissionSet entry = new PermissionSet(Name = 'Gm_Grant_Create', Label = 'Gm Grant Create');
			insert as system entry;
			String objectName = String.valueOf(Grant__c.SObjectType);
			insert as system new ObjectPermissions(
				ParentId = entry.Id,
				SobjectType = objectName,
				PermissionsRead = true,
				PermissionsCreate = true
			);
			List<FieldPermissions> fields = new List<FieldPermissions>();
			for (Schema.SObjectField field : Schema.SObjectType.Grant__c.fields.getMap().values()) {
				Schema.DescribeFieldResult described = field.getDescribe();
				// Not isCreateable(): it reports the setup user's own access, which in a package
				// build org covers none of the package's fields.
				if (described.isPermissionable() && !described.isCalculated() && !described.isAutoNumber()) {
					fields.add(
						new FieldPermissions(
							ParentId = entry.Id,
							SobjectType = objectName,
							// Inside the package getName() drops the namespace a grant needs.
							Field = objectName +
								'.' +
								(described.isCustom()
									? NamespaceUtil.qualify(described.getLocalName())
									: described.getName()),
							PermissionsRead = true,
							PermissionsEdit = true
						)
					);
				}
			}
			// Lenient: an org's own field on the grant may not take a grant named this way.
			Database.insert(fields, false, AccessLevel.SYSTEM_MODE);
			insert as system new PermissionSetAssignment(AssigneeId = renewer.Id, PermissionSetId = entry.Id);
		}

		Test.startTest();
		Id nextId;
		System.runAs(renewer) {
			Assert.isFalse(Schema.SObjectType.Grant__c.isUpdateable(), 'May create grants, not edit them');
			nextId = GrantManagementController.startRenewal(grant.Id);
		}
		Test.stopTest();

		Assert.isNotNull(nextId, 'The renewal is still started');
		List<Grant_Requirement__c> renewals = requirementsOf(grant.Id, 'Renewal');
		Assert.areEqual(1, renewals.size(), 'The award has its renewal requirement');
		Assert.areNotEqual('Done', renewals[0].Status__c, 'Left open: the renewer cannot edit the grant');
	}

	@IsTest
	static void bothAutomationsHaveSwitchRows() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			List<Automation_Registry__mdt> rows = [
				SELECT Handler_Class__c, Always_Runs__c
				FROM Automation_Registry__mdt
				WHERE Handler_Class__c IN ('GrantChecklistHandler', 'GrantRenewalHandler')
				WITH SYSTEM_MODE
			];
			Assert.areEqual(2, rows.size(), 'Two rows');
			for (Automation_Registry__mdt row : rows) {
				Assert.isFalse(row.Always_Runs__c, 'Switchable');
			}
		}
	}
}
