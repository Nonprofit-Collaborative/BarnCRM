// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import FundraisingSettings from 'c/fundraisingSettings';
import { expectAccessible } from 'barn/a11y';
import getSections from '@salesforce/apex/FundraisingSettingsController.sections';
import { CurrentPageReference } from 'lightning/navigation';

jest.mock(
  '@salesforce/apex/FundraisingSettingsController.sections',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

const ADMIN = [
  'receipts',
  'donorLevels',
  'stewardship',
  'accountingPeriods',
  'campaignSync',
  'accountingExport'
];

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function tabValues(element) {
  return Array.from(element.shadowRoot.querySelectorAll('lightning-tab')).map((tab) => tab.value);
}

async function render(sections = ADMIN) {
  const element = createElement('c-fundraising-settings', { is: FundraisingSettings });
  document.body.appendChild(element);
  getSections.emit(sections);
  await flush();
  return element;
}

describe('c-fundraising-settings', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows the sections this person may open and opens on the first', async () => {
    const element = await render();

    const shell = element.shadowRoot.querySelector('c-barn-page-shell');
    expect(shell.title).toBe('c.Giving_FundraisingSettings_Title');
    expect(shell.iconName).toBe('custom:custom63');
    expect(tabValues(element)).toEqual([
      'receipts',
      'donorLevels',
      'stewardship',
      'accountingPeriods',
      'connections'
    ]);
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('receipts');
    expect(element.shadowRoot.querySelector('c-receipt-settings')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-donor-levels')).toBeNull();
    await expectAccessible(element);
  });

  it('shows in Connections only the tools that apply', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { c__panel: 'connections' } });
    await flush();

    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('connections');
    expect(element.shadowRoot.querySelector('[data-id="campaign-sync"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="accounting-export"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="opportunity-sync"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="gift-transaction-sync"]')).toBeNull();
  });

  it('leaves Connections out when no tool applies, and ignores a section it may not open', async () => {
    const element = await render(['receipts']);
    CurrentPageReference.emit({ state: { ns__panel: 'donorLevels' } });
    await flush();

    expect(tabValues(element)).toEqual(['receipts']);
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('receipts');
  });

  it('creates a section when it is first opened, and keeps the ones already open', async () => {
    const element = await render();
    element.shadowRoot
      .querySelector('lightning-tab[data-id="tab-stewardship"]')
      .dispatchEvent(new CustomEvent('active'));
    await flush();

    expect(element.shadowRoot.querySelector('c-stewardship-plans')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-receipt-settings')).not.toBeNull();
  });

  it('says so when this person may open no section', async () => {
    const element = await render([]);

    expect(element.shadowRoot.querySelector('lightning-tabset')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="no-access"]').textContent).toBe(
      'c.Giving_FundraisingSettings_NoAccess'
    );
  });
});
