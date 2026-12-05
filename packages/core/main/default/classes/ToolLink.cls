/**
 * One tool a module adds to a Core page through `ToolLinkProvider`: a tile that opens the tab
 * the tool lives on, with the panel to show passed as page state (`c__panel`, with the
 * namespace's own prefix). The page shows it as it shows its own tiles; it names no module
 * component.
 */
@NamespaceAccessible
public with sharing class ToolLink {
	/** Data Manager's tool tiles. */
	@NamespaceAccessible
	public static final String DATA_MANAGER = 'DataManager';
	/** Duplicate Matching's More Duplicate Tools. */
	@NamespaceAccessible
	public static final String DUPLICATE_MATCHING = 'DuplicateMatching';
	/** Data Manager's Find and Change group, where a tool shows unless it names another. */
	@NamespaceAccessible
	public static final String GROUP_FIND_CHANGE = 'findChange';
	private static final String CONTEXT = 'ToolLink';

	// The fields are set through the constructor and `inGroup`, which another package can call:
	// the platform refuses @NamespaceAccessible on an @AuraEnabled member.

	/** The tile's name, unique on the page; Data Manager's task search matches tasks by it. */
	@AuraEnabled
	public String name;
	@AuraEnabled
	public String label;
	@AuraEnabled
	public String description;
	@AuraEnabled
	public String iconName;
	/** The page's group the tile shows in (Data Manager: `bringIn`, `findChange`, `check`). */
	@AuraEnabled
	public String groupName = GROUP_FIND_CHANGE;
	/** The tab the tool lives on, as written (`Archive_And_Backup`); the page qualifies it. */
	@AuraEnabled
	public String tabName;
	/** The panel of that tab to open, passed as the `panel` page state; null for the tab's first. */
	@AuraEnabled
	public String panel;

	@NamespaceAccessible
	public ToolLink(String name, String label, String description, String iconName, String tabName, String panel) {
		this.name = name;
		this.label = label;
		this.description = description;
		this.iconName = iconName;
		this.tabName = tabName;
		this.panel = panel;
	}

	/** This tool, shown in another of the page's groups; returns itself. */
	@NamespaceAccessible
	public ToolLink inGroup(String groupName) {
		this.groupName = String.isBlank(groupName) ? GROUP_FIND_CHANGE : groupName;
		return this;
	}

	/**
	 * Every installed module's tools on this page for the running user, in catalog order. A
	 * provider that fails is logged and left out, so the page still opens.
	 */
	public static List<ToolLink> forPage(String page) {
		List<ToolLink> links = new List<ToolLink>();
		for (Object provider : ModuleExtensions.all(ToolLinkProvider.class)) {
			try {
				List<ToolLink> provided = ((ToolLinkProvider) provider).toolLinks(page);
				if (provided != null) {
					links.addAll(provided);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, CONTEXT);
			}
		}
		return links;
	}
}
