/**
 * ToolLink: the tools installed modules add to a Core page come in catalog order, and a module
 * whose provider fails is logged and left out so the page still opens.
 */
@IsTest(testFor='ApexClass:ToolLink')
private class ToolLinkTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private class TwoTools implements ToolLinkProvider {
		public List<ToolLink> toolLinks(String page) {
			if (page != ToolLink.DATA_MANAGER) {
				return null;
			}
			return new List<ToolLink>{
				new ToolLink('one', 'One', 'The first.', 'standard:record', 'Some_Tab', 'one').inGroup(null),
				new ToolLink('check', 'Check', 'Checks.', 'standard:task', 'Some_Tab', null).inGroup('check')
			};
		}
	}

	private class Failing implements ToolLinkProvider {
		public List<ToolLink> toolLinks(String page) {
			throw new IllegalArgumentException('Provider failed');
		}
	}

	@IsTest
	static void eachModulesToolsComeInCatalogOrderAndAFailingOneIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Example', new TwoTools(), true);
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Broken', new Failing(), true);

			Test.startTest();
			List<ToolLink> links = ToolLink.forPage(ToolLink.DATA_MANAGER);
			List<ToolLink> none = ToolLink.forPage(ToolLink.DUPLICATE_MATCHING);
			Test.stopTest();

			Assert.areEqual(2, links.size(), 'The failing module is left out: ' + links);
			Assert.areEqual('one', links[0].name);
			Assert.areEqual(ToolLink.GROUP_FIND_CHANGE, links[0].groupName, 'Find and Change by default');
			Assert.areEqual('check', links[1].groupName);
			Assert.isNull(links[1].panel, 'The tab opens on its first panel');
			Assert.isTrue(none.isEmpty(), 'A provider with nothing for the page adds nothing');
			Decimal occurrences = 0;
			for (Error_Log__c entry : [
				SELECT Occurrences__c
				FROM Error_Log__c
				WHERE Context__c = 'ToolLink'
				WITH SYSTEM_MODE
			]) {
				occurrences += entry.Occurrences__c == null ? 1 : entry.Occurrences__c;
			}
			Assert.areEqual(2, occurrences, 'Each failure is logged');
		}
	}

	@IsTest
	static void noModuleMeansNoTools() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Example', null, true);
			Assert.isTrue(ToolLink.forPage(ToolLink.DATA_MANAGER).isEmpty());
		}
	}

	@IsTest
	static void staffGetTheToolsAProviderOffersThem() {
		User staff = TestUsers.standardUserWith('ToolLinkStaff', new List<String>{ 'BarnCRM_Staff' });
		System.runAs(staff) {
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Example', new TwoTools(), true);
			Assert.areEqual(2, ToolLink.forPage(ToolLink.DATA_MANAGER).size());
			Assert.isTrue(DuplicateController.getToolLinks().isEmpty(), 'Nothing for Duplicate Matching');
		}
	}
}
