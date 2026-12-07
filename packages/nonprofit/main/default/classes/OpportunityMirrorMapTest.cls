/**
 * Extra fields the Opportunity mirror copies through a saved map: a gift field with steps and a fixed value are copied, a field the mirror writes itself is never
 * replaced, a change to a field the map reads copies again, and a name that finds no usable map
 * copies nothing extra.
 *
 * Opportunity is read only through dynamic queries, so this class compiles where Opportunity does
 * not exist; there each test stops once it has checked that the map reads as empty.
 */
@IsTest(
	testFor='ApexClass:OpportunityMirrorMap, ApexClass:OpportunityMirrorContext, ApexClass:GivingWhereUsedExtension'
)
private class OpportunityMirrorMapTest {
	private static final String MAP_NAME = 'Gift extras';

	// The mirror is on with the map the setup made: a store value lasts one transaction, so it is
	// put here, for every test.
	static {
		List<Saved_Transform__c> maps = [SELECT Id FROM Saved_Transform__c WHERE Name = :MAP_NAME LIMIT 1];
		useMap(maps.isEmpty() ? null : maps[0].Id);
	}

	private static void useMap(Id mapId) {
		ModuleSettings.setForTest(
			'Mirror_Opportunity_Mirror_Direction',
			OpportunityMirrorService.GIFTS_TO_OPPORTUNITIES
		);
		ModuleSettings.setForTest('Mirror_Opportunity_Mirror_Map', mapId == null ? null : String.valueOf(mapId));
	}

