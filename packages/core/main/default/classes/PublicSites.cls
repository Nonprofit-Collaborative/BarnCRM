/**
 * The org's active Salesforce Sites, read once for every public feature: public forms, the
 * payment receiver and webhook receivers all sit on these Sites, so a module asks here for their
 * addresses (`active`, `activeSiteUrls`) instead of reading Sites itself. Their guest users are
 * checked in Org Checkup by `PublicSiteChecks`. Experience Cloud sites are left out.
 *
 * Site and SiteDetail are setup records with no sharing; they are read in system mode so a
 * module admin without View Setup still sees the addresses.
 */
@NamespaceAccessible
public with sharing class PublicSites {
	private static final Integer SITE_LIMIT = 50;

	/** One active Site. */
	@NamespaceAccessible
	public class SiteInfo {
		public Id siteId;
		@NamespaceAccessible
		public String name;
		/** Read by Core's Site check only (`PublicSiteChecks`). */
		public Id guestUserId;
		/** The secure base address, with no trailing slash; null when Salesforce has none. */
		@NamespaceAccessible
		public String url;

		@NamespaceAccessible
		public SiteInfo() {
			// Built by tests in every package, which cannot create a Site.
		}
	}

	/** The Sites a test reports, since a test cannot create one. */
	private static List<SiteInfo> testSites;

	private static List<SiteInfo> cached;

	/**
	 * Has a test, in any package, see these Sites instead of the org's; null reads the org's
	 * again. Does nothing outside a test.
	 */
	@NamespaceAccessible
	public static void setSitesForTest(List<SiteInfo> sites) {
		if (Test.isRunningTest()) {
			testSites = sites;
			cached = null;
		}
	}

	/** The active Salesforce Sites, by name. */
	@NamespaceAccessible
	public static List<SiteInfo> active() {
		if (testSites != null) {
			return testSites;
		}
		if (cached != null) {
			return cached;
		}
		List<Site> sites = [
			SELECT Id, Name, MasterLabel, GuestUserId
			FROM Site
			WHERE Status = 'Active' AND SiteType = 'Visualforce'
			WITH SYSTEM_MODE
			ORDER BY MasterLabel
			LIMIT :SITE_LIMIT
		];
		Set<String> durableIds = durableIdsOf(sites);
		cached = fromRows(
			sites,
			sites.isEmpty()
				? new List<SiteDetail>()
				: [
						SELECT DurableId, SecureUrl
						FROM SiteDetail
						WHERE DurableId IN :durableIds
						WITH SYSTEM_MODE
				  ]
		);
		return cached;
	}

	/** A Site's detail names it by its 15 or its 18 character id, so both are asked for. */
	@TestVisible
	private static Set<String> durableIdsOf(List<Site> sites) {
		Set<String> durableIds = new Set<String>();
		for (Site one : sites) {
			durableIds.add(String.valueOf(one.Id).left(15));
			durableIds.add(String.valueOf(one.Id));
		}
		return durableIds;
	}

	/** Each Site with its guest user and the secure address its detail gives, if any. */
	@TestVisible
	private static List<SiteInfo> fromRows(List<Site> sites, List<SiteDetail> details) {
		Map<String, String> urlByShortId = new Map<String, String>();
		for (SiteDetail detail : details) {
			urlByShortId.put(detail.DurableId.left(15), detail.SecureUrl);
		}
		List<SiteInfo> result = new List<SiteInfo>();
		for (Site one : sites) {
			SiteInfo info = new SiteInfo();
			info.siteId = one.Id;
			info.name = one.MasterLabel;
			info.guestUserId = one.GuestUserId;
			String url = urlByShortId.get(String.valueOf(one.Id).left(15));
			info.url = url == null ? null : url.removeEnd('/');
			result.add(info);
		}
		return result;
	}

	/** The secure base address of each active Site that has one. */
	@NamespaceAccessible
	public static List<String> activeSiteUrls() {
		List<String> urls = new List<String>();
		for (SiteInfo info : active()) {
			if (info.url != null) {
				urls.add(info.url);
			}
		}
		return urls;
	}

	/** The guest users of the active Sites. */
	public static Set<Id> guestUserIds() {
		Set<Id> ids = new Set<Id>();
		for (SiteInfo info : active()) {
			if (info.guestUserId != null) {
				ids.add(info.guestUserId);
			}
		}
		return ids;
	}

	/**
	 * The active Sites as one line for BarnCRM Settings ("Donations (https://give.example.org)"),
	 * or a sentence saying there is none.
	 */
	public static String summary() {
		List<String> parts = new List<String>();
		for (SiteInfo info : active()) {
			parts.add(info.url == null ? info.name : info.name + ' (' + info.url + ')');
		}
		return parts.isEmpty() ? BarnHelp.text('Core', 'Core_PublicSite_None') : String.join(parts, ', ');
	}
}
