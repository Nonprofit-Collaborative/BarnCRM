/**
 * The year end run: one statement per donor, resumable, and reconciled when it closes.
 */
@IsTest(testFor='ApexClass:ReceiptStatementBatch')
private class ReceiptStatementBatchTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Giving_Admin');
	}

	private static final Integer YEAR = 2026;

	/**
	 * A run issues one statement per donor, whatever the number of gifts, and the run record says
	 * what it did.
	 */
	@IsTest
	static void aRunIssuesOneStatementPerDonorAndRecordsWhatItDid() {
		System.runAs(TestUsers.adminWith('Giving_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.setUpReceipting();
				Contact reyes = GivingTestDataFactory.insertHouseholdContact('The Reyes Family', 'Ana', 'Reyes');
				Contact osei = GivingTestDataFactory.insertHouseholdContact('The Osei Family', 'Kofi', 'Osei');
				insert new List<Gift__c>{
					ReceiptTestDataFactory.plainCashGift(reyes.Id, 100, Date.newInstance(YEAR, 2, 1)),
					ReceiptTestDataFactory.plainCashGift(reyes.Id, 150, Date.newInstance(YEAR, 8, 1)),
					ReceiptTestDataFactory.plainCashGift(osei.Id, 400, Date.newInstance(YEAR, 5, 1))
				};

				Merge_Journal__c run = new Merge_Journal__c(
					Kind__c = ReceiptRunService.KIND,
					Receipt_Type__c = ReceiptNumberSequence.TYPE_STATEMENT,
					Statement_Year__c = YEAR,
					Status__c = ReceiptRunService.STATUS_QUEUED,
					Processed__c = 0,
					Produced__c = 0,
					Errors__c = 0
				);
				// In system mode, as ReceiptWriter writes a run's Run Log row.
				insert as system run;

				Test.startTest();
				Database.executeBatch(new ReceiptStatementBatch(YEAR, run.Id), ReceiptStatementBatch.SCOPE);
				Test.stopTest();

				List<Receipt__c> issued = [
					SELECT Id, Receipt_Number__c, Total_Amount__c, Donor_Account__c, Donor_Year_Key__c, Status__c
					FROM Receipt__c
					WHERE Type__c = :ReceiptNumberSequence.TYPE_STATEMENT AND Status__c = 'Issued'
				];
				Assert.areEqual(2, issued.size(), 'Two households gave, so two statements were issued.');

				Map<Id, Decimal> totalByDonor = new Map<Id, Decimal>();
				for (Receipt__c receipt : issued) {
					totalByDonor.put(receipt.Donor_Account__c, receipt.Total_Amount__c);
					Assert.isNotNull(
						receipt.Donor_Year_Key__c,
						'Each statement carries the key that makes a rerun safe.'
					);
				}
				Assert.areEqual(
					250,
					totalByDonor.get(reyes.AccountId),
					'A household statement totals the household year.'
				);
				Assert.areEqual(400, totalByDonor.get(osei.AccountId), 'The other household totals its own year.');

				Merge_Journal__c finished = [
					SELECT Status__c, Processed__c, Produced__c, Errors__c, Finished__c
					FROM Merge_Journal__c
					WHERE Id = :run.Id AND Kind__c = :ReceiptRunService.KIND
				];
				Assert.areEqual(
					ReceiptRunService.STATUS_COMPLETED,
					finished.Status__c,
					'A run with no failed chunk ends Completed.'
				);
				Assert.areEqual(2, finished.Produced__c, 'The run counted what it issued.');
				Assert.areEqual(
					2,
					[SELECT COUNT() FROM Receipt__c WHERE Run_Log__c = :run.Id],
					'Each statement names the run that issued it.'
				);
				Assert.areEqual(0, finished.Errors__c, 'Nothing failed.');
				Assert.isNotNull(finished.Finished__c, 'The run says when it ended.');
			}

		}
	}

	/**
	 * Running again does not send a donor a second statement. This is what makes a run that died
	 * halfway resumable rather than dangerous.
	 */
	@IsTest
	static void runningAgainDoesNotIssueASecondStatementToTheSameDonor() {
		System.runAs(TestUsers.adminWith('Giving_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.setUpReceipting();
				Contact reyes = GivingTestDataFactory.insertHouseholdContact('The Reyes Family', 'Ana', 'Reyes');
				Gift__c gift = ReceiptTestDataFactory.plainCashGift(reyes.Id, 100, Date.newInstance(YEAR, 2, 1));
				insert gift;

				Merge_Journal__c first = new Merge_Journal__c(
					Kind__c = ReceiptRunService.KIND,
					Receipt_Type__c = ReceiptNumberSequence.TYPE_STATEMENT,
					Statement_Year__c = YEAR,
					Status__c = ReceiptRunService.STATUS_QUEUED,
					Processed__c = 0,
					Produced__c = 0,
					Errors__c = 0
				);
				Merge_Journal__c second = first.clone(false, true, false, false);
				insert as system new List<Merge_Journal__c>{ first, second };

				Test.startTest();
				Database.executeBatch(new ReceiptStatementBatch(YEAR, first.Id), ReceiptStatementBatch.SCOPE);
				Test.stopTest();

				Database.executeBatch(new ReceiptStatementBatch(YEAR, second.Id), ReceiptStatementBatch.SCOPE);

				Assert.areEqual(
					1,
					[
						SELECT COUNT()
						FROM Receipt__c
						WHERE
							Type__c = :ReceiptNumberSequence.TYPE_STATEMENT
							AND Status__c = 'Issued'
							AND Donor_Account__c = :reyes.AccountId
					],
					'The donor holds one statement for the year, not two.'
				);
			}

		}
	}

	/**
	 * A year with more gifts than one query may read still runs: the donors are found through
	 * locators, households first, then the donor accounts that are no gift's household, once each.
	 */
	@IsTest
	static void theRunFindsItsDonorsWithoutReadingTheYearsGifts() {
		System.runAs(TestUsers.adminWith('Giving_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.setUpReceipting();
				Contact reyes = GivingTestDataFactory.insertHouseholdContact('The Reyes Family', 'Ana', 'Reyes');
				Account trust = GivingTestDataFactory.insertOrganization('Riverside Trust');
				List<Gift__c> gifts = new List<Gift__c>();
				for (Integer day = 0; day < 200; day++) {
					gifts.add(ReceiptTestDataFactory.plainCashGift(reyes.Id, 10, Date.newInstance(YEAR, 1, 1) + day));
				}
				Gift__c fromTrust = GivingTestDataFactory.buildAccountGift(trust.Id, 500);
				fromTrust.Type__c = 'Cash';
				fromTrust.Gift_Date__c = Date.newInstance(YEAR, 3, 1);
				gifts.add(fromTrust);
				insert gifts;
				Merge_Journal__c run = new Merge_Journal__c(
					Kind__c = ReceiptRunService.KIND,
					Receipt_Type__c = ReceiptNumberSequence.TYPE_STATEMENT,
					Statement_Year__c = YEAR,
					Status__c = ReceiptRunService.STATUS_QUEUED,
					Processed__c = 0,
					Produced__c = 0,
					Errors__c = 0
				);
				insert as system run;

				Integer rowsBefore = Limits.getQueryRows();
				Database.QueryLocator households = new ReceiptStatementBatch(YEAR, run.Id).start(null);
				Assert.isTrue(Limits.getQueryRows() - rowsBefore < 200, 'No gift row is read to find the donors.');
				Assert.areEqual(new List<Id>{ reyes.AccountId }, idsOf(households), 'The household, once.');
				Assert.isTrue(ReceiptSelector.hasDonorAccountsOnly(YEAR), 'The trust waits for the second pass.');
				ReceiptStatementBatch second = new ReceiptStatementBatch(YEAR, run.Id);
				second.donorAccountsOnly = true;
				Assert.areEqual(new List<Id>{ trust.Id }, idsOf(second.start(null)), 'The trust alone.');

				Test.startTest();
				Database.executeBatch(second, ReceiptStatementBatch.SCOPE);
				Test.stopTest();

				Assert.areEqual(
					1,
					[SELECT COUNT() FROM Receipt__c WHERE Donor_Account__c = :trust.Id AND Status__c = 'Issued'],
					'The trust holds one statement.'
				);
				Assert.areEqual(
					ReceiptRunService.STATUS_COMPLETED,
					[SELECT Status__c FROM Merge_Journal__c WHERE Id = :run.Id].Status__c,
					'The second pass closes the run.'
				);
			}
		}
	}

	private static List<Id> idsOf(Database.QueryLocator locator) {
		List<Id> ids = new List<Id>();
		Database.QueryLocatorIterator rows = locator.iterator();
		while (rows.hasNext()) {
			ids.add(rows.next().Id);
		}
		return ids;
	}

	/** Starting a run from the console writes a record even before the batch has done anything. */
	@IsTest
	static void startingARunLeavesARecordBehindImmediately() {
		System.runAs(TestUsers.adminWith('Giving_Admin')) {
			ReceiptTestDataFactory.setUpReceipting();

			Test.startTest();
			Merge_Journal__c run = ReceiptRunService.startStatementRun(YEAR);
			Test.stopTest();

			Merge_Journal__c stored = [
				SELECT Kind__c, Receipt_Type__c, Statement_Year__c, Status__c, Run_Id__c
				FROM Merge_Journal__c
				WHERE Id = :run.Id
			];
			Assert.areEqual(ReceiptRunService.KIND, stored.Kind__c, 'A Run Log row of the receipt run kind.');
			Assert.areEqual(YEAR, stored.Statement_Year__c, 'The run knows which year it covers.');
			Assert.areEqual(
				ReceiptNumberSequence.TYPE_STATEMENT,
				stored.Receipt_Type__c,
				'The run knows what it generates.'
			);
			Assert.isNotNull(stored.Run_Id__c, 'The run names the job, so a stuck one can be found.');
		}
	}
}
