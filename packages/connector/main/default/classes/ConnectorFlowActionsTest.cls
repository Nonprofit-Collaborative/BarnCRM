/**
 * Flows use BarnCRM Integration Builder: Run a BarnCRM
 * Connector Recipe queues a run that executes as the recipe's identity, and Apply a Saved Map
 * builds and saves a record as the person running the flow.
 */
@IsTest(testFor='ApexClass:ConnectorRunRecipeAction, ApexClass:ConnectorApplyMapAction')
private class ConnectorFlowActionsTest {
	private static final String MAIL = 'flow.person@example.org';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ConnectorConnections.ADMIN_SET);
	}

	private static User admin() {
		return TestUsers.adminWith(ConnectorConnections.ADMIN_SET);
	}

	/** A BarnCRM Admin without Integration Builder's sets, so without its Manage permission. */
	private static User staff() {
		return TestUsers.admin();
	}

	/** A saved Record Finder query the running user owns: a private record only they can read. */
	private static Id ownQuery(String name) {
		Saved_Query__c query = new Saved_Query__c(Name = name, Object_Name__c = 'Contact');
		insert as user query;
		return query.Id;
	}

	private static ConnectorRunRecipeAction.Request request(String recipeName, Id recordId, List<Id> recordIds) {
		ConnectorRunRecipeAction.Request request = new ConnectorRunRecipeAction.Request();
		request.recipeName = recipeName;
		request.recordId = recordId;
		request.recordIds = recordIds;
		return request;
	}

	@IsTest
	static void aSystemRecipeRunsFromAFlowOnlyForAHolderOfManage() {
		// Only a full administrator makes a System recipe; the org's own stands for one.
		System.runAs(TestUsers.setupRunner()) {
			ConnectorRecipeTestData.recipe(
				'As System',
				ConnectorRecipeTestData.document('[{"id":"end","kind":"stop","outcome":"Succeeded"}]'),
				true,
				ConnectorRecipes.RUN_AS_SYSTEM
			);
		}
		Id theirs;
		System.runAs(admin()) {
			theirs = ownQuery('Admin Query');
		}
		List<ConnectorRunRecipeAction.Result> refused;
		System.runAs(staff()) {
			refused = ConnectorRunRecipeAction.run(
				new List<ConnectorRunRecipeAction.Request>{ request('As System', theirs, null) }
			);
		}
		List<ConnectorRunRecipeAction.Result> queued;
		System.runAs(admin()) {
			queued = ConnectorRunRecipeAction.run(
				new List<ConnectorRunRecipeAction.Request>{ request('As System', theirs, null) }
			);
		}

		Assert.isFalse(refused[0].queued, 'Refused without Manage BarnCRM Integration Builder');
		Assert.areEqual(
			BarnHelp.text('Connector', 'Connector_Flow_SystemNeedsManage', new List<Object>{ 'As System' }),
			refused[0].message,
			'Said in plain words'
		);
		Assert.isTrue(queued[0].queued, 'Queued for a holder of the permission');
		Assert.areEqual(1, [SELECT COUNT() FROM Integration_Builder_Run__c WITH SYSTEM_MODE], 'One run only');
	}

	@IsTest
	static void recordsThePersonCannotReadAreLeftOutForAnyOtherRunAs() {
		Id theirs;
		System.runAs(admin()) {
			ConnectorRecipeTestData.recipe(
				'As Automation',
				ConnectorRecipeTestData.document('[{"id":"end","kind":"stop","outcome":"Succeeded"}]'),
				true,
				ConnectorRecipes.RUN_AS_AUTOMATION
			);
			theirs = ownQuery('Admin Query');
		}
		Id mine;
		List<ConnectorRunRecipeAction.Result> results;
		System.runAs(staff()) {
			mine = ownQuery('Staff Query');
			results = ConnectorRunRecipeAction.run(
				new List<ConnectorRunRecipeAction.Request>{
					request('As Automation', theirs, new List<Id>{ mine, theirs })
				}
			);
		}

		Assert.isTrue(results[0].queued, 'Still queued');
		Assert.areEqual(
			BarnHelp.text('Connector', 'Connector_Flow_RecordsLeftOut', new List<Object>{ 2 }),
			results[0].message,
			'Says how many were left out'
		);
		Integration_Builder_Run__c run = [
			SELECT Input_JSON__c
			FROM Integration_Builder_Run__c
			WHERE Id = :results[0].runId
			WITH SYSTEM_MODE
		];
		Map<String, Object> input = (Map<String, Object>) JSON.deserializeUntyped(run.Input_JSON__c);
		Assert.isNull(input.get('recordId'), 'A record the person cannot read is left out');
		Assert.areEqual(
			new List<Object>{ String.valueOf(mine) },
			(List<Object>) input.get('recordIds'),
			'Only the record the person can read is kept'
		);
	}

	@IsTest
	static void aFlowQueuesARunOfAnActiveRecipeOnly() {
		System.runAs(admin()) {
			ConnectorRecipeTestData.recipe(
				'From Flow',
				ConnectorRecipeTestData.document('[{"id":"end","kind":"stop","outcome":"Succeeded"}]'),
				true,
				ConnectorRecipes.RUN_AS_AUTOMATION
			);
			ConnectorRecipeTestData.recipe(
				'Still Draft',
				ConnectorRecipeTestData.document('[{"id":"end","kind":"stop","outcome":"Succeeded"}]'),
				false,
				ConnectorRecipes.RUN_AS_AUTOMATION
			);
			Id mine = ownQuery('Flow Query');
			List<ConnectorRunRecipeAction.Request> requests = new List<ConnectorRunRecipeAction.Request>();
			for (String name : new List<String>{ 'From Flow', 'Still Draft', 'From Flow' }) {
				ConnectorRunRecipeAction.Request request = new ConnectorRunRecipeAction.Request();
				request.recipeName = name;
				request.recordId = mine;
				request.dataJson = '{"amount":5}';
				requests.add(request);
			}
			requests[2].dataJson = 'not json';

			Test.startTest();
			List<ConnectorRunRecipeAction.Result> results = ConnectorRunRecipeAction.run(requests);
			Test.stopTest();

			Assert.isTrue(results[0].queued);
			Integration_Builder_Run__c run = [
				SELECT Started_By__c, Ran_As__c, Input_JSON__c
				FROM Integration_Builder_Run__c
				WHERE Id = :results[0].runId
				WITH SYSTEM_MODE
			];
			Assert.areEqual('Flow', run.Started_By__c);
			Assert.areEqual(ConnectorRecipes.RUN_AS_AUTOMATION, run.Ran_As__c);
			Map<String, Object> input = (Map<String, Object>) JSON.deserializeUntyped(run.Input_JSON__c);
			Assert.areEqual(String.valueOf(mine), String.valueOf(input.get('recordId')));
			Assert.isNull(results[0].message, 'Nothing left out of a record the person can see');
			Assert.areEqual(5, ((Map<String, Object>) input.get('data')).get('amount'));
			Assert.isFalse(results[1].queued);
			Assert.areEqual(
				BarnHelp.text('Connector', 'Connector_Flow_NoRecipe', new List<Object>{ 'Still Draft' }),
				results[1].message
			);
			Assert.isFalse(results[2].queued);
			Assert.areEqual(BarnHelp.text('Connector', 'Connector_Run_ErrorInput'), results[2].message);
		}
	}

	@IsTest
	static void aSavedMapCreatesThenFindsAndUpdatesAsThePerson() {
		System.runAs(admin()) {
			ConnectorRecipeTestData.contactMap('Flow Contact');
			ConnectorRecipeTestData.bodyMap('Flow Body');
			List<ConnectorApplyMapAction.Request> requests = new List<ConnectorApplyMapAction.Request>();
			for (String name : new List<String>{ 'Flow Contact', 'Flow Contact', 'Flow Body', 'No Such Map' }) {
				ConnectorApplyMapAction.Request request = new ConnectorApplyMapAction.Request();
				request.mapName = name;
				request.dataJson = '{"last":"Flowers","mail":"' + MAIL + '"}';
				requests.add(request);
			}

			Test.startTest();
			List<ConnectorApplyMapAction.Result> results = ConnectorApplyMapAction.apply(requests);
			Test.stopTest();

			Assert.areEqual('created', results[0].action, 'Message: ' + results[0].message);
			Assert.areEqual('updated', results[1].action, 'The map matches by email.');
			Assert.areEqual(results[0].recordId, results[1].recordId);
			Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE Email = :MAIL WITH SYSTEM_MODE]);
			Assert.areEqual(BarnHelp.text('Connector', 'Connector_Flow_NotRecordMap'), results[2].message);
			Assert.areEqual(BarnHelp.text('Connector', 'Connector_Run_ErrorMapGone'), results[3].message);
		}
	}

	@IsTest
	static void aSavedMapReadsASourceRecordAndUpdatesTheRecordGiven() {
		System.runAs(admin()) {
			Contact source = TestDataFactory.person(new Contact(LastName = 'Source', Email = 'source@example.org'));
			Contact target = TestDataFactory.person(new Contact(LastName = 'Target'));
			insert as system new List<Contact>{ source, target };
			ConnectorRecipeTestData.saveMap(
				'Copy Name',
				'Contact',
				'{"version":1,"from":{"kind":"record","object":"Contact"},"to":{"kind":"record","object":"Contact"},' +
				'"columns":[{"source":"LastName","target":"LastName"}]}'
			);
			ConnectorApplyMapAction.Request request = new ConnectorApplyMapAction.Request();
			request.mapName = 'Copy Name';
			request.sourceRecordId = source.Id;
			request.targetRecordId = target.Id;

			Test.startTest();
			List<ConnectorApplyMapAction.Result> results = ConnectorApplyMapAction.apply(
				new List<ConnectorApplyMapAction.Request>{ request }
			);
			Test.stopTest();

			Assert.areEqual('updated', results[0].action, 'Message: ' + results[0].message);
			Assert.areEqual(target.Id, results[0].recordId);
			Assert.areEqual('Source', [SELECT LastName FROM Contact WHERE Id = :target.Id WITH SYSTEM_MODE].LastName);
		}
	}

	@IsTest
	static void aBulkFlowStopsBeforeTheQueryLimitAndSaysWhy() {
		System.runAs(admin()) {
			ConnectorRecipeTestData.contactMap('Flow Contact');
			List<ConnectorApplyMapAction.Request> requests = new List<ConnectorApplyMapAction.Request>();
			for (Integer i = 0; i < 120; i++) {
				ConnectorApplyMapAction.Request request = new ConnectorApplyMapAction.Request();
				request.mapName = 'Flow Contact';
				request.dataJson = '{"last":"Bulk' + i + '","mail":"bulk' + i + '@example.org"}';
				requests.add(request);
			}

			Test.startTest();
			List<ConnectorApplyMapAction.Result> results = ConnectorApplyMapAction.apply(requests);
			Integer queries = Limits.getQueries();
			Test.stopTest();

			Assert.areEqual('created', results[0].action, 'Message: ' + results[0].message);
			Assert.areEqual(
				BarnHelp.text('Connector', 'Connector_Flow_TooMany'),
				results[119].message,
				'The requests past the limit are not saved, each saying why.'
			);
			Assert.isTrue(queries <= Limits.getLimitQueries(), 'No limit was passed.');
		}
	}
}
