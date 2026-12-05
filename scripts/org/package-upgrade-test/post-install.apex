// Template for scripts/org/package-upgrade-test.sh: %%NS%% and %%KEY%% are filled in. Not deployed.
// Used only with --type unlocked. A post-install script runs for managed packages only, so on
// an unlocked install the test runs each package's setup itself, as the installing admin, the
// way Module Manager's Finish Setup does, through the global entry point BarnInstallCheck (a
// subscriber's anonymous Apex cannot see a package's public classes). The steps only add what
// is missing. %%KEY%% is a comma list: a package with several areas sets each one up.
List<String> done = new List<String>();
for (String key : '%%KEY%%'.split(',')) {
	done.addAll(%%NS%%.BarnInstallCheck.finishSetup(key));
}
System.debug(LoggingLevel.ERROR, 'UPGRADE-TEST setup ran for: ' + String.join(done, ', '));
