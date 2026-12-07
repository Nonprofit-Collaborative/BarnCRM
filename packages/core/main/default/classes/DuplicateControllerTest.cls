/**
 * DuplicateController: what the Duplicates panel shows, and the actions on it.
 * Suggestions are written directly with DuplicateService.recordPairs, so these tests do not
 * depend on what the org's duplicate rules match. The platform does require every suggestion
 * to name an active rule, so a test that needs one stops, with an assertion, in an org that
 * has no active rule for its object.
 */
@IsTest(testFor='ApexClass:DuplicateController')
private class DuplicateControllerTest {
	@TestSetup
	static void grantPermission() {
		System.runAs(reviewer()) {
			SettingsTestPermissions.grantTo('C20_Duplicates_Test', UserInfo.getUserId());
		}
	}

	/**
	 * The administrator these tests run as: BarnCRM Admin and the Duplicate Manager add-on, which
	 * gives the duplicate record sets. No role carries them, and a packaged set carries no
	 * standard object access, so TestUsers gives the access the add-on declares.
	 */
	private static User reviewer() {
		return TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Duplicate_Manager' });
	}

	private static List<SObject> insertAllowingDuplicates(List<SObject> records) {
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		// System mode: households are among these, and no user has their record type.
		Database.insert(records, options, AccessLevel.SYSTEM_MODE);
		return records;
	}

	/** Writes the pair as a suggestion; answers false when no active rule allows one. */
	private static Boolean suggest(Id first, Id second) {
		String objectName = first.getSObjectType().getDescribe().getName();
		Integer written = DuplicateService.recordPairs(
			new List<DuplicateService.Pair>{ new DuplicateService.Pair(first, second, null) },
			null
		);
		if (!DuplicateSelector.objectsWithActiveRules(new Set<String>{ objectName }).contains(objectName)) {
			Assert.areEqual(0, written, 'With no active rule no suggestion can be written.');
			return false;
		}
		return true;
	}

	private static List<Account> twoHouseholds() {
		return (List<Account>) insertAllowingDuplicates(
			new List<Account>{
				atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family')),
				atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family'))
			}
		);
	}

	/**
	 * A household at the one address these tests share, so a pair of them shares real
	 * evidence: a rule's suggestion of two households that share nothing but a city is not
	 * shown.
	 */
	private static Account atOneAddress(Account household) {
		return inCity(household, '12 Dupview Lane', '43622');
	}

	private static Account inCity(Account household, String street, String postalCode) {
		household.BillingStreet = street;
		household.BillingCity = 'Toledo';
		household.BillingState = 'OH';
		household.BillingPostalCode = postalCode;
		return household;
	}

	/**
	 * QA 2026-11-05: the standard Account rule paired households that shared only a city and
	 * state. A rule's suggestion of such a pair is not shown; one of the same name at the same
	 * address is.
	 */
	@IsTest
	static void aRulePairOfHouseholdsSharingOnlyACityIsNotShown() {
		System.runAs(reviewer()) {
			List<Account> households = (List<Account>) insertAllowingDuplicates(
				new List<Account>{
					inCity(HouseholdTestDataFactory.newHousehold('The Hall Family'), '8848 Highland Ln', '43622'),
					inCity(HouseholdTestDataFactory.newHousehold('The Shah-Duarte Family'), '9719 Harbor Dr', '43621')
				}
			);
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			List<Account> same = twoHouseholds();
			suggest(same[0].Id, same[1].Id);

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(1, view.suggestions.size(), 'Only the pair at one address is shown.');
			Assert.areEqual(1, view.totalSuggestions, 'And only it is counted.');
			Set<Id> shown = new Set<Id>();
			for (DuplicateController.RecordView record : view.suggestions[0].records) {
				shown.add(record.recordId);
			}
			Assert.areEqual(new Map<Id, Account>(same).keySet(), shown, 'The same address pair.');
		}
	}

