/**
 * How Core finds a module's Setup Assistant contributions from its catalog row.
 * A name that is not in the org, or a class that is not an extension, is treated as no module
 * at all, so the assistant still opens.
 */
@IsTest(testFor='ApexClass:SetupAssistantExtensions')
private class SetupAssistantExtensionsTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** The extensions found when one module's row names this class. */
	private static List<SetupAssistantExtension> registering(String className) {
		ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>{
			new BarnCRM_Module__mdt(DeveloperName = 'Example', Extensions__c = 'SetupAssistantExtension: ' + className)
		};
		return SetupAssistantExtensions.findAll();
	}

	@IsTest
	static void aClassThatIsNotInTheOrgIsNoExtension() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			List<SetupAssistantExtension> found = registering('NoSuchSetupAssistantExtensionC29');
			Test.stopTest();

			Assert.isTrue(found.isEmpty(), 'A module that is not installed contributes nothing');
		}
	}

	@IsTest
	static void aClassThatIsNotAnExtensionIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			// A real class with a no-argument constructor that does not implement the interface.
			List<SetupAssistantExtension> found = registering('SetupAssistantExtensions');
			Test.stopTest();

			Assert.isTrue(found.isEmpty(), 'Only a class that implements the interface is used');
		}
	}

	@IsTest
	static void aClassThatImplementsTheInterfaceIsFound() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			List<SetupAssistantExtension> found = registering('SetupAssistantTestExtension');
			Test.stopTest();

			Assert.areEqual(1, found.size(), 'An installed extension is built by its class name');
			Assert.isTrue(found[0] instanceof SetupAssistantTestExtension, 'The class named is the class built');
		}
	}

	@IsTest
	static void anOrgWithoutModulesStillAnswers() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>();

			Test.startTest();
			List<SetupAssistantExtension> all = SetupAssistantExtensions.findAll();
			Test.stopTest();

			Assert.isNotNull(all, 'Core alone gets an empty list, never null');
			Assert.isTrue(all.isEmpty(), 'No module, no extension');
		}
	}
}
