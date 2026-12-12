/**
 * Test data for the import framework: a template, a batch, and staged rows.
 *
 * Test only, and namespace accessible for the same reason `TestDataFactory` is:
 * the Giving package's own import tests will need to build a batch without duplicating this.
 */
@IsTest
@NamespaceAccessible
public class ImportTestDataFactory {
	/** The mapping the shipped generic contact list starts with, as a document. */
	@NamespaceAccessible
	public static String donorMapping() {
		ImportMapping mapping = new ImportMapping();
		mapping.columns.add(new ImportMapping.Column('First Name', 'Contact1.FirstName'));
		mapping.columns.add(new ImportMapping.Column('Last Name', 'Contact1.LastName'));
		mapping.columns.add(new ImportMapping.Column('Email', 'Contact1.Email'));
		mapping.columns.add(new ImportMapping.Column('City', 'Contact1.MailingCity'));
		mapping.columns.add(new ImportMapping.Column('Organization', 'Organization.Name'));
		return mapping.serialize();
	}

	/** A saved, active template using the given mapping and rule. */
	@NamespaceAccessible
	public static Import_Template__c template(String mappingDocument, String matchingRule) {
		Import_Template__c template = new Import_Template__c(
			Name = 'Test contact list',
			Template_Key__c = 'test_donor_list_' + String.valueOf(Math.abs(Crypto.getRandomInteger())),
			Column_Mapping_JSON__c = mappingDocument,
			Default_Values_JSON__c = '{"version":1,"defaults":[]}',
			Matching_Rule__c = ImportTemplateService.normalizedRule(matchingRule),
			Person_Mode__c = ImportTemplateService.PERSON_MODE_CONTACTS,
			Is_Package_Default__c = false,
			Is_Recurring__c = false,
			Active__c = true
		);
		insert template;
		return template;
	}

	/**
	 * Saves one part of a template the way the wizard does, through `saveUpload`, sending the
	 * template's stored mapping and rule with it. Tests that check one part use these.
	 */
	@NamespaceAccessible
	public static Import_Template__c saveMapping(Id templateId, String mapping, String rule) {
		ImportTemplateService.UploadChoices choices = new ImportTemplateService.UploadChoices();
		choices.mappingDocument = mapping;
		choices.matchingRule = rule;
		return ImportTemplateService.saveUpload(templateId, choices);
	}

	/** As `saveMapping`, saving the load choices. */
	public static Import_Template__c saveLoad(Id templateId, ImportTemplateService.LoadChoices load) {
		ImportTemplateService.UploadChoices choices = stored(templateId);
		choices.load = load;
		return ImportTemplateService.saveUpload(templateId, choices);
	}

	/** As `saveMapping`, saving the matching choices; their person rule is the template's. */
	public static Import_Template__c saveMatching(Id templateId, ImportTemplateService.MatchingChoices matching) {
		ImportTemplateService.UploadChoices choices = stored(templateId);
		choices.matchingRule = matching == null ? null : matching.personRule;
		choices.matching = matching == null ? new ImportTemplateService.MatchingChoices() : matching;
		return ImportTemplateService.saveUpload(templateId, choices);
	}

	/** As `saveMapping`, saving how gifts match scheduled payments. */
	public static Import_Template__c savePaymentMatching(
		Id templateId,
		String behaviour,
		Integer windowDays,
		Decimal tolerance
	) {
		ImportTemplateService.UploadChoices choices = stored(templateId);
		choices.savePaymentMatching = true;
		choices.paymentMatching = behaviour;
		choices.matchDateWindowDays = windowDays;
		choices.matchAmountTolerance = tolerance;
		return ImportTemplateService.saveUpload(templateId, choices);
	}

	private static ImportTemplateService.UploadChoices stored(Id templateId) {
		Import_Template__c template = [
			SELECT Column_Mapping_JSON__c, Matching_Rule__c
			FROM Import_Template__c
			WHERE Id = :templateId
		];
		ImportTemplateService.UploadChoices choices = new ImportTemplateService.UploadChoices();
		choices.mappingDocument = template.Column_Mapping_JSON__c;
		choices.matchingRule = template.Matching_Rule__c;
		return choices;
	}

