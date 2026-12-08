/**
 * A module's own step in its JSON sample data set (SampleDataFile), for what a file cannot say
 * as field values: a verb the module's rules own (approve hours, mark installments overdue), a
 * value only the module can work out (the org's default fund, a stage the org still has), or a
 * rule the module stands down while the set is saved.
 *
 * A module registers one class for this seam in its module catalog row (`Extensions__c`,
 * `SampleDataHook: <Class>`), and its file names an action of it by name; a file reaches only
 * its own module's hook. Core finds the class through `ModuleExtensions.forModule`, so it
 * never names a module class. The class is `public`, `@NamespaceAccessible`, with a public
 * no-argument constructor.
 *
 * What `input` holds, by where the file names the action:
 *
 * - a value (`{ "hook": "askStage", "input": "Identified" }`): the value's `input`; the answer is
 *   the field's value, or the Id a record's `reuse` stands for (null when there is none);
 * - a step's `call`: null; the answer is ignored;
 * - a step's `around`: the rows (`List<SObject>`) about to be inserted, before the insert,
 *   then null after it, also when it fails;
 * - a removal entry's `around`: the chunk's `List<Id>` about to be deleted, before the delete,
 *   then null after it, also when it fails.
 *
 * An action the class does not know is an error the class throws, which stops that stage and
 * is logged like any other stage failure.
 */
@NamespaceAccessible
public interface SampleDataHook {
	/** Runs one named action; see the class header for what `input` holds and the answer means. */
	Object run(String action, Object input);
}
