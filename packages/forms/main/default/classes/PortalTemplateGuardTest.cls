/**
 * A portal is saved only by someone who could see and change its records themselves: an admin
 * with the packaged access may, a Portal Builder admin without it is told what is missing, and
 * a portal saved earlier stays as it is until its template changes or it is made Active.
 */
@IsTest(testFor='ApexClass:PortalTemplateGuard, ApexClass:PortalTemplate')
private class PortalTemplateGuardTest {
	/** Builds portals and may read BarnCRM's records, but edits none of them. */
	private static final String READER = 'PortalReader';
	/** Builds portals and holds no other BarnCRM access. */
	private static final String OUTSIDER = 'PortalOutsider';

	@TestSetup
	static void createTestUsers() {
		TestUsers.adminWith('Portal_Builder_Admin');
		TestUsers.minimumAccessUserWith(READER, new List<String>{ 'BarnCRM_Read_Only', 'Portal_Builder_Admin' });
		TestUsers.minimumAccessUserWith(OUTSIDER, new List<String>{ 'Portal_Builder_Admin' });
	}

	private static User admin() {
		return TestUsers.adminWith('Portal_Builder_Admin');
	}

	private static Portal__c portal(String status, String template) {
		return new Portal__c(
			Name = 'Guarded Portal',
			Key__c = 'guarded',
			Status__c = status,
			Access_Mode__c = 'Invited',
			Second_Factor__c = 'Off',
			Template__c = template
		);
	}

	private static String insertRefusal(Portal__c portal) {
		return refusalOf(Database.insert(portal, false, AccessLevel.USER_MODE));
	}

	private static String updateRefusal(Portal__c portal) {
		return refusalOf(Database.update(portal, false, AccessLevel.USER_MODE));
	}

	private static String refusalOf(Database.SaveResult result) {
		return result.isSuccess() ? null : result.getErrors()[0].getMessage();
	}

	private static String template(Map<String, Object> page) {
		return JSON.serialize(new Map<String, Object>{ 'schemaVersion' => 1, 'pages' => new List<Object>{ page } });
	}

	private static String personTemplate(Map<String, Object> field, List<Object> actions) {
		return template(
			new Map<String, Object>{
				'key' => 'me',
				'title' => 'Me',
				'kind' => 'person',
				'fields' => new List<Object>{ new Map<String, Object>{ 'field' => 'LastName' }, field },
				'actions' => actions
			}
		);
	}

	private static String affiliationTemplate(List<Object> actions) {
		return template(
			new Map<String, Object>{
				'key' => 'roles',
				'title' => 'My Roles',
				'kind' => 'related',
				'object' => 'Affiliation__c',
				'personField' => 'Contact__c',
				'fields' => new List<Object>{ new Map<String, Object>{ 'field' => 'Status__c' } },
				'actions' => actions
			}
		);
	}

	private static User reader() {
		return TestUsers.fromSetup(READER);
	}

	private static String affiliations() {
		return Affiliation__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural();
	}

	private static String contacts() {
		return Contact.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural();
	}

	@IsTest
	static void anAdminWithTheAccessSavesAndActivatesTheShippedTemplate() {
		System.runAs(admin()) {
			Portal__c portal = portal('Inactive', PortalTestData.template());

			Test.startTest();
			String onInsert = insertRefusal(portal);
			portal.Status__c = 'Active';
			String onActivate = updateRefusal(portal);
			Test.stopTest();

			Assert.isNull(onInsert, 'The admin can see and edit all of it: ' + onInsert);
			Assert.isNull(onActivate, 'And may open it: ' + onActivate);
		}
	}

	@IsTest
	static void anObjectTheAuthorCannotReadIsRefusedByItsLabel() {
		System.runAs(TestUsers.fromSetup(OUTSIDER)) {
			Test.startTest();
			String refused = insertRefusal(portal('Inactive', affiliationTemplate(new List<Object>())));
			Test.stopTest();

			Assert.isNotNull(refused, 'Refused while Inactive too');
			Assert.isTrue(
				refused.contains(BarnHelp.text('Portal', 'Portal_Save_GapRead', new List<Object>{ affiliations() })),
				'Names the object: ' + refused
			);
			Assert.areEqual(0, [SELECT COUNT() FROM Portal__c], 'Nothing was saved');
		}
	}

