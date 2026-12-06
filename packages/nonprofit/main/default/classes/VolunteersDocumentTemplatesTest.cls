/**
 * The volunteer letter templates in Core's template store: the shipped ones arrive once and
 * never overwrite an edit, one template per kind is active, and only Volunteers Admin writes
 * them while a coordinator reads them.
 */
@IsTest(testFor='ApexClass:VolunteersDocumentTemplates, ApexClass:VolunteersPostInstall')
private class VolunteersDocumentTemplatesTest {
	private static final String COORDINATOR = 'TemplateCoordinator';

	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith(VolunteersTestData.ADMIN)) {
			TestUsers.standardUserWith(
				COORDINATOR,
				new List<String>{ VolunteersTestData.CORE_STAFF, 'Volunteers_Coordinator' }
			);
			DocumentTemplates.installDefaultsDuringInstall(null);
		}
	}

	private static Document_Template__c shipped(String key) {
		return [
			SELECT Id, Body__c, Active__c
			FROM Document_Template__c
			WHERE Template_Key__c = :key
			WITH SYSTEM_MODE
		];
	}

	private static List<Document_Template__c> letters(String name, Integer count) {
		List<Document_Template__c> mine = new List<Document_Template__c>();
		for (Integer i = 0; i < count; i++) {
			mine.add(
				new Document_Template__c(
					Name = count == 1 ? name : name + ' ' + i,
					Kind__c = VolunteersDocumentTemplates.KIND_HOURS_LETTER,
					Body__c = '<p>{PersonName}</p>',
					Active__c = true
				)
			);
		}
		return mine;
	}

	@IsTest
	static void anUpgradeCopiesNothingTheOrgHasAndKeepsAnEdit() {
		List<Document_Template__c> again;
		Test.startTest();
		System.runAs(TestUsers.adminWith(VolunteersTestData.ADMIN)) {
			update new Document_Template__c(Id = shipped('Hours_Letter').Id, Body__c = '<p>Ours</p>');
			again = DocumentTemplates.installDefaultsDuringInstall(null);
		}
		Test.stopTest();

		Assert.isTrue(again.isEmpty(), 'Nothing copied twice.');
		Assert.areEqual('<p>Ours</p>', shipped('Hours_Letter').Body__c, 'The edit stays.');
		Assert.isTrue(shipped('Hours_Letter').Active__c, 'Each kind arrived active.');
		Assert.isTrue(shipped('Certificate').Active__c, 'Each kind arrived active.');
	}

	@IsTest
	static void activatingATemplateDeactivatesTheOthersOfItsKind() {
		List<Document_Template__c> mine = letters('First', 1);
		mine.addAll(letters('Second', 1));
		Test.startTest();
		System.runAs(TestUsers.adminWith(VolunteersTestData.ADMIN)) {
			insert mine;
		}
		Test.stopTest();

		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Document_Template__c
				WHERE Active__c = TRUE AND Kind__c = :VolunteersDocumentTemplates.KIND_HOURS_LETTER
				WITH SYSTEM_MODE
			],
			'One active hours letter.'
		);
		Assert.isTrue(
			[SELECT Active__c FROM Document_Template__c WHERE Name = 'Second' WITH SYSTEM_MODE].Active__c,
			'The last one saved is the active one.'
		);
		Assert.isTrue(shipped('Certificate').Active__c, 'Another kind is untouched.');
	}

	@IsTest
	static void oneActiveTemplatePerKindHoldsForA251RecordSave() {
		List<Document_Template__c> mine = letters('Bulk', 251);
		Test.startTest();
		System.runAs(TestUsers.adminWith(VolunteersTestData.ADMIN)) {
			insert mine;
		}
		Test.stopTest();

		List<Document_Template__c> active = [
			SELECT Name
			FROM Document_Template__c
			WHERE Active__c = TRUE AND Kind__c = :VolunteersDocumentTemplates.KIND_HOURS_LETTER
			WITH SYSTEM_MODE
		];
		Assert.areEqual(1, active.size(), 'One active hours letter after 251 saved active.');
		Assert.areEqual('Bulk 250', active[0].Name, 'The last one saved stays active.');
		Assert.isTrue(shipped('Certificate').Active__c, 'Another kind is untouched.');
	}

	@IsTest
	static void aCoordinatorReadsTemplatesButCannotWriteThem() {
		Integer seen;
		String refused;
		User coordinator = [SELECT Id FROM User WHERE LastName = :COORDINATOR LIMIT 1];
		Id certificate = shipped('Certificate').Id;
		Test.startTest();
		System.runAs(coordinator) {
			seen = [
				SELECT COUNT()
				FROM Document_Template__c
				WHERE Kind__c IN :VolunteersDocumentTemplates.KINDS
				WITH USER_MODE
			];
			try {
				Database.update(new Document_Template__c(Id = certificate, Body__c = 'x'), AccessLevel.USER_MODE);
			} catch (Exception denied) {
				refused = denied.getMessage();
			}
		}
		Test.stopTest();

		Assert.areEqual(2, seen, 'The coordinator reads both shipped templates.');
		Assert.isNotNull(refused, 'Only Volunteers Admin edits a template.');
	}

	@IsTest
	static void volunteersOwnsItsKindsAndOneOfEachIsActive() {
		// runs-as: deploying user (pure logic: reads constants, no DML or SOQL)
		VolunteersDocumentTemplates provider = new VolunteersDocumentTemplates();
		Assert.areEqual(VolunteersDocumentTemplates.KINDS, provider.kinds(), 'The two letter kinds.');
		Assert.areEqual(VolunteersDocumentTemplates.KINDS, provider.oneActiveKinds(), 'One active each.');
	}
}
