const { jestConfig } = require('@salesforce/sfdx-lwc-jest/config');

module.exports = {
  ...jestConfig,
  // portal-client: the framework-free portal client (not deployed to Salesforce).
  roots: ['<rootDir>/packages', '<rootDir>/portal-client'],
  moduleNameMapper: {
    // sfdx-lwc-jest ships no stub for lightning/actions, which a quick action screen uses to
    // close itself.
    '^lightning/actions$': '<rootDir>/packages/nonprofit/test/jest-mocks/lightning/actions.js',
    // Nor for lightning/modal, the base of c/barnConfirmModal.
    '^lightning/modal$': '<rootDir>/packages/core/test/jest-mocks/lightning/modal.js',
    // Help text from the BarnHelp_* static resources: always loaded, keys read as "c.<key>"
    // like the custom label stub.
    '^c/barnHelpText$': '<rootDir>/packages/core/test/jest-mocks/c/barnHelpText.js',
    // One module id for lightning/toast, so a test's spy on Toast.show is the one the component
    // calls (the same per-directory caching problem as lightning/navigation below).
    '^lightning/toast$':
      '<rootDir>/node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/toast/toast.js',
    // Map to the sfdx-lwc-jest stub explicitly so every file resolves one module id. Through the
    // custom resolver alone, jest caches the id per importing directory without regard to virtual
    // mocks, so a test that mocks it (setupStepFields) lost to the unmocked stub whenever a test
    // rendering that component without the mock (setupAssistant) ran first in the same worker.
    '^lightning/navigation$':
      '<rootDir>/node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/navigation/navigation.js',
    // Same reason: c/workspaceTabs and the components that use it must share one stub, so a
    // test that emits a tab id or checks openSubtab sees the module the component imported.
    '^lightning/platformWorkspaceApi$':
      '<rootDir>/node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/platformWorkspaceApi/platformWorkspaceApi.js',
    // Same reason: c/fundersPrint's test mocks loadStyle, and lost to the unmocked stub in a
    // worker where another component importing it ran first (2026-11-14).
    '^lightning/platformResourceLoader$':
      '<rootDir>/node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/platformResourceLoader/platformResourceLoader.js',
    // Same reason: c/barnRecordChanged and the panels that use it must share the stub whose
    // publish and subscribe a test checks (PF-04).
    '^lightning/messageService$':
      '<rootDir>/node_modules/@salesforce/sfdx-lwc-jest/src/lightning-stubs/messageService/messageService.js',
    // The accessibility assertion each component test makes (QA review Q5).
    '^barn/a11y$': '<rootDir>/packages/core/test/jest-helpers/a11y.js',
    // Matches the JSON text a component sends Apex in place of an object.
    '^barn/jsonText$': '<rootDir>/packages/core/test/jest-helpers/jsonText.js'
  },
  // A floor under the coverage CI measures (npm run test:unit:coverage), about two points below
  // the 2026-11-12 totals (statements 91.2, branches 80.9, functions 90.9, lines 90.9). Raise it
  // as coverage rises; never lower it to land a change (QA review Q5).
  coverageThreshold: {
    global: { statements: 89, branches: 79, functions: 89, lines: 89 }
  },
  // No LWC components exist yet in any package; allow jest to pass cleanly until they do.
  passWithNoTests: true
};
