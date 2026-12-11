// Opening a Lightning page and reading what went wrong on it.

const { expect } = require('@playwright/test');
const { barnComponents } = require('./metadata');
const { namer } = require('./names');

// Console messages Salesforce itself logs on every page, which say nothing about BarnCRM. Each is
// dropped before the remaining messages are attributed.
const PLATFORM_NOISE = [
  // Lightning's own markup uses inline event handlers that its Content Security Policy blocks.
  /violates the following Content Security Policy directive/,
  // Aura's profiler and In-App Guidance announce that they are off (logged as warnings in most
  // orgs, as errors in some).
  /ComponentProfiler: Component-level profiling/,
  /\[ORCHESTRATION\] In-App Guidance is disabled/
];

// What a broken page shows. Matched only when visible, so text that exists in a closed panel
// or in help text not on screen does not count.
const ERROR_TEXT = [
  'Sorry to interrupt',
  'Something went wrong',
  'This page has an error',
  "Looks like there's a problem"
];
const ERROR_SELECTORS = [
  // Error toasts (Aura and LWC flavors).
  '.forceToastMessage.slds-theme--error',
  '.slds-notify_toast.slds-theme_error',
  // An error alert inside the page, such as c/barnNotice with variant "error".
  '[role="alert"].slds-theme_error',
  '.slds-notify_alert.slds-theme_error'
];

const BARN_COMPONENTS = barnComponents();
const kebab = (name) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);

/**
 * True when a console message names a BarnCRM component (c/name, c:name or c-kebab-name, or the
 * same with the org's namespace in place of c).
 */
function fromBarn(text, namespace) {
  const spaces = ['c', ...(namespace ? [namespace] : [])].join('|');
  const pattern = new RegExp(`\\b(?:${spaces})(?:[/:][A-Za-z0-9_]+|-[a-z0-9-]+)`, 'g');
  const refs = text.match(pattern) || [];
  return refs.some((ref) => {
    const [, space, separator, rest] = ref.match(/^([A-Za-z0-9]+)([/:-])(.*)$/);
    const name =
      separator === '-'
        ? [...BARN_COMPONENTS].find((bundle) => `${space}-${kebab(bundle)}` === ref)
        : rest;
    return name && BARN_COMPONENTS.has(name);
  });
}

class Lightning {
  constructor(page, org) {
    this.page = page;
    this.org = org;
    // Repository names to the org's spelling (e2e/lib/names.js).
    this.names = namer(org.namespace);
    // Each message with whether a BarnCRM page tab (/n/) was in front when it was logged.
    this.messages = [];
    this.barnPage = false;
    this.onConsole = (message) => {
      if (message.type() === 'error') {
        this.messages.push({ text: message.text(), onBarnPage: this.barnPage });
      }
    };
    this.onPageError = (error) => {
      this.messages.push({
        text: `Uncaught ${error.name}: ${error.message}\n${error.stack || ''}`,
        onBarnPage: this.barnPage
      });
    };
  }

  listen() {
    this.page.on('console', this.onConsole);
    this.page.on('pageerror', this.onPageError);
  }

  stopListening() {
    this.page.off('console', this.onConsole);
    this.page.off('pageerror', this.onPageError);
  }

  /**
   * Marks that a Salesforce page (a record page or Salesforce's New form) is now in front, so
   * console errors from here on count as BarnCRM's only when they name a BarnCRM component.
   */
  leftBarnPage() {
    this.barnPage = false;
  }

  /** Opens an app's home: `/lightning/app/c__<App>`. Takes the repository's app name. */
  async openApp(app) {
    this.barnPage = false;
    await this.page.goto(`${this.org.origin}${this.names.appPath(app)}`);
    await this.waitLoaded();
    // A console app reopens the tabs left open last time, in front of its home: a record an
    // earlier test deleted then shows "We couldn't find the record". Close them all.
    if (await this.closeWorkspaceTabs({ keepFront: false })) {
      await this.waitLoaded();
    }
  }

  /**
   * In a console app, closes the workspace tabs a page reopened from earlier visits: every
   * closable tab, or with `keepFront` all but the one in front (the page just opened). Returns
   * how many it closed; does nothing in a standard app. Never fails the test: a tab it cannot
   * close is left.
   */
  async closeWorkspaceTabs({ keepFront }) {
    const list = this.page.getByRole('tablist', { name: /^Workspace tabs/ });
    if (!(await list.count())) {
      return 0;
    }
    const which = keepFront ? '[aria-selected="false"]' : '';
    const closers = list
      .locator(`li:has([role="tab"]${which})`)
      .getByRole('button', { name: /^Close / });
    let closed = 0;
    for (let round = 0; round < 25; round += 1) {
      const left = await closers.count();
      if (!left) {
        break;
      }
      try {
        await closers.first().click({ timeout: 5_000 });
        await expect(closers).toHaveCount(left - 1, { timeout: 5_000 });
        closed += 1;
      } catch {
        break;
      }
    }
    return closed;
  }

