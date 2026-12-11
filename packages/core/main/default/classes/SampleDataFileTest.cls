/**
 * Core's generic module sample data loader, run on a small file of saved queries
 * injected in place of a module's static resource: keys and links between records, a link that
 * does not resolve leaves its record out unless optional, the count and the removal, the
 * Warning naming what removal kept, and the batches the module seam starts; and the module hook
 * (SampleDataHook, stood in for the module catalog's): a value, a reuse, a chunked step with an
 * action around each insert, a call, and a removal entry's keep clause and around action. The
 * module files themselves are tested in their own packages (FundersSampleDataTest,
 * ProgramSampleDataTest, EventsSampleDataTest, GivingSampleDataTest, VolunteerSampleDataTest).
 */
@IsTest(testFor='ApexClass:SampleDataFile, ApexClass:SampleDataModules')
private class SampleDataFileTest {
	private static final String FILE = 'TestSampleData';

	@TestSetup
	static void makeAdmin() {
		TestUsers.adminWithInstalledModules();
	}

	private static void injectFile() {
		SampleDataFile.filesByName.put(
			FILE,
			(Map<String, Object>) JSON.deserializeUntyped(
				'{"module": "Testing", "countLabel": "Queries",' +
					' "count": {"object": "Saved_Query__c", "where": "Name LIKE \'Sample %\'"},' +
					' "steps": [' +
					'  {"object": "Saved_Query__c", "records": [' +
					'   {"key": "first", "Name": "Sample first", "Object_Name__c": "Contact", "Sample_Data__c": true}]},' +
					'  {"object": "Saved_Query__c", "records": [' +
					'   {"Name": "Sample second", "Object_Name__c": {"ref": "first"},' +
					'    "Query_JSON__c": {"currentUser": true}, "Sample_Data__c": true},' +
					'   {"Name": "Sample skipped", "Object_Name__c": {"ref": "nowhere"}, "Sample_Data__c": true},' +
					'   {"Name": "Sample optional", "Object_Name__c": {"sample": "H999-9", "optional": true},' +
					'    "Sample_Data__c": true}]},' +
					'  {"object": "No_Such_Object__c", "records": [{"Name": "x"}]}],' +
					' "remove": [{"object": "Saved_Query__c", "where": "Sample_Data__c = TRUE AND Name LIKE \'Sample %\'"}]}'
			)
		);
	}

	private static void loadEverything() {
		SampleDataFile.LoadStages stages = new SampleDataFile.LoadStages(FILE);
		for (Integer stage = 0; stage < stages.stageCount(); stage++) {
			stages.runStage(stage);
		}
	}

	@IsTest
	static void theFileLoadsInOrderWithItsLinks() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			injectFile();

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Map<String, Saved_Query__c> byName = new Map<String, Saved_Query__c>();
			for (Saved_Query__c row : [
				SELECT Id, Name, Object_Name__c, Query_JSON__c
				FROM Saved_Query__c
			]) {
				byName.put(row.Name, row);
			}
			Assert.areEqual(3, byName.size(), 'The record with an unresolved link is left out');
			Assert.areEqual(
				(String) byName.get('Sample first').Id,
				byName.get('Sample second').Object_Name__c,
				'A ref is the Id of the record of that key'
			);
			Assert.areEqual(UserInfo.getUserId(), byName.get('Sample second').Query_JSON__c);
			Assert.isNull(byName.get('Sample optional').Object_Name__c, 'An optional link is blank');

