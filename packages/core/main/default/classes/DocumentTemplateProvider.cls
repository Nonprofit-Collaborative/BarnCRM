/**
 * The seam a module uses to own kinds of document template without Core depending on it (the
 * same shape as the package's other extension seams). Core finds an implementation through
 * `ModuleExtensions`, from the module catalog's `DocumentTemplateProvider:` line.
 *
 * Core keeps every template in `Document_Template__c`, copies the shipped defaults, merges the
 * tokens and renders the PDF (`DocumentTemplates`). The module that issues a kind computes every
 * value merged into it, and says here which kinds are its own, which of them allow only one
 * active template, and who may change them.
 */
@NamespaceAccessible
public interface DocumentTemplateProvider {
	/** The `Kind__c` values of this module's templates. Never null. */
	Set<String> kinds();

	/**
	 * The kinds of which one template at a time is active: activating one deactivates the others
	 * of its kind. Never null.
	 */
	Set<String> oneActiveKinds();

	/** Whether the running user may create, edit or delete a template of this kind. */
	Boolean canEdit(String kind);
}