	/** A suggestion a rule wrote on save keeps only the households with evidence in it. */
	@IsTest
	static void aRuleSuggestionOfSeveralShowsOnlyTheHouseholdsThatShareMoreThanACity() {
		System.runAs(reviewer()) {
			List<Account> households = (List<Account>) insertAllowingDuplicates(
				new List<Account>{
					atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family')),
					atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family')),
					inCity(HouseholdTestDataFactory.newHousehold('The Dupview Household'), '1 Other Road', '43699')
				}
			);
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			DuplicateRecordSet found = [SELECT Id FROM DuplicateRecordSet LIMIT 1];
			insert new DuplicateRecordItem(DuplicateRecordSetId = found.Id, RecordId = households[2].Id);

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(1, view.suggestions.size(), 'The suggestion is still shown.');
			Assert.areEqual(2, view.suggestions[0].records.size(), 'Without the household that shares only the city.');
			Assert.isTrue(view.suggestions[0].canMerge, 'The two left can be merged.');
		}
	}

	@IsTest
	static void aPairOfPeopleIsShownWithTheirEmailAndNoMergeButton() {
		System.runAs(reviewer()) {
			List<Contact> people = (List<Contact>) insertAllowingDuplicates(
				new List<Contact>{
					TestDataFactory.person(
						new Contact(FirstName = 'Ana', LastName = 'Dupview', Email = 'ana.dupview@example.org')
					),
					TestDataFactory.person(
						new Contact(FirstName = 'Anna', LastName = 'Dupview', Email = 'anna.dupview@example.org')
					)
				}
			);
			if (!suggest(people[0].Id, people[1].Id)) {
				return;
			}

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.isTrue(view.canManage, 'The test user holds Manage BarnCRM Settings.');
			Assert.areEqual(1, view.suggestions.size(), 'The one suggestion is listed.');
			DuplicateController.SuggestionView suggestion = view.suggestions[0];
			Assert.areEqual(2, suggestion.records.size(), 'Both people are named.');
			Assert.isFalse(suggestion.canMerge, 'People are merged with the platform merge, not here.');
			Assert.isTrue(
				suggestion.records[0].detail.endsWith('@example.org'),
				'A person is told apart by their email address.'
			);
			Map<String, String> compared = new Map<String, String>();
			for (DuplicateController.FieldView field : suggestion.records[0].fields) {
				compared.put(field.fieldName, field.value);
			}
			Assert.isTrue(
				compared.get('Email').endsWith('@example.org'),
				'The email is among the fields compared side by side.'
			);
			Assert.isTrue(compared.containsKey('Account.Name'), 'The household is compared too, blank or not.');
			Assert.areEqual(
				Schema.SObjectType.Contact.fields.Phone.isAccessible(),
				compared.containsKey('Phone'),
				'A readable compared field is listed even when blank, so the two sides line up.'
			);
			Assert.isNull(compared.get('Phone'), 'Neither person has a phone.');
			for (DuplicateController.RuleView rule : view.rules) {
				Assert.isTrue(
					rule.objectName == 'Contact' || rule.objectName == 'Account',
					'Only rules for people and accounts are listed.'
				);
			}
		}
	}

	@IsTest
	static void twoHouseholdsAreMergedFromThePanelAndTheSuggestionGoes() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			DuplicateController.DuplicateView before = DuplicateController.getView();
			Assert.isTrue(before.suggestions[0].canMerge, 'Two households can be merged here.');
			Assert.areEqual(
				DuplicateSelector.HOUSEHOLD_COMPARED.size(),
				before.suggestions[0].records[0].fields.size(),
				'A household is compared on its billing address and phone.'
			);

			HouseholdMergeService.MergePreview preview = DuplicateController.previewMerge(
				households[0].Id,
				households[1].Id
			);
			Assert.areEqual(households[0].Id, preview.survivorId, 'The preview is the household merge preview.');

			Test.startTest();
			DuplicateController.DuplicateView after = DuplicateController.mergeHouseholds(
				before.suggestions[0].setId,
				households[0].Id,
				households[1].Id,
				null
			);
			Test.stopTest();