			SampleDataModule module = SampleDataFile.find(FILE);
			Assert.areEqual('Testing', module.moduleName());
			Assert.areEqual('Queries', module.countLabel());
			Assert.areEqual(3, module.countLoaded(), 'The card counts the file\'s count query');
			Assert.isTrue(module.hasSampleRecords());
		}
	}

	@IsTest
	static void theRemovalDeletesInChunksAndNamesWhatItKept() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			injectFile();
			loadEverything();
			SampleDataFile.removeChunkSize = 2;
			SampleDataFile.RemoveStages stages = new SampleDataFile.RemoveStages(FILE);
			Integer stageCount = stages.stageCount();

			Test.startTest();
			for (Integer stage = 0; stage < stageCount; stage++) {
				stages.runStage(stage);
			}
			Test.stopTest();

			Assert.areEqual(3, stageCount, 'Three rows in chunks of two, and one spare stage');
			Assert.areEqual(0, [SELECT COUNT() FROM Saved_Query__c], 'Every sample row went');
			Assert.isFalse(SampleDataFile.find(FILE).hasSampleRecords());

			Saved_Query__c kept = new Saved_Query__c(Name = 'Sample kept', Object_Name__c = 'Contact');
			insert kept;
			String message = SampleDataFile.logKept(
				'Testing',
				new Map<Id, String>{ kept.Id => 'Saved_Query__c' },
				new Map<Id, String>{ kept.Id => 'A record of yours points at it' }
			);
			Assert.isTrue(
				message.contains('Sample kept: A record of yours points at it'),
				'The Warning names the kept record and the reason the delete was refused'
			);
			// The entry travels as a platform event; after stopTest it must be delivered.
			Test.getEventBus().deliver();
			Assert.areEqual(1, [SELECT COUNT() FROM Error_Log__c WHERE Context__c = 'SampleDataFile']);
			Assert.isNull(SampleDataFile.logKept('Testing', new Map<Id, String>(), null));
		}
	}

	@IsTest
	static void aFindNamesARecordAnotherSetLoaded() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			insert new Saved_Query__c(Name = 'Loaded earlier', Object_Name__c = 'Contact');
			SampleDataFile.filesByName.put(
				'FindSampleData',
				(Map<String, Object>) JSON.deserializeUntyped(
					'{"module": "Finding", "steps": [{"object": "Saved_Query__c", "records": [' +
						' {"Name": "Sample found", "Object_Name__c":' +
						'  {"find": "Saved_Query__c", "where": "Name = \'Loaded earlier\'"}},' +
						' {"Name": "Sample not found", "Object_Name__c":' +
						'  {"find": "Saved_Query__c", "where": "Name = \'Nowhere\'"}},' +
						' {"Name": "Sample not installed", "Object_Name__c":' +
						'  {"find": "No_Such_Object__c", "where": "Name = \'x\'", "optional": true}}]}]}'
				)
			);

			Test.startTest();
			new SampleDataFile.LoadStages('FindSampleData').runStage(0);
			Test.stopTest();

			Map<String, Saved_Query__c> byName = new Map<String, Saved_Query__c>();
			for (Saved_Query__c row : [SELECT Name, Object_Name__c FROM Saved_Query__c]) {
				byName.put(row.Name, row);
			}
			Assert.areEqual(
				(String) [SELECT Id FROM Saved_Query__c WHERE Name = 'Loaded earlier'].Id,
				byName.get('Sample found').Object_Name__c,
				'A find is the Id of the record the clause matches'
			);
			Assert.isFalse(byName.containsKey('Sample not found'), 'No match leaves it out');
			Assert.isNull(
				byName.get('Sample not installed').Object_Name__c,
				'An optional find of an object not installed is blank'
			);
		}
	}

	@IsTest
	static void theSeamStartsCoresBatchesAndAMissingFileIsNoModule() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			injectFile();
			Assert.isNull(SampleDataFile.find('NoSuchSampleData'), 'Not installed, no module');
			Assert.areEqual(FILE + '.load', new SampleDataFile.LoadStages(FILE).name());
			Assert.areEqual(FILE + '.remove', new SampleDataFile.RemoveStages(FILE).name());

			Test.startTest();
			SampleDataFile.find(FILE).enqueueLoad();
			SampleDataFile.find(FILE).enqueueRemove();
			new SampleDataFile.LoadStages(FILE).finish();
			new SampleDataFile.RemoveStages(FILE).finish();
			Test.stopTest();

			Assert.isTrue(
				[
					SELECT COUNT()
					FROM AsyncApexJob
					WHERE ApexClass.Name IN ('SampleDataStageBatch', 'SampleDataRemoveBatch')
				] >= 2,
				'Both run in Core\'s batches'
			);
		}
	}

	@IsTest
	// runs-as: deploying user (reads one setting through SettingsService, no records or access)
	static void aStepRunsOnlyWhileItsSettingIsOn() {
		Assert.isTrue(
			SampleDataFile.settingAllows(new Map<String, Object>()),
			'A step without whenSetting always runs'
		);
		Assert.isFalse(
			SampleDataFile.settingAllows(
				new Map<String, Object>{
					'whenSetting' => new Map<String, Object>{
						'object' => 'BarnCRM_Settings__c',
						'field' => 'No_Such_Setting__c'
					}
				}
			),
			'A setting that cannot be read counts as off, so the step is skipped'
		);
	}

	/** Each hook call this transaction, as `action:input`, with a list input written `list`. */
	private static List<String> hookCalls = new List<String>();

	/** What the `own` action answers: the record a `reuse` stands for. */
	private static Id ownRecordId;

	/** The module's hook, standing in for one a module registers in its catalog row. */
	private class RecordingHook implements SampleDataHook {
		public Object run(String action, Object input) {
			Boolean many = input instanceof List<SObject> || input instanceof List<Id>;
			hookCalls.add(action + ':' + (input == null ? 'null' : many ? 'list' : String.valueOf(input)));
			if (action == 'own') {
				return ownRecordId;
			}
			return action == 'echo' ? input : null;
		}
	}

	private static void useHook() {
		ModuleExtensions.stubForTest(SampleDataHook.class, 'Testing', new RecordingHook(), true);
	}

	@IsTest
	static void aChunkedStepWithHooksLoadsAChunkPerStage() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			Saved_Query__c own = new Saved_Query__c(Name = 'Own query', Object_Name__c = 'Contact');
			insert own;
			ownRecordId = own.Id;
			useHook();
			SampleDataFile.useForTest(
				'HookSampleData',
				'{"module": "Testing", "steps": [' +
					' {"object": "Saved_Query__c", "records": [' +
					'  {"key": "own", "reuse": {"hook": "own"}, "Name": "Sample never", "Object_Name__c": "Contact"},' +
					'  {"key": "made", "reuse": {"hook": "nothing"}, "Name": "Sample made", "Object_Name__c": "Contact",' +
					'   "Sample_Data__c": true}]},' +
					' {"object": "Saved_Query__c", "chunk": 2, "around": "wrap", "records": [' +
					'  {"Name": "Sample a", "Object_Name__c": {"ref": "own"}, "Sample_Data__c": true},' +
					'  {"Name": "Sample b", "Object_Name__c": {"ref": "made"}, "Sample_Data__c": true},' +
					'  {"Name": "Sample c", "Object_Name__c": {"hook": "echo", "input": "Account"}, "Sample_Data__c": true},' +
					'  {"Name": "Sample skipped", "Object_Name__c": {"hook": "nothing"}, "Sample_Data__c": true},' +
					'  {"Name": "Sample blank", "Object_Name__c": {"hook": "nothing", "optional": true},' +
					'   "Sample_Data__c": true}]},' +
					' {"call": "settle"}]}'
			);
			SampleDataFile.LoadStages stages = new SampleDataFile.LoadStages('HookSampleData');

			Test.startTest();
			Integer stageCount = stages.stageCount();
			for (Integer stage = 0; stage < stageCount; stage++) {
				stages.runStage(stage);
			}
			Test.stopTest();

			Assert.areEqual(5, stageCount, 'One stage, three chunks of two, and the call');
			Map<String, Saved_Query__c> byName = new Map<String, Saved_Query__c>();
			for (Saved_Query__c row : [SELECT Name, Object_Name__c FROM Saved_Query__c]) {
				byName.put(row.Name, row);
			}
			Assert.isFalse(byName.containsKey('Sample never'), 'A record the hook names is reused, not inserted');
			Assert.areEqual((String) own.Id, byName.get('Sample a').Object_Name__c, 'Its key is the reused record');
			Assert.areEqual(
				(String) byName.get('Sample made').Id,
				byName.get('Sample b').Object_Name__c,
				'A reuse the hook does not answer inserts the record, and a later chunk points at it'
			);
			Assert.areEqual('Account', byName.get('Sample c').Object_Name__c, 'A value is the hook\'s answer');
			Assert.isFalse(byName.containsKey('Sample skipped'), 'A hook with no answer leaves the record out');
			Assert.isNull(byName.get('Sample blank').Object_Name__c, 'Unless the value is optional');
			Assert.areEqual(
				new List<String>{
					'own:null',
					'nothing:null',
					'wrap:list',
					'wrap:null',
					'echo:Account',
					'nothing:null',
					'wrap:list',
					'wrap:null',
					'nothing:null',
					'wrap:list',
					'wrap:null',
					'settle:null'
				},
				hookCalls,
				'The hook runs around each chunk\'s insert, once per value, and for the call'
			);
		}
	}

	@IsTest
	static void aKeepClauseKeepsAndNamesRowsAndTheHookRunsAroundEachChunk() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			insert new List<Saved_Query__c>{
				new Saved_Query__c(Name = 'Sample keep', Object_Name__c = 'Contact', Sample_Data__c = true),
				new Saved_Query__c(Name = 'Sample go 1', Object_Name__c = 'Contact', Sample_Data__c = true),
				new Saved_Query__c(Name = 'Sample go 2', Object_Name__c = 'Contact', Sample_Data__c = true)
			};
			useHook();
			SampleDataFile.useForTest(
				'KeepSampleData',
				'{"module": "Testing", "remove": [{"object": "Saved_Query__c", "where": "Sample_Data__c = TRUE",' +
				' "chunk": 5, "around": "wrap", "keep": [{"where": "Name = \'Sample keep\'", "reason": "Yours needs it."}]}]}'
			);
			SampleDataFile.removeChunkSize = 1;
			SampleDataFile.RemoveStages stages = new SampleDataFile.RemoveStages('KeepSampleData');

			Test.startTest();
			Integer stageCount = stages.stageCount();
			for (Integer stage = 0; stage < stageCount; stage++) {
				stages.runStage(stage);
			}
			stages.finish();
			Test.getEventBus().deliver();
			Test.stopTest();

			Assert.areEqual(4, stageCount, 'Three rows a chunk each (the entry\'s own is larger), and a spare');
			Assert.areEqual(
				'Sample keep',
				[SELECT Name FROM Saved_Query__c].Name,
				'The row the clause names is kept; the rest went'
			);
			Assert.areEqual(new List<String>{ 'wrap:list', 'wrap:null', 'wrap:list', 'wrap:null' }, hookCalls);
			Error_Log__c warning = [SELECT Message__c FROM Error_Log__c WHERE Context__c = 'SampleDataFile'];
			Assert.isTrue(warning.Message__c.contains('Sample keep: Yours needs it.'), warning.Message__c);
			Assert.isTrue(SampleDataFile.find('KeepSampleData').hasSampleRecords(), 'The kept row still counts');
		}
	}

	@IsTest
	static void theCountIsZeroWhenItsClauseCannotBeRead() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			SampleDataFile.useForTest(
				'UnreadableSampleData',
				'{"module": "Testing", "count": {"object": "No_Such_Object__c", "where": "Sample_Data__c = TRUE"},' +
				' "remove": [{"object": "Saved_Query__c", "where": "No_Such_Field__c = TRUE"}]}'
			);
			SampleDataFile file = SampleDataFile.find('UnreadableSampleData');

			Assert.areEqual(0, file.countLoaded(), 'An object that is not there counts none');
			Assert.isFalse(file.hasSampleRecords(), 'A clause the person cannot run counts none, not an error');
		}
	}

	@IsTest
	// runs-as: deploying user (counts queries against static resources, read in system mode)
	static void preloadReadsEveryFileInOneQuery() {
		Integer before = Limits.getQueries();
		SampleDataFile.preload(new List<String>{ 'NoSuchSampleDataA', 'NoSuchSampleDataB' });
		Assert.areEqual(1, Limits.getQueries() - before, 'One query for both names');
		Assert.isNull(SampleDataFile.find('NoSuchSampleDataA'), 'No such file');
		Assert.areEqual(1, Limits.getQueries() - before, 'find reads what preload read');
	}
}