	/**
	 * A batch against the given template, ready to have rows staged on it. Its rows may create
	 * organizations, so the record type for them is made one the user staging the batch can
	 * use (`AccountKindsTestData`). Tests stage batches inside `System.runAs`, as the user the
	 * import runs as; a class's static block runs as the deploying user, whose profile may
	 * give a record type the test user's does not.
	 */
	@NamespaceAccessible
	public static Data_Job__c batch(Import_Template__c template) {
		AccountKindsTestData.useRecordTypeTheUserCanUse();
		Data_Job__c batch = new Data_Job__c(
			Import_Template__c = template.Id,
			File_Name__c = 'donors.csv',
			Status__c = ImportBatchService.STATUS_DRAFT,
			Is_Dry_Run__c = true,
			Row_Count__c = 0,
			Rows_Created__c = 0,
			Rows_Updated__c = 0,
			Rows_Matched__c = 0,
			Rows_Rejected__c = 0,
			Chunk_Size__c = 200
		);
		insert batch;
		return batch;
	}

	/**
	 * Stages rows on a batch from a list of column value maps, numbered from file row two,
	 * and returns them read back, in file order.
	 *
	 * Read back rather than returned as inserted: the inserted records carry the master
	 * detail link to the batch, which cannot be changed after insert, so a test that changed
	 * a row's status and saved the inserted record was refused for a field it never touched.
	 */
	@NamespaceAccessible
	public static List<Import_Row__c> rows(Data_Job__c batch, List<Map<String, String>> values) {
		List<Import_Row__c> staged = new List<Import_Row__c>();
		for (Integer i = 0; i < values.size(); i++) {
			staged.add(
				new Import_Row__c(
					Data_Job__c = batch.Id,
					Row_Number__c = i + 2,
					Raw_Values_JSON__c = JSON.serialize(values[i]),
					Status__c = ImportRowProcessor.STATUS_PENDING
				)
			);
		}
		insert staged;
		batch.Row_Count__c = staged.size();
		update batch;
		return reload(batch.Id);
	}

	/** One row of a generic contact list. */
	@NamespaceAccessible
	public static Map<String, String> donorRow(String firstName, String lastName, String email, String organization) {
		return new Map<String, String>{
			'First Name' => firstName,
			'Last Name' => lastName,
			'Email' => email,
			'City' => 'Portland',
			'Organization' => organization
		};
	}

	/** The staged rows of a batch, freshly read with the fields the import batch reads, in file order. */
	@NamespaceAccessible
	public static List<Import_Row__c> reload(Id batchId) {
		return [
			SELECT
				Id,
				Row_Number__c,
				Raw_Values_JSON__c,
				Status__c,
				Error_Message__c,
				Household__c,
				Contact_1__c,
				Person_1_Account__c,
				Contact_2__c,
				Person_2_Account__c,
				Organization__c,
				Gift_Id__c,
				Soft_Credit_Id__c
			FROM Import_Row__c
			WHERE Data_Job__c = :batchId
			WITH SYSTEM_MODE
			ORDER BY Row_Number__c ASC
		];
	}

	/**
	 * Runs the row processor over every staged row of a batch, freshly read, with the template's
	 * mapping: what one chunk of the import batch does.
	 *
	 * @param batch the batch whose rows are processed
	 * @param template the template the batch imports with
	 * @param dryRun true to check the rows without saving anything
	 */
	@NamespaceAccessible
	public static ImportRowProcessor.Outcome run(Data_Job__c batch, Import_Template__c template, Boolean dryRun) {
		return ImportRowProcessor.process(
			batch,
			template,
			ImportMapping.parse(template.Column_Mapping_JSON__c),
			reload(batch.Id),
			dryRun
		);
	}

	/** The rows' errors as "row number: message", joined, for an assertion message. */
	public static String rowErrors(List<Import_Row__c> rows) {
		List<String> errors = new List<String>();
		for (Import_Row__c row : rows) {
			if (row.Error_Message__c != null) {
				errors.add(row.Row_Number__c + ': ' + row.Error_Message__c);
			}
		}
		return String.join(errors, '; ');
	}
}
