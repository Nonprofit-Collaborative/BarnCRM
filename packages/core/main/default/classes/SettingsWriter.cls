/**
 * The refusal a settings save raises when the person saving lacks the Manage BarnCRM Settings
 * custom permission. `SettingsService` checks the permission on every store
 * save, whoever calls, and raises this, so the console and every module page can tell a missing
 * permission from a value that cannot be saved.
 */
public with sharing class SettingsWriter {
	/** Raised when a caller reaches a save without the Manage BarnCRM Settings permission. */
	public class PermissionException extends Exception {
	}
}
