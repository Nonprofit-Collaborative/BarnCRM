/**
 * The one template store: the shipped copies arrive once and never overwrite an edit, the merge
 * replaces known tokens in one pass, one template per kind stays active where the owning module
 * asks for that, and only the people the owning module allows change its templates.
 *
 * No module is installed in Core's tests, so a stand-in provider owns two kinds and the shipped
 * rows are in-memory stand-ins.
 */
@IsTest(
	testFor='ApexClass:DocumentTemplates, ApexClass:DocumentTemplateTriggerHandler, ApexTrigger:DocumentTemplateTrigger'
)
private class DocumentTemplatesTest {
	private static final String ONE_ACTIVE = 'Hours letter';
	private static final String MANY_ACTIVE = 'Funder report';

	@TestSetup
	static void makeUser() {
		TestUsers.admin();
	}

	/** Owns both kinds; one active per kind for the first; edits allowed as the test says. */
	private class Provider implements DocumentTemplateProvider {
		Boolean allowed = true;

		public Set<String> kinds() {
			return new Set<String>{ ONE_ACTIVE, MANY_ACTIVE };
		}

		public Set<String> oneActiveKinds() {
			return new Set<String>{ ONE_ACTIVE };
		}

		public Boolean canEdit(String kind) {
			return allowed;
		}
	}

	private static Provider useProvider(Boolean allowed) {
		Provider provider = new Provider();
		provider.allowed = allowed;
		ModuleExtensions.stubForTest(DocumentTemplateProvider.class, 'Example', provider, true);
		return provider;
	}

	/**
	 * A shipped row built from JSON. The packaged fields carry the org's prefix (`qualify`): a
	 * namespaced org drops an unprefixed field name from the JSON silently, which would leave
	 * every row without a body.
	 */
	private static Document_Template_Default__mdt shippedRow(String key, String kind, String body) {
		return (Document_Template_Default__mdt) JSON.deserialize(
			JSON.serialize(
				new Map<String, Object>{
					'DeveloperName' => key,
					NamespaceUtil.qualify('Template_Name__c') => key.replace('_', ' '),
					NamespaceUtil.qualify('Kind__c') => kind,
					NamespaceUtil.qualify('Body__c') => body
				}
			),
			Document_Template_Default__mdt.class
		);
	}

	private static void useShipped() {
		DocumentTemplates.shippedOverride = new List<Document_Template_Default__mdt>{
			shippedRow('Hours_Letter', ONE_ACTIVE, '<p>{PersonName}</p>'),
			shippedRow('Grant_Report', MANY_ACTIVE, '<p>{GrantName}</p>'),
			shippedRow('Empty_Row', MANY_ACTIVE, '')
		};
	}