  /**
   * Opens a page inside an app: `/lightning/app/c__<App><path>`, for example `/n/Record_Finder`. Takes
   * the repository's names; the namespace, if the org has one, is added here.
   */
  async open(app, pagePath) {
    // A Lightning page tab (/n/) holds only BarnCRM components, so every console error on it is
    // BarnCRM's, even one a base component logs without naming its parent (ERR_RP009, for
    // example). An object's list view is a Salesforce page: there only errors naming a BarnCRM
    // component count.
    this.barnPage = pagePath.startsWith('/n/');
    await this.page.goto(
      `${this.org.origin}${this.names.appPath(app)}${this.names.path(pagePath)}`
    );
    await this.waitLoaded();
    // A console opened first in a new session can open a page tab behind its home tab: bring
    // the page's tab to the front before the others are closed.
    const route = this.names.path(pagePath).match(/^\/n\/[^/?]+/);
    if (route) {
      const tab = this.page
        .getByRole('tablist', { name: /^Workspace tabs/ })
        .getByRole('tab')
        .and(this.page.locator(`[href*="${route[0]}"]`))
        .first();
      if ((await tab.count()) && (await tab.getAttribute('aria-selected')) !== 'true') {
        await tab.click();
        await this.waitLoaded();
      }
    }
    // Tabs a console reopened from earlier visits stay behind the page, but one for a deleted
    // record still shows its error panel: close every tab but this page's.
    await this.closeWorkspaceTabs({ keepFront: true });
  }

  /** The visible main region: the page in a standard app, the focused workspace tab in a console. */
  main() {
    return this.page.locator('[role="main"]:visible').first();
  }

  /**
   * Loaded: the main region is visible, holds text, shows no spinner, and its text has stopped
   * changing between two reads a second apart.
   */
  async waitLoaded() {
    const main = this.main();
    await expect(main).toBeVisible();
    let last = -1;
    await expect
      .poll(
        async () => {
          const spinners = await main
            .locator('lightning-spinner:visible, .slds-spinner:visible')
            .count();
          const length = (await main.innerText()).trim().length;
          const settled = spinners === 0 && length > 0 && length === last;
          last = length;
          return settled;
        },
        {
          message: 'page never settled: a spinner stayed or the content kept changing',
          intervals: [1000]
        }
      )
      .toBe(true);
  }

  /** The error panels, toasts and alerts visible on the page, with their text. */
  async visibleErrors() {
    const found = [];
    for (const text of ERROR_TEXT) {
      const match = this.page.getByText(text, { exact: false });
      for (const element of await match.all()) {
        if (await element.isVisible()) {
          found.push((await element.innerText()).trim().slice(0, 300));
        }
      }
    }
    for (const selector of ERROR_SELECTORS) {
      for (const element of await this.page.locator(selector).all()) {
        if (await element.isVisible()) {
          found.push((await element.innerText()).trim().slice(0, 300));
        }
      }
    }
    return [...new Set(found)];
  }

  /** Console errors after the platform noise is dropped, split by whether they are BarnCRM's. */
  consoleErrors() {
    const kept = this.messages.filter(
      ({ text }) => !PLATFORM_NOISE.some((noise) => noise.test(text))
    );
    const isBarn = ({ text, onBarnPage }) => onBarnPage || fromBarn(text, this.names.namespace);
    return {
      barn: kept.filter(isBarn).map(({ text }) => text),
      other: kept.filter((message) => !isBarn(message)).map(({ text }) => text)
    };
  }

  /** The smoke assertions every page gets. Other console errors are attached, not failed. */
  async expectHealthy(testInfo) {
    expect(await this.visibleErrors(), 'error panel, toast or alert on the page').toEqual([]);
    const { barn, other } = this.consoleErrors();
    if (other.length) {
      testInfo.annotations.push({
        type: 'console',
        description: other.map((text) => text.split('\n')[0].slice(0, 200)).join(' || ')
      });
    }
    expect(barn, 'console errors from BarnCRM components').toEqual([]);
  }
}

module.exports = { Lightning, fromBarn };
