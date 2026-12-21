/**
 * Explain These Totals (Rollup Builder ease of use U5): each total a rollup fills on a
 * record, with what it counts, the counted and left-out records, the last calculation, and, for
 * an administrator, what it would calculate now. Organizations count their child organizations
 * (`ParentId`), as in `RollupBuilderControllerTest`.
 *
 * These tests have not been executed: no Salesforce org exists in this environment.
 */
@IsTest(testFor='ApexClass:RollupExplainController')
private class RollupExplainTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Rollup_Builder_Admin');
	}

	private static User maria() {
		return TestDataFactory.createUser('Maria', new List<String>{ 'BarnCRM_Admin', 'Rollup_Builder_Admin' });
	}

	private static Rollup_Definition__c kidCount(String targetFilter, Boolean active) {
		return new Rollup_Definition__c(
			Name = 'Kid count',
			Definition_Key__c = 'Test_Kid_count',
			Source_Object__c = 'Account',
			Target_Object__c = 'Account',
			Relationship_Path__c = 'ParentId',
			Aggregate__c = 'COUNT',
			Target_Field__c = 'Member_Count__c',
			Filter_JSON__c = nameStartsWith('Kid'),
			Target_Filter_JSON__c = targetFilter,
			Mode__c = RollupService.MODE_BOTH,
			Active__c = active
		);
	}

	private static String nameStartsWith(String value) {
		return JSON.serialize(
			new Map<String, Object>{
				'version' => 1,
				'conditions' => new List<Object>{
					new Map<String, Object>{
						'id' => 1,
						'field' => 'Name',
						'operator' => 'starts with',
						'value' => value
					}
				}
			}
		);
	}

	private static Account parent() {
		return parent(UserInfo.getUserId());
	}

	/** The organization and its children, owned by this person so they can open them. */
	private static Account parent(Id ownerId) {
		Account parent = TestDataFactory.organization(
			new Account(Name = 'Parent Org', Member_Count__c = 2, OwnerId = ownerId)
		);
		insert parent;
		insert new List<Account>{
			TestDataFactory.organization(new Account(Name = 'Kid One', ParentId = parent.Id, OwnerId = ownerId)),
			TestDataFactory.organization(new Account(Name = 'Kid Two', ParentId = parent.Id, OwnerId = ownerId)),
			TestDataFactory.organization(new Account(Name = 'Other', ParentId = parent.Id, OwnerId = ownerId))
		};
		return parent;
	}

	@IsTest
	static void eachTotalIsExplainedWithItsCountsAndRecords() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<RollupExplainController.Explanation> explained;
			Rollup_Definition__c rollup = kidCount(null, true);
			System.runAs(maria()) {
				Account org = parent();
				insert rollup;
				RollupExplainController.Panel panel = RollupExplainController.explain(org.Id, true);
				System.Assert.isNull(panel.note, 'Every rollup is explained');
				System.Assert.isTrue(panel.canCalculateNow, 'An administrator may ask for the recalculation');
				explained = panel.totals;
			}

			System.Assert.areEqual(1, explained.size());
			RollupExplainController.Explanation only = explained[0];
			System.Assert.areEqual(rollup.Id, only.definitionId);
			System.Assert.areEqual(Account.Member_Count__c.getDescribe().getLabel(), only.fieldLabel);
			System.Assert.areEqual((2).format(), only.value);
			System.Assert.areEqual(RollupSentence.of(rollup), only.sentence);
			System.Assert.areEqual(
				String.format(
					BarnHelp.text('Rollups', 'Core_RollupEase_ExplainCounts'),
					new List<String>{ (2).format(), (3).format(), (1).format() }
				),
				only.counts,
				'Two kids count, Other is left out'
			);
			System.Assert.areEqual(3, only.rows.rows.size());
			System.Assert.areEqual(BarnHelp.text('Rollups', 'Core_RollupEase_ExplainNever'), only.lastCalculated);
			System.Assert.areEqual(
				String.format(
					BarnHelp.text('Rollups', 'Core_RollupBuilder_PreviewResult'),
					new List<String>{ (2).format(), (2).format() }
				),
				only.calculatedNow,
				'An administrator sees what it would calculate now'
			);
		}
	}

	@IsTest
	static void aRollupThatDoesNotFillTheRecordOrIsOffIsNotListed() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<RollupExplainController.Explanation> filtered;
			List<RollupExplainController.Explanation> off;
			System.runAs(maria()) {
				Account org = parent();
				Rollup_Definition__c betaOnly = kidCount(nameStartsWith('Beta'), true);
				insert betaOnly;
				filtered = RollupExplainController.explain(org.Id, false).totals;
				betaOnly.Active__c = false;
				betaOnly.Target_Filter_JSON__c = null;
				update betaOnly;
				off = RollupExplainController.explain(org.Id, false).totals;
			}

			System.Assert.isTrue(filtered.isEmpty(), 'Parent Org does not start with Beta');
			System.Assert.isTrue(off.isEmpty(), 'A rollup switched off is not explained');
		}
	}

	@IsTest
	static void someoneWhoIsNotAnAdministratorDoesNotSeeTheRecalculation() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			User reader = TestDataFactory.createUser(
				'Rhea',
				new List<String>{ 'BarnCRM_Staff', 'Rollup_Builder_Read_Only' }
			);
			Account org;
			System.runAs(maria()) {
				// Rhea owns the records, so she can open them whatever the org's sharing.
				org = parent(reader.Id);
				insert kidCount(null, true);
			}
			RollupExplainController.Panel panel;
			System.runAs(reader) {
				panel = RollupExplainController.explain(org.Id, true);
			}
			List<RollupExplainController.Explanation> explained = panel.totals;

			System.Assert.isFalse(panel.canCalculateNow, 'Rhea is not offered the recalculation');
			System.Assert.areEqual(1, explained.size(), 'Rhea sees the total explained');
			System.Assert.areEqual((2).format(), explained[0].value);
			System.Assert.isNull(explained[0].calculatedNow, 'Only an administrator sees it');
		}
	}

	@IsTest
	static void aRecordThatIsGoneExplainsNothing() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			List<RollupExplainController.Explanation> explained;
			System.runAs(maria()) {
				insert kidCount(null, true);
				// Deleted after the page loaded: the record query finds nothing to read.
				Account gone = TestDataFactory.organization(new Account(Name = 'Gone Org'));
				insert gone;
				delete gone;
				explained = RollupExplainController.explain(gone.Id, false).totals;
			}

			System.Assert.isTrue(explained.isEmpty(), 'Nothing to explain, and no error');
		}
	}

	@IsTest
	static void noRecordExplainsNothing() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			System.Assert.isTrue(RollupExplainController.explain(null, false).totals.isEmpty());
		}
	}

	/** Explaining without asking for the recalculation leaves out its queries and its line. */
	@IsTest
	static void anAdministratorGetsTheRecalculationOnlyWhenAsked() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			RollupExplainController.Panel panel;
			System.runAs(maria()) {
				Account org = parent();
				insert kidCount(null, true);
				panel = RollupExplainController.explain(org.Id, false);
			}

			System.Assert.areEqual(1, panel.totals.size(), 'The total is explained');
			System.Assert.areEqual((2).format(), panel.totals[0].value);
			System.Assert.isNull(panel.totals[0].calculatedNow, 'No recalculation until asked');
			System.Assert.isTrue(panel.canCalculateNow, 'It can still be asked for');
		}
	}

	/** Rollups like the shipped totals of a household: the same records read under one filter. */
	private static List<Rollup_Definition__c> kidCounts(Integer howMany, Boolean sameFilter) {
		List<Rollup_Definition__c> rollups = new List<Rollup_Definition__c>();
		for (Integer i = 0; i < howMany; i++) {
			Rollup_Definition__c rollup = kidCount(null, true);
			rollup.Name = 'Kid count ' + i;
			rollup.Definition_Key__c = 'Test_Kid_count_' + i;
			// 'Kid 7' matches no child: each rollup then asks its own questions.
			rollup.Filter_JSON__c = nameStartsWith(sameFilter ? 'Kid' : 'Kid ' + i);
			rollups.add(rollup);
		}
		return rollups;
	}

	@IsTest
	static void manyTotalsReadingTheSameRecordsShareTheirQueries() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			RollupExplainController.Panel panel;
			Integer used;
			System.runAs(maria()) {
				Account org = parent();
				insert kidCounts(32, true);
				Test.startTest();
				panel = RollupExplainController.explain(org.Id, true);
				used = Limits.getQueries();
				Test.stopTest();
			}

			System.Assert.areEqual(32, panel.totals.size(), 'Every total is explained');
			System.Assert.isNull(panel.note);
			System.Assert.isTrue(used <= 20, 'The 32 totals share their reads, not 32 times each: ' + used);
			for (RollupExplainController.Explanation explanation : panel.totals) {
				System.Assert.areEqual(
					String.format(
						BarnHelp.text('Rollups', 'Core_RollupEase_ExplainCounts'),
						new List<String>{ (2).format(), (3).format(), (1).format() }
					),
					explanation.counts
				);
				System.Assert.areEqual(3, explanation.rows.rows.size());
				System.Assert.areEqual(
					String.format(
						BarnHelp.text('Rollups', 'Core_RollupBuilder_PreviewResult'),
						new List<String>{ (2).format(), (2).format() }
					),
					explanation.calculatedNow
				);
			}
		}
	}

	@IsTest
	static void manyDifferentTotalsStopWithANoteBeforeTheQueryLimit() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			RollupExplainController.Panel panel;
			Integer used;
			System.runAs(maria()) {
				Account org = parent();
				insert kidCounts(60, false);
				Test.startTest();
				panel = RollupExplainController.explain(org.Id, true);
				used = Limits.getQueries();
				Test.stopTest();
			}

			System.Assert.isTrue(
				used <= Limits.getLimitQueries() - RollupExplainController.QUERY_RESERVE,
				'The panel stops before the limit: ' + used
			);
			System.Assert.isFalse(panel.totals.isEmpty(), 'The first totals are explained');
			System.Assert.isTrue(panel.totals.size() < 60);
			System.Assert.areEqual(
				String.format(
					BarnHelp.text('Rollups', 'Core_RollupEase_ExplainMore'),
					new List<String>{ (60 - panel.totals.size()).format() }
				),
				panel.note,
				'The rest are counted in a note, not failed'
			);
			for (RollupExplainController.Explanation explanation : panel.totals) {
				System.Assert.areEqual(
					String.format(
						BarnHelp.text('Rollups', 'Core_RollupBuilder_PreviewResult'),
						new List<String>{ (0).format(), (2).format() }
					),
					explanation.calculatedNow,
					'Each total explained has its recalculation'
				);
			}
		}
	}

	@IsTest
	static void theAdministratorsRecalculationTakesOnlyTheTotalsThatFit() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			RollupPlanner.Plan plan = RollupPlanner.plan(Account.SObjectType, kidCounts(5, false));
			System.Assert.areEqual(5, RollupExplainController.fitting(plan, 100), 'All five fit');
			// Two for the record and the rates, then one source query each.
			System.Assert.areEqual(3, RollupExplainController.fitting(plan, 5));
			System.Assert.areEqual(0, RollupExplainController.fitting(plan, 2));
		}
	}
}