	private static Document_Template__c byKey(String key) {
		return [
			SELECT Id, Name, Body__c, Active__c, Kind__c
			FROM Document_Template__c
			WHERE Template_Key__c = :key
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void anInstallCopiesEachShippedTemplateOnceAndKeepsAnEdit() {
		List<Document_Template__c> first;
		List<Document_Template__c> again;
		System.runAs(TestUsers.admin()) {
			useProvider(true);
			useShipped();
			Test.startTest();
			first = DocumentTemplates.installDefaultsDuringInstall('DocumentTemplatesTest');
			update as system new Document_Template__c(Id = byKey('Hours_Letter').Id, Body__c = '<p>Ours</p>');
			again = DocumentTemplates.installDefaultsDuringInstall('DocumentTemplatesTest');
			Test.stopTest();
		}

		Assert.areEqual(2, first.size(), 'Both shipped templates with a body are copied; the empty one is not.');
		Assert.isTrue(again.isEmpty(), 'Nothing is copied twice.');
		Document_Template__c letter = byKey('Hours_Letter');
		Assert.areEqual('<p>Ours</p>', letter.Body__c, 'The edit stays.');
		Assert.areEqual('Hours Letter', letter.Name, 'The copy takes the shipped name.');
		Assert.isTrue(letter.Active__c, 'A kind with no active template gets the copy active.');
		Assert.isTrue(byKey('Grant_Report').Active__c, 'The copy arrives active.');
	}

	@IsTest
	static void aDeletedShippedTemplateComesBackInactiveWhenItsKindHasAnActiveOne() {
		System.runAs(TestUsers.admin()) {
			useProvider(true);
			useShipped();
			Test.startTest();
			DocumentTemplates.installDefaultsDuringInstall(null);
			insert as system new Document_Template__c(
				Name = 'Ours',
				Kind__c = ONE_ACTIVE,
				Body__c = '<p>Ours</p>',
				Active__c = true
			);
			delete as system byKey('Hours_Letter');
			List<Document_Template__c> restored = DocumentTemplates.materializeDefaults(new Set<String>{ ONE_ACTIVE });
			Test.stopTest();

			Assert.areEqual(1, restored.size(), 'Only the kind asked for is restored.');
			Assert.isFalse(byKey('Hours_Letter').Active__c, 'It does not displace the active template.');
		}
	}

	@IsTest
	static void activatingATemplateDeactivatesTheOthersOfItsKindOnly() {
		System.runAs(TestUsers.admin()) {
			useProvider(true);
			List<Document_Template__c> mine = new List<Document_Template__c>();
			for (String name : new List<String>{ 'First', 'Second' }) {
				mine.add(
					new Document_Template__c(Name = name, Kind__c = ONE_ACTIVE, Body__c = '<p>x</p>', Active__c = true)
				);
				mine.add(
					new Document_Template__c(
						Name = name + ' report',
						Kind__c = MANY_ACTIVE,
						Body__c = '<p>x</p>',
						Active__c = true
					)
				);
			}
			Test.startTest();
			insert as system mine;
			Test.stopTest();

			List<Document_Template__c> active = [
				SELECT Name
				FROM Document_Template__c
				WHERE Active__c = TRUE AND Kind__c = :ONE_ACTIVE
				WITH SYSTEM_MODE
			];
			Assert.areEqual(1, active.size(), 'One active template of a one-active kind.');
			Assert.areEqual('Second', active[0].Name, 'The last one saved is the active one.');
			Assert.areEqual(
				2,
				[
					SELECT COUNT()
					FROM Document_Template__c
					WHERE Active__c = TRUE AND Kind__c = :MANY_ACTIVE
					WITH SYSTEM_MODE
				],
				'A kind that allows several keeps them all active.'
			);
		}
	}

	@IsTest
	static void oneActivePerKindHoldsForA251RecordSave() {
		System.runAs(TestUsers.admin()) {
			useProvider(true);
			List<Document_Template__c> mine = new List<Document_Template__c>();
			for (Integer i = 0; i < 251; i++) {
				mine.add(
					new Document_Template__c(
						Name = 'Bulk ' + i,
						Kind__c = ONE_ACTIVE,
						Body__c = '<p>x</p>',
						Active__c = true
					)
				);
			}
			Test.startTest();
			insert as system mine;
			Test.stopTest();

			List<Document_Template__c> active = [
				SELECT Name
				FROM Document_Template__c
				WHERE Active__c = TRUE AND Kind__c = :ONE_ACTIVE
				WITH SYSTEM_MODE
			];
			Assert.areEqual(1, active.size(), 'One active template after 251 saved active.');
			Assert.areEqual('Bulk 250', active[0].Name, 'The last one saved stays active.');
		}
	}

	@IsTest
	static void aPersonTheOwningModuleRefusesCannotChangeItsTemplates() {
		System.runAs(TestUsers.admin()) {
			Provider provider = useProvider(true);
			Document_Template__c template = new Document_Template__c(
				Name = 'Report',
				Kind__c = MANY_ACTIVE,
				Body__c = '<p>x</p>',
				Active__c = true
			);
			insert as system template;
			provider.allowed = false;

			Test.startTest();
			Database.SaveResult edited = Database.update(
				new Document_Template__c(Id = template.Id, Body__c = '<p>Changed</p>'),
				false,
				AccessLevel.SYSTEM_MODE
			);
			Database.DeleteResult deleted = Database.delete(template.Id, false, AccessLevel.SYSTEM_MODE);
			Database.SaveResult created = Database.insert(
				new Document_Template__c(Name = 'Another', Kind__c = MANY_ACTIVE, Body__c = '<p>y</p>'),
				false,
				AccessLevel.SYSTEM_MODE
			);
			Test.stopTest();

			String refusal = BarnHelp.text('Core', 'Core_DocumentTemplate_NoEditPermission');
			Assert.isFalse(edited.isSuccess(), 'The edit is refused.');
			Assert.areEqual(refusal, edited.getErrors()[0].getMessage(), 'It says why.');
			Assert.isFalse(deleted.isSuccess(), 'The delete is refused.');
			Assert.isFalse(created.isSuccess(), 'The new template is refused.');
			Assert.areEqual('<p>x</p>', byKeyless(template.Id).Body__c, 'The template is unchanged.');
		}
	}

	@IsTest
	static void aKindNoModuleOwnsNeedsManageBarnCRMSettings() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.stubForTest(DocumentTemplateProvider.class, 'None', null, true);
			Test.startTest();
			Boolean allowed = DocumentTemplates.canEdit(MANY_ACTIVE);
			Test.stopTest();
			Assert.areEqual(
				BarnCRMPermissions.canManageSettings(),
				allowed,
				'An unowned kind follows the settings permission.'
			);
		}
	}

