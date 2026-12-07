/**
 * Only a full administrator (Modify All Data, or Customize Application and Assign Permission
 * Sets) makes a recipe run as System, saves Recipe Access or chooses the integration user, and
 * Recipe Access offers no set with a system administrator's reach.
 * Casey, a Connector admin who saves keys but is not a full administrator, still builds, publishes
 * and runs BarnCRM Automation recipes.
 */
@IsTest(
	testFor='ApexClass:ConnectorConnections, ApexClass:ConnectorRecipes, ApexClass:ConnectorIdentity, ApexClass:ConnectorIntegrationUser, ApexClass:ConnectorRecipeGuard, ApexTrigger:ConnectorRecipeTrigger'
)
private class ConnectorFullAdminTest {
	private static final String STOP_STEPS = '[{"id":"end","kind":"stop","outcome":"Succeeded"}]';

	@TestSetup
	static void createTestUsers() {
		// runs-as: deploying user (creates the test users; no BarnCRM logic runs)
		TestUsers.grantAccess(
			TestUsers.adminWith(ConnectorConnections.ADMIN_SET),
			new List<String>{ 'user:CustomizeApplication', 'user:AssignPermissionSets' }
		);
		TestUsers.grantAccess(
			TestUsers.standardUserWith('Casey', new List<String>{ 'BarnCRM_Admin', ConnectorConnections.ADMIN_SET }),
			new List<String>{ 'user:CustomizeApplication' }
		);
		TestUsers.standardUser('Autopilot');
	}

	private static User dana() {
		return TestUsers.adminWith(ConnectorConnections.ADMIN_SET);
	}

	private static User made(String lastName) {
		return [
			SELECT Id
			FROM User
			WHERE LastName = :lastName AND Email LIKE '%barncrm.example.invalid'
			WITH SYSTEM_MODE
			ORDER BY CreatedDate DESC
			LIMIT 1
		];
	}

	private static String refusal(Database.SaveResult result) {
		return result.isSuccess() ? null : result.getErrors()[0].getMessage();
	}

	@IsTest
	static void caseyBuildsAutomationRecipesButIsRefusedEveryFullAdministratorStep() {
		Id autopilot = made('Autopilot').Id;
		Integration_Builder_Recipe__c danas;
		System.runAs(dana()) {
			danas = ConnectorRecipeTestData.recipe(
				'Dana System',
				ConnectorRecipeTestData.document(STOP_STEPS),
				true,
				ConnectorRecipes.RUN_AS_SYSTEM
			);
			danas.Previous_JSON__c = danas.Definition_JSON__c;
			update as user danas;
		}
		String needs = BarnHelp.text('Connector', 'Connector_Error_NeedsFullAdmin');
		System.runAs(made('Casey')) {
			ConnectorRecipeTestData.noConnections();
			ConnectorIdentity.automatedProcessOverride = autopilot;
			List<String> refused = new List<String>();

			Test.startTest();
			ConnectorRecipes.Recipe own = ConnectorRecipes.saveDraft(
				null,
				'Casey Automation',
				null,
				ConnectorRecipeTestData.document(STOP_STEPS),
				UserInfo.getUserId()
			);
			ConnectorRecipes.Recipe published = ConnectorRecipes.publish(own.id);
			for (Integer step = 0; step < 6; step++) {
				try {
					switch on step {
						when 0 {
							ConnectorRecipes.setRunAs(own.id, ConnectorRecipes.RUN_AS_SYSTEM, true);
						}
						when 1 {
							ConnectorRecipes.publish(danas.Id);
						}
						when 2 {
							ConnectorRecipes.rollBack(danas.Id);
						}
						when 3 {
							ConnectorRecipes.test(danas.Id, '{}', null, false);
						}
						when 4 {
							ConnectorIdentity.save(new List<String>());
						}
						when else {
							ConnectorIntegrationUser.choose(null);
						}
					}
					refused.add(null);
				} catch (ConnectorConnections.ConnectorException expected) {
					refused.add(expected.getMessage());
				}
			}
			String madeSystem = refusal(
				Database.update(
					new Integration_Builder_Recipe__c(Id = own.id, Run_As__c = ConnectorRecipes.RUN_AS_SYSTEM),
					false,
					AccessLevel.USER_MODE
				)
			);
			// A real change of steps: the platform trims trailing spaces before a trigger sees them.
			String editedSystem = refusal(
				Database.update(
					new Integration_Builder_Recipe__c(
						Id = danas.Id,
						Definition_JSON__c = ConnectorRecipeTestData.document(
							'[{"id":"other","kind":"stop","outcome":"Succeeded"}]'
						)
					),
					false,
					AccessLevel.USER_MODE
				)
			);
			ConnectorRecipes.Recipe lowered = ConnectorRecipes.setRunAs(
				danas.Id,
				ConnectorRecipes.RUN_AS_AUTOMATION,
				false
			);
			ConnectorRecipes.RecipesPage page = ConnectorRecipes.page();
			ConnectorIntegrationUser.View card = ConnectorIntegrationUser.view();
			Test.stopTest();

			Assert.areEqual(ConnectorRunStore.ACTIVE, published.status, 'Casey publishes BarnCRM Automation.');
			Assert.areEqual(
				new List<String>{ needs, needs, needs, needs, needs, needs },
				refused,
				'System, its Publish, Roll Back and Test, Recipe Access and Integration User need a full administrator.'
			);
			Assert.areEqual(needs, madeSystem, 'The API cannot make a recipe System either.');
			Assert.areEqual(needs, editedSystem, 'Nor change what a System recipe runs.');
			Assert.areEqual(ConnectorRecipes.RUN_AS_AUTOMATION, lowered.runAs, 'Taking System away is allowed.');
			Assert.isFalse(ConnectorConnections.isFullAdmin());
			Assert.isTrue(page.canManage);
			Assert.isFalse(page.fullAdmin, 'The page holds System back.');
			Assert.isFalse(card.canChoose, 'The Integration User card is read only.');
		}
	}