	@TestSetup
	static void setup() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.ensureDefaultFund();
			GivingTestDataFactory.insertHouseholdContact('The Garcia Household', 'Luis', 'Garcia');
			Saved_Transform__c chosen = new Saved_Transform__c(
				Name = MAP_NAME,
				Kind__c = 'Map',
				Object_Name__c = 'Opportunity',
				Definition_JSON__c = JSON.serialize(
					new Map<String, Object>{
						'version' => 4,
						'from' => new Map<String, Object>{ 'kind' => 'record', 'object' => 'Gift__c' },
						'to' => new Map<String, Object>{ 'kind' => 'record', 'object' => 'Opportunity' },
						'columns' => new List<Object>{
							new Map<String, Object>{
								'source' => 'Payment_Reference__c',
								'target' => 'Record.Description',
								'transforms' => new List<Object>{ new Map<String, Object>{ 'op' => 'upper' } }
							},
							new Map<String, Object>{ 'value' => 'Mirrored', 'target' => 'Record.NextStep' },
							new Map<String, Object>{ 'value' => '1', 'target' => 'Record.Amount' }
						},
						'defaults' => new List<Object>{
							new Map<String, Object>{ 'target' => 'Record.Description', 'value' => 'none' }
						}
					}
				)
			);
			insert chosen;
		}
		// Maria saves the gifts: the map copies only to Opportunity fields she can edit, so she is
		// an administrator on the running user's profile.
		TestDataFactory.createUserOnTheRunningUsersProfile(
			'Maria',
			new List<String>{ 'BarnCRM_Admin', 'Fundraising_Admin', 'Salesforce_Records_Sync' }
		);
	}

	private static User maria() {
		return TestUsers.fromSetup('Maria');
	}

	private static Gift__c gift(String reference) {
		Contact luis = [SELECT Id FROM Contact WHERE LastName = 'Garcia' LIMIT 1];
		Gift__c gift = GivingTestDataFactory.buildGift(luis.Id, 25);
		gift.Gift_Date__c = Date.newInstance(2026, 9, 20);
		gift.Payment_Reference__c = reference;
		return gift;
	}

	private static SObject opportunityOf(Id giftId) {
		// System mode, as the other mirror tests read it: only the sync identity's set opens the link field.
		Gift__c saved = [SELECT Opportunity_Id__c FROM Gift__c WHERE Id = :giftId WITH SYSTEM_MODE];
		Id opportunityId = saved.Opportunity_Id__c;
		return Database.queryWithBinds(
			'SELECT Amount, Description, NextStep FROM ' +
				OpportunityMirrorService.opportunityType().getDescribe().getName() +
				' WHERE Id = :opportunityId',
			new Map<String, Object>{ 'opportunityId' => opportunityId },
			AccessLevel.SYSTEM_MODE
		)[0];
	}

	@IsTest
	static void copiesTheMapsFieldsWithStepsAndNeverReplacesTheMirrorsOwn() {
		System.runAs(maria()) {
			if (OpportunityMirrorService.opportunityType() == null) {
				System.Assert.isTrue(OpportunityMirrorMap.current().targetFields().isEmpty(), 'Nothing to copy to');
				return;
			}
			System.Assert.areEqual(
				new List<String>{ 'Description', 'NextStep' },
				OpportunityMirrorMap.current().targetFields(),
				'Amount stays the mirror own field'
			);
			Gift__c saved = gift('chk-101');
			insert saved;

			SObject opportunity = opportunityOf(saved.Id);
			System.Assert.areEqual('CHK-101', opportunity.get('Description'), 'From the gift, with its step');
			System.Assert.areEqual('Mirrored', opportunity.get('NextStep'), 'A fixed value');
			System.Assert.areEqual(25, ((Decimal) opportunity.get('Amount')).intValue(), 'Never replaced');

			// The second save in fresh limits, as a person's next save would be: the copy waits for
			// the next run when the save has spent half its queries, and the insert above, with
			// every module's automation on gifts installed, can spend that much.
			saved.Payment_Reference__c = null;
			Test.startTest();
			update saved;
			Test.stopTest();
			List<String> logged = new List<String>();
			for (Error_Log__c entry : [SELECT Message__c FROM Error_Log__c WITH SYSTEM_MODE]) {
				logged.add(entry.Message__c);
			}
			System.Assert.areEqual(
				'none',
				opportunityOf(saved.Id).get('Description'),
				'A change to a field the map reads copies again, with When Blank, Use. Logged: ' +
				String.join(logged, ' | ')
			);
		}
	}

	@IsTest
	static void whereUsedListsTheSettingBeforeTheMapIsChanged() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Saved_Transform__c row = [SELECT Id, Name FROM Saved_Transform__c LIMIT 1];
			System.Assert.isFalse(WhereUsedService.mapUsers(row.Id, row.Name).isEmpty(), 'The mirror links it');
			System.Assert.isFalse(
				WhereUsedService.mapUsers(row.Id, 'Renamed').isEmpty(),
				'By its record ID, so a new name keeps the link'
			);
			System.Assert.isTrue(OpportunityMirrorMap.links(MAP_NAME, row.Id, MAP_NAME), 'A value stored as a name');
			System.Assert.isFalse(OpportunityMirrorMap.links(MAP_NAME, row.Id, 'Another map'));
			System.Assert.isFalse(OpportunityMirrorMap.links(UserInfo.getUserId(), row.Id, MAP_NAME));
			System.Assert.isFalse(OpportunityMirrorMap.links('', row.Id, MAP_NAME));
		}
	}

	@IsTest
	static void aNameWithoutAUsableMapCopiesNothingExtra() {
		System.runAs(maria()) {
			System.Assert.isTrue(
				new OpportunityMirrorMap('No such map').targetFields().isEmpty(),
				'No map by that name'
			);
			Saved_Transform__c row = [SELECT Id, Definition_JSON__c FROM Saved_Transform__c LIMIT 1];
			if (OpportunityMirrorService.opportunityType() != null) {
				System.Assert.isFalse(new OpportunityMirrorMap(MAP_NAME).targetFields().isEmpty(), 'Read by name');
				System.Assert.isFalse(new OpportunityMirrorMap(row.Id).targetFields().isEmpty(), 'Read by ID');
			}
			row.Definition_JSON__c = row.Definition_JSON__c.replace('"Gift__c"', '"Account"');
			update row;
			System.Assert.isTrue(
				new OpportunityMirrorMap(MAP_NAME).targetFields().isEmpty(),
				'A map from another kind of record'
			);
			System.Assert.isTrue(
				new OpportunityMirrorMap(MAP_NAME).sourceFieldsBesides(OpportunityMirrorSelector.GIFT_FIELDS).isEmpty(),
				'Reads no gift field'
			);
		}
	}
}
