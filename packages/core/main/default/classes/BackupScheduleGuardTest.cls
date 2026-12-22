/**
 * Only a person with Manage BarnCRM Settings schedules a Backup Set or changes a scheduled one,
 * whichever way the saved query is written; everything else a Record Finder user does with
 * their own queries still works.
 */
@IsTest(testFor='ApexClass:BackupScheduleGuard, ApexTrigger:SavedQueryTrigger')
private class BackupScheduleGuardTest {
	private static final String STAFF = 'BackupGuardStaff';
	private static final String PLAIN = '{"version":1,"object":"Affiliation__c","fields":["Role__c"]}';
	/** The same query with one more field, so a run of it would copy more. */
	private static final String WIDER = '{"version":1,"object":"Affiliation__c","fields":["Role__c","Contact__c"]}';

	@TestSetup
	static void createTestUsers() {
		TestUsers.admin();
		TestUsers.minimumAccessUserWith(
			STAFF,
			new List<String>{ 'BarnCRM_Read_Only', 'BarnCRM_Record_Finder_And_Export' }
		);
	}

	private static User staff() {
		return TestUsers.fromSetup(STAFF);
	}

	/** The document as a Backup Set that runs every night. */
	private static String nightly(String queryJson) {
		return queryJson.removeEnd('}') + ',"backup":{"version":1,"schedule":{"frequency":"daily"}}}';
	}

	private static Saved_Query__c query(String queryJson) {
		return new Saved_Query__c(Name = 'Guarded', Object_Name__c = 'Affiliation__c', Query_JSON__c = queryJson);
	}

	/** A nightly set of the staff user's own, as an admin would leave it to them. */
	private static Id nightlySetOf(User owner) {
		Saved_Query__c query = query(nightly(PLAIN));
		query.OwnerId = owner.Id;
		System.runAs(TestUsers.admin()) {
			insert query;
		}
		return query.Id;
	}

	private static String insertRefusal(String queryJson) {
		return refusalOf(Database.insert(query(queryJson), false, AccessLevel.USER_MODE));
	}

	private static String updateRefusal(Id queryId, String queryJson) {
		return refusalOf(
			Database.update(new Saved_Query__c(Id = queryId, Query_JSON__c = queryJson), false, AccessLevel.USER_MODE)
		);
	}

	private static String refusalOf(Database.SaveResult result) {
		return result.isSuccess() ? null : result.getErrors()[0].getMessage();
	}

	private static String refused() {
		return BarnHelp.text('Core', 'Core_Find_ErrorScheduledSet');
	}

	@IsTest
	static void aRecordFinderUserCannotScheduleASetByWritingTheRecord() {
		System.runAs(staff()) {
			Saved_Query__c own = query(PLAIN);
			insert as user own;

			Test.startTest();
			String onInsert = insertRefusal(nightly(PLAIN));
			String onUpdate = updateRefusal(own.Id, nightly(PLAIN));
			Test.stopTest();

			Assert.areEqual(refused(), onInsert, 'A new scheduled set');
			Assert.areEqual(refused(), onUpdate, 'A schedule added to their own query');
			Assert.areEqual(PLAIN, [SELECT Query_JSON__c FROM Saved_Query__c WHERE Id = :own.Id].Query_JSON__c);
		}
	}

	@IsTest
	static void aRecordFinderUserCannotChangeWhatAScheduledSetIncludes() {
		User staff = staff();
		Id queryId = nightlySetOf(staff);
		System.runAs(staff) {
			Test.startTest();
			String widened = updateRefusal(queryId, nightly(WIDER));
			String renamed = refusalOf(
				Database.update(new Saved_Query__c(Id = queryId, Name = 'Renamed'), false, AccessLevel.USER_MODE)
			);
			String archiveRule = updateRefusal(
				queryId,
				nightly(PLAIN).removeEnd('}') + ',"archive":{"version":1,"frequency":"off"}}'
			);
			String turnedOff = updateRefusal(queryId, PLAIN);
			Test.stopTest();

			Assert.areEqual(refused(), widened, 'The query under the schedule');
			Assert.isNull(renamed, 'Its name is theirs: ' + renamed);
			Assert.isNull(archiveRule, 'An archive rule has its own permission: ' + archiveRule);
			Assert.isNull(turnedOff, 'Anyone may stop their own set: ' + turnedOff);
		}
	}

	@IsTest
	static void aScheduledSetStaysInTheRecycleBinForThem() {
		User staff = staff();
		Id queryId = nightlySetOf(staff);
		System.runAs(staff) {
			delete as user new Saved_Query__c(Id = queryId);

			Test.startTest();
			Database.UndeleteResult result = Database.undelete(queryId, false);
			Test.stopTest();

			Assert.isFalse(result.isSuccess(), 'It would run again tonight');
			Assert.areEqual(refused(), result.getErrors()[0].getMessage());
		}
	}

	@IsTest
	static void recordFinderSaysWhyAScheduledSetWasNotSaved() {
		User staff = staff();
		Id queryId = nightlySetOf(staff);
		System.runAs(staff) {
			Test.startTest();
			String message;
			try {
				FindController.saveQuery(queryId, 'Guarded', WIDER, false);
			} catch (AuraHandledException caught) {
				message = caught.getMessage();
			}
			FindController.FindPage copied = FindController.saveQuery(null, 'My copy', WIDER, false);
			Test.stopTest();

			Assert.areEqual(refused(), message, 'Not a general error');
			Assert.isNotNull(copied.savedId, 'Save as keeps a copy without the schedule');
		}
	}

	@IsTest
	static void anAdminSchedulesAndChangesSets() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Saved_Query__c scheduled = query(nightly(PLAIN));
			String onInsert = refusalOf(Database.insert(scheduled, false, AccessLevel.USER_MODE));
			String onUpdate = updateRefusal(scheduled.Id, nightly(WIDER));
			Test.stopTest();

			Assert.isNull(onInsert, 'Scheduled: ' + onInsert);
			Assert.isNull(onUpdate, 'And changed: ' + onUpdate);
		}
	}
}