	@IsTest
	static void danaIsAFullAdministratorAndRecipeAccessOffersNoAdministratorSet() {
		User dana = dana();
		Id identity = made('Autopilot').Id;
		// The set the test gave Dana grants Assign Permission Sets, so it is not offered.
		Id reachSet = [
			SELECT PermissionSetId
			FROM PermissionSetAssignment
			WHERE
				AssigneeId = :dana.Id
				AND PermissionSet.IsOwnedByProfile = FALSE
				AND PermissionSet.PermissionsAssignPermissionSets = TRUE
			WITH SYSTEM_MODE
			LIMIT 1
		]
		.PermissionSetId;
		System.runAs(dana) {
			ConnectorRecipeTestData.noConnections();
			ConnectorIdentity.automatedProcessOverride = identity;

			Test.startTest();
			ConnectorIdentity.Access before = ConnectorIdentity.access();
			String refused;
			try {
				ConnectorIdentity.save(new List<String>{ reachSet });
			} catch (ConnectorConnections.ConnectorException expected) {
				refused = expected.getMessage();
			}
			String coreAdmin;
			for (ConnectorIdentity.Choice choice : before.choices) {
				coreAdmin = choice.name == 'BarnCRM_Admin' ? choice.id : coreAdmin;
			}
			ConnectorIdentity.Access saved = ConnectorIdentity.save(new List<String>{ coreAdmin });
			Boolean pageAllows = ConnectorRecipes.page().fullAdmin;
			Test.stopTest();

			Assert.isTrue(ConnectorConnections.isFullAdmin(), 'Customize Application and Assign Permission Sets.');
			Assert.isTrue(pageAllows);
			Assert.isNotNull(coreAdmin, 'BarnCRM Admin is still offered.');
			Set<Id> offered = new Set<Id>();
			for (ConnectorIdentity.Choice choice : before.choices) {
				offered.add(Id.valueOf(choice.id));
			}
			Assert.isFalse(offered.contains(reachSet), 'A set with an administrator reach is not offered.');
			// Read from the org, not by name: a packaged BarnCRM Access Manager holds no user
			// permissions, so it is offered there and held back in a source org.
			Assert.areEqual(
				0,
				[
					SELECT COUNT()
					FROM PermissionSet
					WHERE
						Id IN :offered
						AND (PermissionsAssignPermissionSets = TRUE
						OR PermissionsManageUsers = TRUE
						OR PermissionsModifyAllData = TRUE)
					WITH SYSTEM_MODE
				],
				'Assign Permission Sets is not offered.'
			);
			Assert.areEqual(BarnHelp.text('Connector', 'Connector_Access_Unknown'), refused);
			Assert.isTrue(saved.saved, 'A full administrator saves Recipe Access.');
		}
	}
}
