// Anonymous Apex run by scripts/org/create-scratch-org.sh. Does what an administrator's
// Turn On BarnCRM click does on Getting Started: shows the nonprofit modules, turns on every
// tool switch that is not blocked, starts the nightly run and records the step. A test org
// needs it before sample data and browser tests, because BarnCRM's automation stays off until
// this step is done (docs/admin-guide/getting-started.md).
List<String> keys = new List<String>{
	FeatureSwitchService.DATA_MANAGER,
	FeatureSwitchService.DUPLICATE_REVIEW,
	FeatureSwitchService.HOUSEHOLD_UPKEEP,
	FeatureSwitchService.ADDRESSES,
	FeatureSwitchService.RELATIONSHIPS,
	FeatureSwitchService.AFFILIATIONS,
	FeatureSwitchService.PREFERRED_EMAIL,
	FeatureSwitchService.GOVERNANCE_HUB,
	FeatureSwitchService.ROLLUP_BUILDER,
	FeatureSwitchService.PAYMENTS
};
SetupAssistantController.startBarnCRM(true, keys);
