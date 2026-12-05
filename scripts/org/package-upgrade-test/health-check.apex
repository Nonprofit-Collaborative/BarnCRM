// Template for scripts/org/package-upgrade-test.sh: %%NS%% becomes the namespace. Not deployed.
// Runs every Org Checkup as the installing admin, through the global entry point
// BarnInstallCheck, and fails when any finding is an error. Warnings and information are
// allowed. The checks only read, so nothing needs rolling back. Org Checkup is in Core, so it
// fails when Org Checkup did not run.
Map<String, Object> summary = %%NS%%.BarnInstallCheck.runHealthCheck();
Assert.isTrue(summary.get('available') == true, 'Org Checkup did not run');
List<String> errors = (List<String>) summary.get('errorFindings');
System.debug(LoggingLevel.ERROR, 'UPGRADE-TEST health check: ' + summary.get('findings') + ' finding(s), ' + errors.size() + ' error(s)');
Assert.areEqual(0, errors.size(), 'Org Checkup errors: ' + String.join(errors, '; '));
