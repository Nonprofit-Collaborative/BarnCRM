/**
 * PublicSites: the org's own active Salesforce Sites are read as they are, whatever this org has,
 * each with its name and guest user, its address without a trailing slash, and read once a
 * transaction; a test's Sites stand in for them.
 */
@IsTest(testFor='ApexClass:PublicSites')
private class PublicSitesTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void readsTheOrgsActiveSitesOnce() {
		System.runAs(TestUsers.admin()) {
			Integer expected = [
				SELECT COUNT()
				FROM Site
				WHERE Status = 'Active' AND SiteType = 'Visualforce'
				WITH SYSTEM_MODE
			];

			Test.startTest();
			List<PublicSites.SiteInfo> sites = PublicSites.active();
			Integer queriesAfterFirst = Limits.getQueries();
			List<PublicSites.SiteInfo> again = PublicSites.active();
			List<String> urls = PublicSites.activeSiteUrls();
			Set<Id> guests = PublicSites.guestUserIds();
			Integer queriesAfterAll = Limits.getQueries();
			Test.stopTest();

			Assert.areEqual(Math.min(expected, 50), sites.size(), 'Every active Site, up to 50');
			Assert.areEqual(queriesAfterFirst, queriesAfterAll, 'Read once a transaction');
			Assert.areEqual(sites, again, 'The same answer');
			Assert.isTrue(guests.size() <= sites.size(), 'At most one guest user a Site');
			Integer withAddress = 0;
			for (PublicSites.SiteInfo site : sites) {
				Assert.isNotNull(site.siteId, 'Each Site is named by its id');
				Assert.isNotNull(site.name, 'And its label');
				if (site.url != null) {
					withAddress++;
					Assert.isFalse(site.url.endsWith('/'), 'No trailing slash: ' + site.url);
					Assert.isTrue(urls.contains(site.url), 'Its address is offered for links');
				}
			}
			Assert.areEqual(withAddress, urls.size(), 'Only Sites with an address give one');
		}
	}

	@IsTest
	static void aSiteWithoutAnAddressGivesNoLinkAndATestCanStandIn() {
		// runs-as: deploying user (pure logic over in-memory Site details, no DML or SOQL)
		PublicSites.SiteInfo withUrl = new PublicSites.SiteInfo();
		withUrl.name = 'Volunteer Forms';
		withUrl.url = 'https://example.my.salesforce-sites.com/forms';
		withUrl.guestUserId = UserInfo.getUserId();
		PublicSites.SiteInfo withoutUrl = new PublicSites.SiteInfo();
		withoutUrl.name = 'Not Published';
		PublicSites.setSitesForTest(new List<PublicSites.SiteInfo>{ withUrl, withoutUrl });

		Assert.areEqual(
			new List<String>{ 'https://example.my.salesforce-sites.com/forms' },
			PublicSites.activeSiteUrls()
		);
		Assert.areEqual(new Set<Id>{ UserInfo.getUserId() }, PublicSites.guestUserIds(), 'Only Sites with a guest');
		Assert.areEqual(
			'Volunteer Forms (https://example.my.salesforce-sites.com/forms), Not Published',
			PublicSites.summary()
		);
	}

	@IsTest
	static void eachSiteGetsTheAddressItsDetailGivesByEitherFormOfItsId() {
		// runs-as: deploying user (pure logic over in-memory Site rows, no DML or SOQL)
		Site shortKeyed = site('0DM000000000001', 'Volunteer Forms');
		Site longKeyed = site('0DM000000000002', 'Event Sign-Up');
		Site unpublished = site('0DM000000000003', 'Not Published');
		List<Site> sites = new List<Site>{ shortKeyed, longKeyed, unpublished };
		List<SiteDetail> details = new List<SiteDetail>{
			detail(String.valueOf(shortKeyed.Id).left(15), 'https://one.example.org/forms/'),
			detail(String.valueOf(longKeyed.Id), 'https://two.example.org')
		};

		Set<String> asked = PublicSites.durableIdsOf(sites);
		List<PublicSites.SiteInfo> infos = PublicSites.fromRows(sites, details);

		Assert.areEqual(6, asked.size(), 'Each Site asked by its 15 and its 18 character id');
		Assert.isTrue(asked.contains(String.valueOf(longKeyed.Id)), 'The long form');
		Assert.isTrue(asked.contains(String.valueOf(longKeyed.Id).left(15)), 'The short form');
		Assert.areEqual(3, infos.size(), 'Every Site, in the order given');
		Assert.areEqual('https://one.example.org/forms', infos[0].url, 'No trailing slash');
		Assert.areEqual('Volunteer Forms', infos[0].name, 'Named by its label');
		Assert.areEqual(UserInfo.getUserId(), infos[0].guestUserId, 'With its guest user');
		Assert.areEqual('https://two.example.org', infos[1].url, 'Found by its long id too');
		Assert.isNull(infos[2].url, 'A Site with no detail has no address');
		Assert.areEqual(unpublished.Id, infos[2].siteId, 'But is still listed');
	}

	private static Site site(String shortId, String label) {
		return (Site) JSON.deserialize(
			JSON.serialize(
				new Map<String, Object>{
					'attributes' => new Map<String, Object>{ 'type' => 'Site' },
					'Id' => Id.valueOf(shortId),
					'MasterLabel' => label,
					'GuestUserId' => UserInfo.getUserId()
				}
			),
			Site.class
		);
	}

	private static SiteDetail detail(String durableId, String secureUrl) {
		return (SiteDetail) JSON.deserialize(
			JSON.serialize(
				new Map<String, Object>{
					'attributes' => new Map<String, Object>{ 'type' => 'SiteDetail' },
					'DurableId' => durableId,
					'SecureUrl' => secureUrl
				}
			),
			SiteDetail.class
		);
	}
}
