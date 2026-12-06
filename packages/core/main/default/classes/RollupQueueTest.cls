/**
 * The Rollup Queue and its processor (rollup proposal slice S6).
 * Core holds no giving objects, so the totals here roll organizations up to their parent account
 * (`ParentId`), which runs the same engine the giving totals do.
 */
@IsTest(testFor='ApexClass:RollupQueue')
private class RollupQueueTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Rollup_Builder_Admin');
	}

	private static Id organizationType() {
		return AccountKindsTestData.organizationRecordTypeId();
	}

	/** Counts each organization's child organizations into its Number of Employees. */
	private static void insertChildCount() {
		insert new Rollup_Definition__c(
			Name = 'Child organizations',
			Definition_Key__c = 'Test_Child_Count',
			Source_Object__c = 'Account',
			Relationship_Path__c = 'ParentId',
			Aggregate__c = 'COUNT',
			Target_Object__c = 'Account',
			Target_Field__c = 'NumberOfEmployees',
			Mode__c = RollupService.MODE_BOTH,
			Fiscal_Year_Aware__c = false,
			Active__c = true
		);
	}

	/** Parents, each with one child organization. Returns the parents' ids. */
	private static Set<Id> parentsWithOneChild(Integer count) {
		List<Account> parents = new List<Account>();
		for (Integer i = 0; i < count; i++) {
			parents.add(
				TestDataFactory.organization(new Account(Name = 'Parent ' + i, RecordTypeId = organizationType()))
			);
		}
		insert parents;
		List<Account> children = new List<Account>();
		for (Account parent : parents) {
			children.add(
				TestDataFactory.organization(
					new Account(Name = parent.Name + ' child', RecordTypeId = organizationType(), ParentId = parent.Id)
				)
			);
		}
		insert children;
		return new Map<Id, Account>(parents).keySet();
	}

	/** Ids of the Account key prefix that name no record, for entries that are only text. */
	private static Set<Id> fakeAccountIds(Integer count) {
		Set<Id> ids = new Set<Id>();
		for (Integer i = 1; i <= count; i++) {
			ids.add(Id.valueOf('001' + String.valueOf(i).leftPad(12, '0')));
		}
		return ids;
	}

	private static List<Rollup_Queue__c> entries() {
		return [
			SELECT
				Target_Object__c,
				Record_Ids__c,
				Record_Count__c,
				Status__c,
				Attempts__c,
				Next_Attempt__c,
				Last_Error__c
			FROM Rollup_Queue__c
			WITH SYSTEM_MODE
			ORDER BY Record_Count__c DESC
		];
	}

	@IsTest
	static void aBulkChangeIsQueuedInEntriesOfTwoHundredWithOneProcessor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(450) });
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(10) });
			Integer processors = [
				SELECT COUNT()
				FROM AsyncApexJob
				WHERE ApexClass.Name = 'RollupQueue'
			];
			List<Rollup_Queue__c> queued = entries();

			Assert.areEqual(4, queued.size(), '450 records make three entries, and 10 a fourth');
			Assert.areEqual(200, queued[0].Record_Count__c, 'At most 200 records per entry');
			Assert.areEqual(200, queued[0].Record_Ids__c.split(',').size(), 'Counted as held');
			Decimal waiting = 0;
			for (Rollup_Queue__c entry : queued) {
				waiting += entry.Record_Count__c;
				Assert.areEqual(RollupQueue.STATUS_PENDING, entry.Status__c, 'Waiting');
				Assert.areEqual(0, entry.Attempts__c, 'Not tried yet');
				Assert.isNull(entry.Next_Attempt__c, 'Due now');
				Assert.areEqual('Account', entry.Target_Object__c, 'Named, not referenced');
			}
			Assert.areEqual(460, waiting, 'Records waiting is a sum');
			Assert.areEqual(1, processors, 'One processor per transaction, however many entries');
			Test.stopTest();

			// One run recalculates one slice of 200. The 10 are among the first 200, so
			// their entry merges into the first slice; the two entries that do not fit wait for
			// the next run, which a test cannot run.
			List<Rollup_Queue__c> left = entries();
			Assert.areEqual(2, left.size(), 'Records with no totals to write are finished and their entries deleted');
			Decimal stillWaiting = 0;
			for (Rollup_Queue__c entry : left) {
				stillWaiting += entry.Record_Count__c;
				Assert.areEqual(RollupQueue.STATUS_PENDING, entry.Status__c, 'Still pending');
			}
			Assert.areEqual(250, stillWaiting, 'The records past the first slice wait');
			Assert.areEqual(0, RollupQueue.lastChainDelay, 'The next run is asked for now');
		}
	}

	@IsTest
	static void aFinishedEntryIsDeletedForGood() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			insertChildCount();
			Set<Id> parents = parentsWithOneChild(5);

			Test.startTest();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => parents });
			// The processor runs as its own transaction would, with no insert of its own.
			RollupQueue.newTransactionForTest();
			Test.stopTest();

			Assert.areEqual(
				5,
				[SELECT COUNT() FROM Account WHERE Id IN :parents AND NumberOfEmployees = 1],
				'The run recalculated them'
			);
			Assert.isTrue(entries().isEmpty(), 'And finished every entry');
			Assert.isTrue(RollupQueue.emptiedForTest >= 1, 'Every finished entry is emptied from the bin');
		}
	}

	@IsTest
	static void anEntryARunThatStoppedEmptiedIsDeletedForGood() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<Rollup_Queue__c> held = new List<Rollup_Queue__c>{
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = String.join(new List<Id>(fakeAccountIds(2)), ','),
					Record_Count__c = 2,
					Attempts__c = 0
				)
			};
			insert as system held;

			Test.startTest();
			RollupQueue.stopped(held, new Set<Id>(), 'Apex CPU time limit exceeded');
			Test.stopTest();

			List<Rollup_Queue__c> left = entries();
			Assert.areEqual(1, left.size(), 'Its records are queued again');
			Assert.areNotEqual(held[0].Id, left[0].Id, 'In a new entry, charged an attempt');
			Assert.areEqual(1, RollupQueue.emptiedForTest, 'The emptied entry is emptied from the bin');
		}
	}

	@IsTest
	static void theProcessorRecalculatesASliceAndLeavesTheRestPending() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			insertChildCount();
			Set<Id> parents = parentsWithOneChild(250);

			Test.startTest();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => parents });
			Test.stopTest();

			Integer counted = [
				SELECT COUNT()
				FROM Account
				WHERE Id IN :parents AND NumberOfEmployees = 1
			];
			Assert.areEqual(200, counted, 'One run recalculates one slice of 200');
			List<Rollup_Queue__c> left = entries();
			Assert.areEqual(1, left.size(), 'The entry that did not fit waits for the next run');
			Assert.areEqual(50, left[0].Record_Count__c, 'Holding the other 50');
			Assert.areEqual(RollupQueue.STATUS_PENDING, left[0].Status__c, 'Still pending');
		}
	}

	@IsTest
	static void entriesForTheSameRecordsAreMergedWithinTheSlice() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<Id> ids = new List<Id>(fakeAccountIds(6));
			List<Rollup_Queue__c> due = new List<Rollup_Queue__c>{
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = ids[0] + ',' + ids[1] + ',' + ids[2],
					Attempts__c = 0
				),
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = ids[1] + ',' + ids[2] + ',' + ids[3],
					Attempts__c = 0
				),
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = ids[4] + ',' + ids[5],
					Attempts__c = 0
				)
			};

			RollupQueue.Slice slice = RollupQueue.take(due, 4);

			Assert.areEqual(4, slice.idsByTarget.get('Account').size(), 'Two entries, four records');
			Assert.areEqual(2, slice.finished.size(), 'Both merged entries are finished');
			Assert.areEqual(0, slice.attemptsByTarget.get('Account'), 'None tried yet');
			Assert.isTrue(slice.remainders.isEmpty(), 'Nothing split');

			RollupQueue.Slice halved = RollupQueue.take(due, 2);
			Assert.areEqual(2, halved.idsByTarget.get('Account').size(), 'Only the slice is taken');
			Assert.areEqual(1, halved.remainders.size(), 'The first entry is split');
			Assert.areEqual(1, halved.remainders[0].Record_Count__c, 'One record left over');
			Assert.areEqual(String.valueOf(ids[2]), halved.remainders[0].Record_Ids__c, 'The last');
		}
	}

	/** Merged entries run the definitions any of them names; one naming none runs them all. */
	@IsTest
	static void mergedEntriesCarryTheUnionOfTheirDefinitions() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<Id> ids = new List<Id>(fakeAccountIds(3));
			Id gifts = Id.valueOf(
				Rollup_Definition__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() +
				'000000000001'
			);
			Id softCredits = Id.valueOf(
				Rollup_Definition__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() +
				'000000000002'
			);
			List<Rollup_Queue__c> named = new List<Rollup_Queue__c>{
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = ids[0],
					Definition_Ids__c = String.valueOf(gifts),
					Attempts__c = 0
				),
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = ids[1],
					Definition_Ids__c = gifts + ',' + softCredits,
					Attempts__c = 0
				)
			};

			RollupQueue.Slice slice = RollupQueue.take(named, 200);
			Assert.areEqual(
				new Set<Id>{ gifts, softCredits },
				slice.definitionIdsFor('Account'),
				'The union of what the entries name'
			);

			named.add(new Rollup_Queue__c(Target_Object__c = 'Account', Record_Ids__c = ids[2], Attempts__c = 0));
			Assert.isNull(
				RollupQueue.take(named, 200).definitionIdsFor('Account'),
				'An entry naming none runs every definition'
			);
		}
	}

	@IsTest
	static void anEntryNamesTheDefinitionsThatQueuedIt() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Id gifts = Id.valueOf(
				Rollup_Definition__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() +
				'000000000001'
			);

			Test.startTest();
			RollupQueue.add(
				new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(250) },
				new Map<String, Set<Id>>{ 'Account' => new Set<Id>{ gifts } }
			);
			RollupQueue.retryLater(
				'Account',
				new Map<Id, String>{ new List<Id>(fakeAccountIds(1))[0] => 'Record locked.' },
				0,
				new Set<Id>{ gifts }
			);
			List<Rollup_Queue__c> queued = [SELECT Definition_Ids__c FROM Rollup_Queue__c];
			Test.stopTest();

			Assert.areEqual(3, queued.size(), 'Two entries for 250 records, one retry');
			for (Rollup_Queue__c entry : queued) {
				Assert.areEqual(String.valueOf(gifts), entry.Definition_Ids__c, 'Each split');
			}
		}
	}

	@IsTest
	static void aRecordThatCannotBeSavedIsTriedLaterThenFails() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Id locked = new List<Id>(fakeAccountIds(1))[0];

			Test.startTest();
			RollupQueue.retryLater('Account', new Map<Id, String>{ locked => 'Record locked.' }, 0);
			RollupQueue.retryLater('Account', new Map<Id, String>{ locked => 'Record locked.' }, 4);
			Test.stopTest();

			Rollup_Queue__c again;
			Rollup_Queue__c failed;
			for (Rollup_Queue__c entry : entries()) {
				if (entry.Attempts__c == 1) {
					again = entry;
				} else {
					failed = entry;
				}
			}
			Assert.isNotNull(again, 'The first failure is queued again');
			Assert.areEqual(RollupQueue.STATUS_PENDING, again.Status__c, 'To be tried again');
			Assert.isTrue(again.Next_Attempt__c > Datetime.now(), 'Later, not straight away');
			Assert.isTrue(again.Last_Error__c.contains('Record locked.'), 'Saying why');
			Assert.areEqual(5, failed.Attempts__c, 'The fifth attempt');
			Assert.areEqual(RollupQueue.STATUS_FAILED, failed.Status__c, 'Waits for Retry');
		}
	}

	@IsTest
	static void aRunThatStopsChargesItsEntriesAnAttempt() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<Rollup_Queue__c> held = new List<Rollup_Queue__c>{
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = String.join(new List<Id>(fakeAccountIds(2)), ','),
					Record_Count__c = 2,
					Attempts__c = 0
				),
				new Rollup_Queue__c(
					Target_Object__c = 'Account',
					Record_Ids__c = String.join(new List<Id>(fakeAccountIds(1)), ','),
					Record_Count__c = 1,
					Attempts__c = 4
				)
			};
			insert as system held;

			Test.startTest();
			RollupQueue.charge(held, 'Apex CPU time limit exceeded');
			Test.stopTest();

			List<Rollup_Queue__c> charged = entries();
			Assert.areEqual(1, charged[0].Attempts__c, 'One attempt charged');
			Assert.areEqual(RollupQueue.STATUS_PENDING, charged[0].Status__c, 'Tried again later');
			Assert.isTrue(charged[0].Next_Attempt__c > Datetime.now(), 'After a pause');
			Assert.isTrue(charged[0].Last_Error__c.contains('Apex CPU time limit exceeded'), 'With the reason');
			Assert.areEqual(RollupQueue.STATUS_FAILED, charged[1].Status__c, 'Fifth attempt: Failed');
		}
	}

	@IsTest
	static void theDelayDoublesWithEachAttempt() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Datetime now = Datetime.now();
			Assert.isTrue(RollupQueue.nextAttempt(1) >= now.addMinutes(2), 'Two minutes first');
			Assert.isTrue(RollupQueue.nextAttempt(2) >= now.addMinutes(4), 'Then four');
			Assert.isTrue(RollupQueue.nextAttempt(4) >= now.addMinutes(16), 'Then sixteen');
			Assert.isTrue(RollupQueue.nextAttempt(9) < now.addMinutes(17), 'Never longer than the last');
		}
	}

	@IsTest
	static void anEntryIdThatIsNotAnIdIsDropped() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<Id> ids = RollupQueue.idsOf(new Rollup_Queue__c(Record_Ids__c = '001000000000001, nonsense'));
			Assert.areEqual(1, ids.size(), 'Only the identifier is kept');
		}
	}

	private static Integer processorsQueued() {
		return [SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'RollupQueue'];
	}

	@IsTest
	static void insideAQueueableTheEngineLeavesTheChainedJobFree() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			insertChildCount();
			Set<Id> parents = parentsWithOneChild(200);
			Test.startTest();
			RollupQueue.queueableForTest = true;
			// A bulk change saved inside a Queueable queues its 200 parents.
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => parents });

			Assert.areEqual(
				0,
				Limits.getQueueableJobs(),
				'The one job a Queueable may queue is left for its own next step'
			);
			Assert.areEqual(0, processorsQueued(), 'No processor is started from a Queueable');
			Decimal waiting = 0;
			for (Rollup_Queue__c entry : entries()) {
				waiting += entry.Record_Count__c;
				Assert.areEqual(RollupQueue.STATUS_PENDING, entry.Status__c, 'Waiting');
			}
			Assert.areEqual(200, waiting, 'Every parent waits in the queue');

			// The chain ends and starts the processor itself.
			RollupService.startQueuedRecalculation();
			Assert.areEqual(1, processorsQueued(), 'The end of the chain starts one processor');
			RollupService.startQueuedRecalculation();
			Assert.areEqual(1, processorsQueued(), 'Asking again starts no second one');
			Test.stopTest();

			Assert.areEqual(
				200,
				[SELECT COUNT() FROM Account WHERE Id IN :parents AND NumberOfEmployees = 1],
				'The processor the chain started calculated every total'
			);
			Assert.areEqual(0, entries().size(), 'Every entry is finished');
		}
	}

	@IsTest
	static void startingTheProcessorWithNothingPendingStartsNothing() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupService.startQueuedRecalculation();
			Assert.areEqual(0, processorsQueued(), 'No entries, no processor');
			Test.stopTest();
		}
	}

	@IsTest
	static void outsideAQueueableABulkChangeStillStartsTheProcessor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(10) });
			Assert.areEqual(1, processorsQueued(), 'A save outside a Queueable starts one');
			Test.stopTest();
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'No event outside a Queueable');
		}
	}

	@IsTest
	static void insideAQueueableOneReadyEventCoversEveryChange() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = true;
			// 200 changes saved in one Queueable, queued in several writes.
			Set<Id> ids = fakeAccountIds(200);
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => ids });
			for (Id oneId : fakeAccountIds(20)) {
				RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => new Set<Id>{ oneId } });
			}

			Assert.areEqual(1, RollupQueue.readyEventsPublished, 'One event per transaction');
			Assert.areEqual(0, Limits.getQueueableJobs(), 'The chained job is left free');
			Assert.areEqual(0, processorsQueued(), 'The event, not this job, starts it');
			Test.stopTest();
		}
	}

	@IsTest
	static void theReadyEventStartsTheProcessor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = true;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(10) });
			Assert.areEqual(0, processorsQueued(), 'Nothing starts inside the Queueable');

			Test.getEventBus().deliver();

			Assert.areEqual(1, processorsQueued(), 'The subscriber starts one processor');
			Test.stopTest();
		}
	}

	private static List<Error_Log__c> infoLogs() {
		return [
			SELECT Message__c
			FROM Error_Log__c
			WHERE Context__c = 'RollupQueue' AND Severity__c = :ErrorLogger.SEVERITY_INFO
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void aRunAtTheChainDepthLimitHandsOffToTheReadyEvent() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			// The run is the fifth link of its chain, the deepest a scratch org allows.
			RollupQueue.stackDepthForTest = 5;
			RollupQueue.queueableForTest = false;
			Test.startTest();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(450) });
			Test.stopTest();

			Assert.areEqual(2, entries().size(), 'Entries past the first slice still wait');
			Assert.areEqual(
				1,
				RollupQueue.readyEventsPublished,
				'The Ready event starts a fresh chain instead of a sixth link'
			);
			Assert.areEqual(0, infoLogs().size(), 'Routine: not logged');
		}
	}

	@IsTest
	static void aRunBelowTheChainDepthLimitChainsAsBefore() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			RollupQueue.stackDepthForTest = 4;
			RollupQueue.queueableForTest = false;
			Test.startTest();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(450) });
			Test.stopTest();

			Assert.areEqual(0, RollupQueue.lastChainDelay, 'The next run is asked for now');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'No hand-off below the limit');
			Assert.areEqual(0, infoLogs().size(), 'Nothing to log');
		}
	}

	/**
	 * The race the scale load hit: a save queues entries while a processor waits to start, so it
	 * queues none; the waiting one starts and finishes before the save commits. The save's Ready
	 * event, delivered after it commits, starts the processor that reads them.
	 */
	@IsTest
	static void aSaveWhileAProcessorWaitsAsksAgainAfterItCommits() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			// The save reads when a processor was last asked for, not the job list.
			RollupQueue.requestedAtForTest = Datetime.now().addMinutes(-1);
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(10) });
			Assert.areEqual(0, processorsQueued(), 'One was asked for a minute ago');
			Assert.areEqual(1, RollupQueue.readyEventsPublished, 'Asks again after commit');

			// The waiting processor ran without these entries; the subscriber is a new transaction.
			RollupQueue.newTransactionForTest();
			RollupQueue.waitingForTest = 0;
			Test.getEventBus().deliver();

			Assert.areEqual(1, processorsQueued(), 'The subscriber starts one for them');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'And asks nothing more');
			Test.stopTest();
		}
	}

	/**
	 * A save that queues entries runs no query to find a processor, only the one
	 * run-state read every transaction shares. The first one queues a processor and stamps when;
	 * the next, while the stamp is recent, leaves the exact check to the subscriber; once the
	 * stamp is old (a processor that died), a save queues one.
	 */
	@IsTest
	static void aSaveRunsNoQueryAndReadsTheStampOfTheLastProcessorAskedFor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.readStampInTests = true;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Assert.areEqual(1, processorsQueued(), 'Nothing recent, so it queues one');
			SettingsState.clearCache();
			Assert.isNotNull(SettingsState.moment(RollupQueue.REQUESTED_KEY), 'And stamps when, as run state');

			RollupQueue.newTransactionForTest();
			SettingsState.clearCache();
			Integer queriesBefore = Limits.getQueries();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Assert.areEqual(1, Limits.getQueries() - queriesBefore, 'Only the run-state read in the save');
			Assert.areEqual(1, processorsQueued(), 'Recent: it queues no second one');
			Assert.areEqual(1, RollupQueue.readyEventsPublished, 'The subscriber checks exactly');

			RollupQueue.newTransactionForTest();
			RollupQueue.requestedAtForTest = Datetime.now().addMinutes(-RollupQueue.REQUEST_FRESH_MINUTES - 1);
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Assert.areEqual(2, processorsQueued(), 'Old: the one asked for may be gone');
			Test.stopTest();
		}
	}

	@IsTest
	static void theSubscriberLeavesEntriesToAProcessorStillWaiting() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			insert as system new Rollup_Queue__c(
				Target_Object__c = 'Account',
				Record_Ids__c = String.join(new List<Id>(fakeAccountIds(1)), ','),
				Record_Count__c = 1,
				Attempts__c = 0,
				Status__c = RollupQueue.STATUS_PENDING
			);
			Test.startTest();
			RollupQueue.waitingForTest = 1;
			RollupService.startQueuedRecalculation();
			Test.stopTest();

			Assert.areEqual(0, processorsQueued(), 'The waiting one reads them');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'No event loop');
		}
	}

	@IsTest
	static void entriesQueuedAfterAnEarlierAskStillGetAProcessor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			// A background job asks first, with nothing pending, then saves records.
			RollupService.startQueuedRecalculation();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Test.stopTest();

			Assert.areEqual(0, processorsQueued(), 'Asked already this transaction');
			Assert.areEqual(1, RollupQueue.readyEventsPublished, 'So it asks after commit');
		}
	}

	/**
	 * A partial save (allOrNone false) whose records partly fail: the platform rolls the first
	 * attempt back, its entries and the processor it queued with it, puts governor limits back
	 * and runs the triggers again for the rest, with static variables kept. The retry asks for a
	 * processor again instead of believing one is queued. A test's queued job is not rolled
	 * back, so the savepoint and the seams stand in for the platform here.
	 */
	@IsTest
	static void aPartialSavesRetryAsksForAProcessorAgain() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.waitingForTest = 0;
			Savepoint beforeTheAttempt = Database.setSavepoint();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(7) });
			Database.rollback(beforeTheAttempt);
			RollupQueue.dmlStatementsForTest = 0;
			Integer queuedBeforeTheRetry = processorsQueued();

			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });

			Assert.areEqual(1, entries().size(), 'Only the retry\'s entry is left');
			Assert.areEqual(
				queuedBeforeTheRetry + 1,
				processorsQueued(),
				'The retry queued a processor for its entries'
			);
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(3) });
			Assert.areEqual(
				queuedBeforeTheRetry + 1,
				processorsQueued(),
				'And only one: a later save in the same transaction asks nothing more'
			);
			Test.stopTest();
		}
	}

	/**
	 * A processor queued by an earlier save of the same transaction survives a later partial
	 * save's rollback, so the retry finds it still asked for and asks for nothing more.
	 */
	@IsTest
	static void aPartialSavesRetryKeepsAProcessorQueuedBeforeIt() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.waitingForTest = 0;
			// An all-or-none save first: it queues the processor, and the count moves on.
			RollupQueue.dmlStatementsForTest = 1;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(3) });
			Assert.areEqual(1, processorsQueued(), 'The first save queued the processor');

			// Then a partial save: its attempt is rolled back, and the retry starts from the
			// count the attempt started from.
			RollupQueue.dmlStatementsForTest = 5;
			Savepoint beforeTheAttempt = Database.setSavepoint();
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(7) });
			Database.rollback(beforeTheAttempt);
			RollupQueue.dmlStatementsForTest = 4;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });

			Assert.areEqual(2, entries().size(), 'The first save\'s entry and the retry\'s');
			Assert.areEqual(1, processorsQueued(), 'The processor queued first still serves both');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'Nothing more is asked for');
			Test.stopTest();
		}
	}

	/**
	 * A count lower than the last insert left with that entry still there is a test's
	 * startTest or stopTest, not a rollback: what was asked for stands.
	 */
	@IsTest
	static void aLowerCountWithTheEntryStillThereChangesNothing() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.waitingForTest = 0;
			RollupQueue.dmlStatementsForTest = 5;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(3) });
			RollupQueue.dmlStatementsForTest = 0;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });

			Assert.areEqual(2, entries().size(), 'Both entries stand');
			Assert.areEqual(1, processorsQueued(), 'One processor for both');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'Nothing more is asked for');
			Test.stopTest();
		}
	}

	@IsTest
	static void aSaveSeeingOnlyARunningProcessorQueuesItsOwn() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			// A processor already running is not waiting: it may have read the queue already.
			RollupQueue.waitingForTest = 0;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Assert.areEqual(1, processorsQueued(), 'Queues its own');
			Assert.areEqual(0, RollupQueue.readyEventsPublished, 'No event needed');
			Test.stopTest();
		}
	}

	@IsTest
	static void aSaveWithNoQueueableJobLeftAsksAfterItCommits() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			RollupQueue.queueableForTest = false;
			RollupQueue.noQueueableJobsLeftForTest = true;
			RollupQueue.add(new Map<String, Set<Id>>{ 'Account' => fakeAccountIds(5) });
			Assert.areEqual(0, processorsQueued(), 'None it could queue');
			Assert.areEqual(1, RollupQueue.readyEventsPublished, 'The subscriber starts one');
			Test.stopTest();
		}
	}

	private static Rollup_Queue__c pendingEntry() {
		Rollup_Queue__c entry = new Rollup_Queue__c(
			Target_Object__c = 'Account',
			Record_Ids__c = String.join(new List<Id>(fakeAccountIds(3)), ','),
			Record_Count__c = 3,
			Attempts__c = 0,
			Status__c = RollupQueue.STATUS_PENDING
		);
		// The queue is written by the system, never by a person: an admin only reads it.
		insert as system entry;
		return entry;
	}

	/**
	 * Perf review P-01: the subscriber that finds a processor running and none waiting queues a
	 * successor a minute later, never a second processor at once.
	 */
	@IsTest
	static void theSubscriberSeeingARunningProcessorQueuesASuccessorForLater() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			pendingEntry();
			Test.startTest();
			RollupQueue.waitingForTest = 0;
			RollupQueue.runningForTest = 1;
			RollupService.startQueuedRecalculation();
			Assert.areEqual(1, processorsQueued(), 'One successor');
			Assert.areEqual(RollupQueue.BUSY_DELAY_MINUTES, RollupQueue.lastProcessorDelay, 'Starting after a minute');

			RollupQueue.newTransactionForTest();
			RollupQueue.runningForTest = 0;
			RollupService.startQueuedRecalculation();
			Assert.areEqual(0, RollupQueue.lastProcessorDelay, 'With none running, one starts now');
			Test.stopTest();
		}
	}

	/** Perf review P-01: a run takes the processor's run lock, creating its row when missing. */
	@IsTest
	static void aRunTakesTheProcessorRunLock() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			Test.startTest();
			Assert.isTrue(RollupQueue.lockRuns(), 'Nothing else holds it');
			Test.stopTest();
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM BarnCRM_State__c
					WHERE Kind__c = 'State' AND Name = :RollupQueue.PROCESSOR_LOCK_KEY
				],
				'Its run-state row exists'
			);
		}
	}

	/**
	 * Perf review P-01: a run that cannot take the lock, with another processor waiting to start,
	 * leaves the entries to it: nothing charged, nothing more queued.
	 */
	@IsTest
	static void aBusyRunLeavesTheEntriesToAProcessorWaiting() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			pendingEntry();
			Test.startTest();
			RollupQueue.busyLockForTest = true;
			RollupQueue.waitingForTest = 1;
			new RollupQueue().execute(null);
			Test.stopTest();

			List<Rollup_Queue__c> left = entries();
			Assert.areEqual(1, left.size(), 'The entry is still there');
			Assert.areEqual(0, left[0].Attempts__c, 'Not charged');
			Assert.areEqual(RollupQueue.STATUS_PENDING, left[0].Status__c, 'Still pending');
			Assert.isNull(RollupQueue.lastChainDelay, 'The waiting one reads it');
		}
	}

	/**
	 * Perf review P-01: a busy run with no processor waiting, only the one holding the lock,
	 * queues one successor so nothing committed after that run looked is stranded.
	 */
	@IsTest
	static void aBusyRunWithNoneWaitingQueuesOneSuccessor() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			pendingEntry();
			Test.startTest();
			RollupQueue.busyLockForTest = true;
			RollupQueue.waitingForTest = 0;
			RollupQueue.runningForTest = 1;
			new RollupQueue().execute(null);
			Test.stopTest();

			List<Rollup_Queue__c> left = entries();
			Assert.areEqual(0, left[0].Attempts__c, 'Not charged');
			Assert.areEqual(RollupQueue.BUSY_DELAY_MINUTES, RollupQueue.lastChainDelay, 'A successor a minute later');
		}
	}

	/** Perf review P-02: the run summary names the platform's first distinct reasons. */
	@IsTest
	static void theRunSummaryNamesThePlatformsReasons() {
		// runs-as: deploying user (pure text formatting, reads no record and no permission)
		RollupQueue.Reasons reasons = new RollupQueue.Reasons();
		reasons.addAll(
			new List<String>{
				'unable to obtain exclusive access to this record or 1 records: 001000000000001AAA',
				'unable to obtain exclusive access to this record or 1 records: 001000000000002AAA',
				'Amount must be positive.',
				'Close date is required.',
				'A fourth reason.'
			}
		);
		Assert.areEqual(RollupQueue.MAX_REASONS, reasons.shown.size(), 'Capped, a row lock counted once');
		String summary = RollupQueue.runSummary(4, reasons);
		Assert.isTrue(summary.startsWith('4 records\' totals'), 'The count first: ' + summary);
		Assert.isTrue(summary.contains('unable to obtain exclusive access'), 'The lock reason');
		Assert.isTrue(summary.contains('Amount must be positive.'), 'The validation reason');
		Assert.isFalse(summary.contains('A fourth reason.'), 'At most three');
	}
}