			Assert.areEqual(0, after.suggestions.size(), 'The merged pair is no longer suggested.');
			Assert.areEqual(1, [SELECT COUNT() FROM Account WHERE Id IN :households], 'Two households are now one.');
			Assert.areEqual(0, after.dismissedCount, 'A merge is not a dismissal.');
		}
	}

	@IsTest
	static void aDismissedPairLeavesTheListAndIsCounted() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			Id setId = DuplicateController.getView().suggestions[0].setId;

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.dismiss(setId, 'Neighbors');
			Test.stopTest();

			Assert.areEqual(0, view.suggestions.size(), 'The dismissed pair is gone from the list.');
			Assert.areEqual(1, view.dismissedCount, 'And counted as dismissed.');
		}
	}

	/**
	 * A rule that reports on save writes the pair again when one of the two is saved past its
	 * alert; the dismissal still holds for that new suggestion.
	 */
	@IsTest
	static void aDismissedPairWrittenAgainStaysOffThePanel() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			DuplicateController.dismiss(DuplicateController.getView().suggestions[0].setId, null);
			suggest(households[0].Id, households[1].Id);

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(1, [SELECT COUNT() FROM DuplicateRecordSet], 'The set was written.');
			Assert.areEqual(0, view.suggestions.size(), 'But the dismissed pair is not offered.');
			Assert.areEqual(0, view.totalSuggestions, 'Nor counted.');
		}
	}

	@IsTest
	static void aNonprofitCloudHouseholdIsNotOfferedForMerge() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			HouseholdSelector.accountsWithNativeHouseholdGroupsOverride = new Set<Id>{ households[1].Id };

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			String refusal;
			try {
				DuplicateController.previewMerge(households[0].Id, households[1].Id);
			} catch (AuraHandledException refused) {
				refusal = refused.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(0, view.suggestions.size(), 'The pair is not shown.');
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_HouseholdMerge_ErrorNativeHousehold'),
				refusal,
				'And a merge of it is refused in words.'
			);
		}
	}

	@IsTest
	static void aSecondScanIsRefusedWhileOneIsRunning() {
		System.runAs(reviewer()) {
			DuplicateService.stubMatches = new List<DuplicateService.Pair>();

			Test.startTest();
			Database.executeBatch(
				new DuplicateScanBatch('Contact', new List<String>()),
				DuplicateService.MAX_RECORDS_PER_CALL
			);
			DuplicateController.DuplicateView view = DuplicateController.getView();
			String refusal;
			try {
				DuplicateController.startScan();
			} catch (AuraHandledException refused) {
				refusal = refused.getMessage();
			}
			Test.stopTest();

			Assert.isTrue(view.scanRunning, 'The panel says a scan is running.');
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Duplicates_ErrorScanRunning'),
				refusal,
				'A second scan is refused in words.'
			);
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'DuplicateScanBatch'],
				'Only the first scan was started.'
			);
		}
	}

	/**
	 * Organization pairs the standard Account rule writes on save do not hide the households
	 * behind them: the panel reads on past a window it can use none of.
	 */
	@IsTest
	static void organizationPairsDoNotHideAHouseholdPairBehindThem() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			for (Integer index = 0; index < 3; index++) {
				List<Account> bakeries = (List<Account>) insertAllowingDuplicates(
					new List<Account>{
						TestDataFactory.organization(new Account(Name = 'Dupview Bakery ' + index)),
						TestDataFactory.organization(new Account(Name = 'Dupview Bakery ' + index))
					}
				);
				suggest(bakeries[0].Id, bakeries[1].Id);
			}
			DuplicateController.maxRead = 2;

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(1, view.suggestions.size(), 'The households, found past the bakeries.');
			Assert.isTrue(view.suggestions[0].canMerge, 'And offered for merge.');
		}
	}

	@IsTest
	static void aPairWithAnOrganizationIsNotShown() {
		System.runAs(reviewer()) {
			List<Account> accounts = (List<Account>) insertAllowingDuplicates(
				new List<Account>{
					HouseholdTestDataFactory.newHousehold('The Dupview Family'),
					TestDataFactory.household(new Account(Name = 'Dupview Bakery'))
				}
			);
			suggest(accounts[0].Id, accounts[1].Id);

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(0, view.suggestions.size(), 'Nothing on the panel can act on an organization.');
		}
	}

	@IsTest
	static void aScanStartsOnlyWhenARuleIsActive() {
		System.runAs(reviewer()) {
			Boolean anyActive = !DuplicateSelector.objectsWithActiveRules(
					new Set<String>(DuplicateSelector.REVIEWED_OBJECTS)
				)
				.isEmpty();
			Test.startTest();
			try {
				DuplicateController.DuplicateView view = DuplicateController.startScan();
				Assert.isTrue(anyActive, 'A scan starts only when a rule is active.');
				Assert.isTrue(view.anyRuleActive, 'The panel shows the active rule.');
			} catch (AuraHandledException refused) {
				Assert.isFalse(anyActive, 'A scan with an active rule must start.');
				Assert.areEqual(
					BarnHelp.text('Core', 'Core_Duplicates_ErrorNoActiveRule'),
					refused.getMessage(),
					'Said in words.'
				);
			}
			// No stopTest: the scan itself is DuplicateScanBatchTest's subject, and a started scan
			// chains a second batch, which a test method cannot run.
		}
	}

	@IsTest
	static void everyActionNeedsTheSettingsPermission() {
		System.runAs(reviewer()) {
			User staff = SettingsTestPermissions.buildStandardUser('Dana', 'Dupview', 'dupvw');
			System.runAs(TestUsers.setupRunner()) {
				insert as system staff;
			}
			Test.startTest();
			System.runAs(staff) {
				try {
					DuplicateController.startScan();
					Assert.fail('A scan needs Manage BarnCRM Settings.');
				} catch (AuraHandledException refused) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Duplicates_ErrorPermissionRequired'),
						refused.getMessage(),
						'Said in words.'
					);
				}
				try {
					DuplicateController.mergeHouseholds(null, null, null, null);
					Assert.fail('A merge from the panel needs Manage BarnCRM Settings.');
				} catch (AuraHandledException refused) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Duplicates_ErrorPermissionRequired'),
						refused.getMessage(),
						'Said in words.'
					);
				}
			}
			Test.stopTest();
		}
	}

	@IsTest
	static void aSuggestionAlreadyGoneIsSaidInWords() {
		System.runAs(reviewer()) {
			Test.startTest();
			try {
				DuplicateController.dismiss(null, null);
				Assert.fail('Nothing to dismiss.');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Core', 'Core_Duplicates_ErrorNoSuggestion'),
					refused.getMessage(),
					'Said in words.'
				);
			}
			Test.stopTest();
		}
	}

	@IsTest
	static void anAdministratorReviewsSuggestionsAndSeesHowMany() {
		System.runAs(reviewer()) {
			List<Account> households = twoHouseholds();
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.isTrue(view.canReviewSuggestions, 'An administrator can read the suggestions.');
			Assert.areEqual(1, view.totalSuggestions, 'The total counts every usable suggestion.');
			Assert.isFalse(view.moreNotCounted, 'All of them were read.');
		}
	}

	/**
	 * Duplicate record sets can be given only to a Sales Cloud or Service Cloud license, so no
	 * Core permission set grants them. A person with the settings permission but no
	 * access to the sets is told so, and nothing on the panel acts.
	 */
	@IsTest
	static void withoutAccessToSuggestionsThePanelSaysSoAndActsOnNothing() {
		System.runAs(reviewer()) {
			// On Minimum Access with BarnCRM Admin and the standard access it declares (accounts
			// and contacts, not the duplicate record sets), as a customer org gives it.
			User admin = TestUsers.minimumAccessUserWith('Dupaccess', new List<String>{ 'BarnCRM_Admin' });

			Test.startTest();
			System.runAs(admin) {
				DuplicateController.DuplicateView view = DuplicateController.getView();
				Assert.isTrue(view.canManage, 'The Core administrator set carries the permission.');
				Assert.isFalse(view.canReviewSuggestions, 'But not the duplicate record sets.');
				Assert.isTrue(view.suggestions.isEmpty(), 'So nothing is listed.');
				try {
					DuplicateController.startScan();
					Assert.fail('A scan needs access to the duplicate record sets.');
				} catch (AuraHandledException refused) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Duplicates_ErrorNoSuggestionAccess'),
						refused.getMessage(),
						'Said in words.'
					);
				}
			}
			Test.stopTest();
		}
	}

	@IsTest
	static void aMergeFromThePanelMustBeThePairItSuggested() {
		System.runAs(reviewer()) {
			List<Account> households = (List<Account>) insertAllowingDuplicates(
				new List<Account>{
					atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family')),
					atOneAddress(HouseholdTestDataFactory.newHousehold('The Dupview Family')),
					HouseholdTestDataFactory.newHousehold('The Dupview Household')
				}
			);
			if (!suggest(households[0].Id, households[1].Id)) {
				return;
			}
			Id setId = DuplicateController.getView().suggestions[0].setId;

			Test.startTest();
			try {
				DuplicateController.mergeHouseholds(setId, households[0].Id, households[2].Id, null);
				Assert.fail('A merge of a pair the suggestion does not name is refused.');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Core', 'Core_Duplicates_ErrorNotThisPair'),
					refused.getMessage(),
					'Said in words.'
				);
			}
			Test.stopTest();

			Assert.areEqual(3, [SELECT COUNT() FROM Account WHERE Id IN :households], 'Nothing is merged.');
			Assert.areEqual(1, [SELECT COUNT() FROM DuplicateRecordSet], 'The suggestion stays.');
		}
	}

	@IsTest
	static void theLastScanLineSaysWhatTheScanFound() {
		System.runAs(reviewer()) {
			String said = 'Duplicate scan of Contact finished: 0 new possible duplicates recorded.';
			ErrorLogger.logMessage(said, DuplicateScanBatch.LOG_CONTEXT, ErrorLogger.SEVERITY_WARNING);
			Test.getEventBus().deliver();

			Test.startTest();
			DuplicateController.DuplicateView view = DuplicateController.getView();
			Test.stopTest();

			Assert.areEqual(said, view.lastScanSummary, 'The latest summary is shown as written.');
			Assert.isTrue(view.lastScanHadFailures, 'A Warning summary is shown as one.');
		}
	}

	/** Stands in for a module's duplicate tools. */
	private class OneTool implements ToolLinkProvider {
		public List<ToolLink> toolLinks(String page) {
			List<ToolLink> links = new List<ToolLink>();
			if (page == ToolLink.DUPLICATE_MATCHING) {
				links.add(
					new ToolLink('autoMerge', 'Auto-Merge', 'Merges.', 'standard:merge', 'Advanced_Duplicates', null)
				);
			}
			return links;
		}
	}

	@IsTest
	static void listsTheDuplicateToolsModulesAddAndTheKeyThatOpensTheirPanel() {
		System.runAs(reviewer()) {
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Example', new OneTool(), true);

			List<ToolLink> links = DuplicateController.getToolLinks();

			Assert.areEqual(1, links.size());
			Assert.areEqual('Advanced_Duplicates', links[0].tabName);
			Assert.areEqual(NamespaceUtil.stateKey('panel'), DuplicateController.panelStateKey());
			Assert.isTrue(DuplicateController.panelStateKey().endsWith('__panel'));
		}
	}

	@IsTest
	static void scanDismissAndMergeAreRefusedWhileDuplicateManagerIsOff() {
		System.runAs(reviewer()) {
			TestDataFactory.putSetting('Duplicate_Manager_Enabled__c', false);
			String off = BarnHelp.text(
				'Core',
				'Core_Feature_ToolOff',
				new List<Object>{ FeatureController.nameOf(FeatureSwitchService.DUPLICATE_REVIEW) }
			);
			List<String> refused = new List<String>();

			try {
				DuplicateController.startScan();
			} catch (AuraHandledException expected) {
				refused.add(expected.getMessage());
			}
			try {
				DuplicateController.dismiss(null, 'Different people');
			} catch (AuraHandledException expected) {
				refused.add(expected.getMessage());
			}
			try {
				DuplicateController.mergeHouseholds(null, null, null, new Map<String, String>());
			} catch (AuraHandledException expected) {
				refused.add(expected.getMessage());
			}

			Assert.areEqual(new List<String>{ off, off, off }, refused, 'Each refused as the off panel says');
			Assert.isNotNull(DuplicateController.getView(), 'The suggestions still read');
		}
	}
}
