// Automated accessibility check for the page in front: axe-core limited to WCAG 2.1 A and AA,
// run only inside BarnCRM's own components so Salesforce's page chrome (header, navigation,
// footer) is never judged. A serious or critical violation fails the test; minor and moderate
// ones are attached to the test report.

const AxeBuilder = require('@axe-core/playwright').default;
const { expect } = require('@playwright/test');
const { barnComponents } = require('./metadata');

const WCAG_TAGS = ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'];
const FAILING_IMPACTS = ['serious', 'critical'];

const kebab = (name) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);

/** Custom element selectors for every BarnCRM component, with and without the org's namespace. */
function componentSelectors(namespace) {
  const spaces = ['c', ...(namespace ? [namespace] : [])];
  const selectors = [];
  for (const name of barnComponents()) {
    for (const space of spaces) {
      selectors.push(`${space}-${kebab(name)}`);
    }
  }
  return selectors;
}

/** The part of a violation worth reading: rule, impact, and where it is. */
function summarize(violation) {
  const where = violation.nodes.slice(0, 3).map((node) => node.target.join(' '));
  return `${violation.id} (${violation.impact}): ${violation.help} at ${where.join(' | ')}`;
}

/**
 * Runs axe on the current page inside BarnCRM components and fails on serious or critical
 * violations. A page with no BarnCRM component on it is not checked. Takes the Lightning helper (`sf`) and the test's `testInfo`.
 */
async function expectAccessible(sf, testInfo) {
  const present = await sf.page.evaluate(
    (selectors) => selectors.filter((selector) => document.querySelector(selector)),
    componentSelectors(sf.org.namespace)
  );
  if (!present.length) {
    testInfo.annotations.push({
      type: 'accessibility',
      description: 'no BarnCRM component on the page, so nothing was checked'
    });
    return;
  }
  let builder = new AxeBuilder({ page: sf.page }).withTags(WCAG_TAGS);
  for (const selector of present) {
    builder = builder.include(selector);
  }
  const { violations } = await builder.analyze();

  const failing = violations.filter((violation) => FAILING_IMPACTS.includes(violation.impact));
  const minor = violations.filter((violation) => !FAILING_IMPACTS.includes(violation.impact));
  if (minor.length) {
    testInfo.annotations.push({
      type: 'accessibility',
      description: minor.map(summarize).join(' || ').slice(0, 1000)
    });
  }
  expect(failing.map(summarize), 'serious or critical accessibility violations').toEqual([]);
}

module.exports = { expectAccessible, WCAG_TAGS };
