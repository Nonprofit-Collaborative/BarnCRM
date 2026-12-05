/**
 * The seam a module uses to add its tools to a Core page that opens them by navigation, never
 * by embedding a module component: Data Manager's tool tiles (`ToolLink.DATA_MANAGER`) and
 * Duplicate Matching's More Duplicate Tools (`ToolLink.DUPLICATE_MATCHING`). A module
 * registers its class in its catalog row's `Extensions__c` (`ToolLinkProvider: <Class>`); Core
 * finds it through `ModuleExtensions` and names no module class, tab or permission.
 */
@NamespaceAccessible
public interface ToolLinkProvider {
	/**
	 * The module's tools on that page that the running user may open, in the order they show.
	 * Never null; empty when the module adds nothing there.
	 *
	 * @param page `ToolLink.DATA_MANAGER` or `ToolLink.DUPLICATE_MATCHING`
	 */
	List<ToolLink> toolLinks(String page);
}