	private static Document_Template__c byKeyless(Id templateId) {
		return [SELECT Body__c FROM Document_Template__c WHERE Id = :templateId WITH SYSTEM_MODE];
	}

	@IsTest
	static void readingFindsActiveTemplatesAndNames() {
		System.runAs(TestUsers.admin()) {
			useProvider(true);
			insert as system new List<Document_Template__c>{
				new Document_Template__c(Name = 'Live', Kind__c = MANY_ACTIVE, Body__c = '<p>x</p>', Active__c = true),
				new Document_Template__c(
					Name = 'Retired',
					Kind__c = MANY_ACTIVE,
					Body__c = '<p>x</p>',
					Active__c = false
				)
			};
			Test.startTest();
			Set<String> kinds = new Set<String>{ MANY_ACTIVE };
			List<Document_Template__c> active = DocumentTemplates.templates(kinds, true);
			List<Document_Template__c> every = DocumentTemplates.templates(kinds, false);
			Document_Template__c current = DocumentTemplates.activeTemplate(MANY_ACTIVE, true);
			Set<String> names = DocumentTemplates.templateNames(kinds);
			Test.stopTest();

			Assert.areEqual(1, active.size(), 'Only the active one.');
			Assert.areEqual(2, every.size(), 'Both.');
			Assert.areEqual('Live', current.Name, 'The active template of the kind.');
			Assert.areEqual(new Set<String>{ 'Live', 'Retired' }, names, 'Every name of the kind.');
			Assert.areEqual('Live', DocumentTemplates.template(current.Id).Name, 'Found by Id.');
		}
	}

	@IsTest
	static void theMergeReplacesKnownTokensOnceAndLeavesTheRest() {
		// runs-as: deploying user (pure logic: merges strings, no DML or SOQL)
		Map<String, String> values = new Map<String, String>{
			'Name' => '{{Amount}}',
			'Amount' => '$10.00',
			'Empty' => ''
		};
		Test.startTest();
		String doubled = DocumentTemplates.mergeValues(
			'<p>{{Name}} gave {{Amount}}{{Empty}} {{Typo}} {Name}</p>',
			values,
			DocumentTemplates.DOUBLE_BRACES
		);
		String single = DocumentTemplates.mergeValues(
			'<p>{Name} gave {Amount} {Typo}</p>',
			values,
			DocumentTemplates.SINGLE_BRACES
		);
		Test.stopTest();

		Assert.areEqual('<p>{{Amount}} gave $10.00 {{Typo}} {Name}</p>', doubled, 'One pass, known tokens only.');
		Assert.areEqual('<p>{{Amount}} gave $10.00 {Typo}</p>', single, 'Single braces the same way.');
		Assert.isNull(
			DocumentTemplates.mergeValues(null, values, DocumentTemplates.SINGLE_BRACES),
			'No body, nothing.'
		);
	}
}
