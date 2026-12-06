/**
 * The seam a dependent package uses to add its own findings to the one Org Checkup report,
 * without Core depending on it (the same shape as
 * `ImportEntityProcessor`, under the package's cross-package extension mechanism).
 *
 * Core is neutral: it may not know what a gift is or what an
 * accounting period is, so a finding about posting or a closed period cannot be written here.
 * Core never calls into Giving to find this; it looks up an implementation by name with
 * `Type.forName` (`ModuleExtensions`, from its catalog row) and calls it if one is installed. Where none
 * is, `findings()` is never invoked and nothing is missing: an org without Giving has nothing
 * to say about posting.
 */
@NamespaceAccessible
public interface HealthCheckExtension {
	/**
	 * Every finding this package adds to the report, already limited to what the running
	 * viewer may see (Org Checkup's own rule: only a viewer who may manage settings is asked
	 * a question that only they can be trusted to answer correctly). Never null; an empty
	 * list means nothing to report.
	 */
	List<HealthCheckService.Finding> findings();
}