	@IsTest
	static void aFieldTheAuthorCannotReadOrEditIsRefusedByItsLabel() {
		System.runAs(reader()) {
			List<Object> fieldLabels = new List<Object>{
				Schema.SObjectType.Contact.fields.Department.getLabel(),
				contacts()
			};

			Test.startTest();
			String shown = insertRefusal(
				portal(
					'Inactive',
					personTemplate(new Map<String, Object>{ 'field' => 'Department' }, new List<Object>())
				)
			);
			String edited = insertRefusal(
				portal(
					'Inactive',
					personTemplate(
						new Map<String, Object>{ 'field' => 'Department', 'edit' => true },
						new List<Object>{ 'update' }
					)
				)
			);
			Test.stopTest();

			Assert.isNotNull(shown, 'A field shown must be readable');
			Assert.isTrue(
				shown.contains(BarnHelp.text('Portal', 'Portal_Save_GapReadField', fieldLabels)),
				'Names the field: ' + shown
			);
			Assert.isNotNull(edited, 'A field people change must be editable');
			Assert.isTrue(
				edited.contains(BarnHelp.text('Portal', 'Portal_Save_GapEditField', fieldLabels)),
				'Names the edit: ' + edited
			);
			Assert.isTrue(
				edited.contains(BarnHelp.text('Portal', 'Portal_Save_GapEdit', new List<Object>{ contacts() })),
				'And the object the page updates: ' + edited
			);
		}
	}

	@IsTest
	static void aFilterFieldTheAuthorCannotReadIsRefused() {
		System.runAs(reader()) {
			Map<String, Object> page = (Map<String, Object>) ((List<Object>) ((Map<String, Object>) JSON.deserializeUntyped(
					personTemplate(new Map<String, Object>{ 'field' => 'FirstName' }, new List<Object>())
				))
				.get('pages'))[0];
			page.put(
				'where',
				new List<Object>{ new Map<String, Object>{ 'field' => 'Department', 'op' => 'isNotBlank' } }
			);

			Test.startTest();
			String refused = insertRefusal(portal('Inactive', template(page)));
			Test.stopTest();

			Assert.isNotNull(refused, 'A filter tells people about the field too');
			Assert.isTrue(refused.contains(Schema.SObjectType.Contact.fields.Department.getLabel()), refused);
		}
	}

	@IsTest
	static void aPageThatCreatesNeedsCreateOnTheObject() {
		System.runAs(reader()) {
			Test.startTest();
			String readOnly = insertRefusal(portal('Inactive', affiliationTemplate(new List<Object>())));
			Portal__c creating = portal('Inactive', affiliationTemplate(new List<Object>{ 'create' }));
			creating.Key__c = 'guarded-create';
			String creates = insertRefusal(creating);
			Test.stopTest();

			Assert.isNull(readOnly, 'What the author can read, the portal may show: ' + readOnly);
			Assert.isNotNull(creates, 'Create is checked');
			Assert.isTrue(
				creates.contains(BarnHelp.text('Portal', 'Portal_Save_GapCreate', new List<Object>{ affiliations() })),
				'Names the object: ' + creates
			);
		}
	}

	/** Saved by an admin earlier; the reader then looks after it. */
	@IsTest
	static void anExistingPortalIsCheckedOnlyWhenItsTemplateChangesOrItOpens() {
		User reader = reader();
		Portal__c portal = portal('Active', PortalTestData.template());
		portal.OwnerId = reader.Id;
		System.runAs(admin()) {
			insert portal;
		}
		System.runAs(reader) {
			Test.startTest();
			String otherField = updateRefusal(new Portal__c(Id = portal.Id, Session_Hours__c = 4));
			String closing = updateRefusal(new Portal__c(Id = portal.Id, Status__c = 'Inactive'));
			String opening = updateRefusal(new Portal__c(Id = portal.Id, Status__c = 'Active'));
			String template = updateRefusal(
				new Portal__c(Id = portal.Id, Template__c = PortalTestData.template().replace('My Roles', 'Roles'))
			);
			Test.stopTest();

			Assert.isNull(otherField, 'An untouched template keeps working: ' + otherField);
			Assert.isNull(closing, 'Anyone who may edit the portal may close it: ' + closing);
			Assert.isNotNull(opening, 'Opening it is checked against the person opening it');
			Assert.isNotNull(template, 'So is changing its template');
		}
	}

	/** Its objects may be there tomorrow (a module installed later), when nothing would check it. */
	@IsTest
	static void aTemplateThatCannotBeCheckedMayBeADraftAndNeverOpen() {
		System.runAs(admin()) {
			String broken = affiliationTemplate(new List<Object>()).replace('Affiliation__c', 'Not_Installed__c');
			Portal__c portal = portal('Inactive', broken);

			Test.startTest();
			String draft = insertRefusal(portal);
			portal.Status__c = 'Active';
			String opened = updateRefusal(portal);
			Test.stopTest();

			Assert.isNull(draft, 'Kept as a draft: ' + draft);
			Assert.isNotNull(opened, 'Not opened');
			Assert.isTrue(opened.contains('Page roles'), 'Says what is wrong with it: ' + opened);
		}
	}
}
