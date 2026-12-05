// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import AdvancedDuplicates from 'c/advancedDuplicates';
import { expectAccessible } from 'barn/a11y';
import { CurrentPageReference } from 'lightning/navigation';

// An administrator: Manage BarnCRM Settings.
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/AutoMergeController.getView',
  () => ({
    default: jest.fn(() => Promise.resolve({ canRun: true, running: false, runs: [] }))
  }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/GenericMergeController.getView',
  () => ({
    default: jest.fn(() => Promise.resolve({ enabled: false, objects: [], merges: [] }))
  }),
  { virtual: true }
);

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

async function render() {
  const element = createElement('c-advanced-duplicates', { is: AdvancedDuplicates });
  document.body.appendChild(element);
  await flush();
  return element;
}

describe('c-advanced-duplicates for an administrator', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows the page name in its shell and opens on Auto-Merge', async () => {
    const element = await render();

    const shell = element.shadowRoot.querySelector('c-barn-page-shell');
    expect(shell.title).toBe('c.Core_AdvancedDuplicates_Title');
    expect(shell.purpose).toBe('c.Core_AdvancedDuplicates_Intro');
    const tabs = Array.from(element.shadowRoot.querySelectorAll('lightning-tab'));
    expect(tabs.map((tab) => tab.value)).toEqual(['autoMerge', 'mergeRecords']);
    expect(tabs.map((tab) => tab.label)).toEqual([
      'c.Core_AutoMerge_Tab',
      'c.Core_GenericMerge_Tab'
    ]);
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('autoMerge');
    expect(element.shadowRoot.querySelector('c-auto-merge-panel')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-generic-merge')).toBeNull();
    await expectAccessible(element);
  });

  it('opens the area a link names in the page state', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { c__panel: 'mergeRecords' } });
    await flush();

    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe(
      'mergeRecords'
    );
    expect(element.shadowRoot.querySelector('c-generic-merge')).not.toBeNull();
  });

  it('ignores a page state naming no area', async () => {
    const element = await render();
    CurrentPageReference.emit({ state: { ns__panel: 'nothing' } });
    await flush();

    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('autoMerge');
  });

  it('creates Merge Records when it is first opened', async () => {
    const element = await render();
    element.shadowRoot
      .querySelector('lightning-tab[data-id="tab-mergeRecords"]')
      .dispatchEvent(new CustomEvent('active'));
    await flush();

    expect(element.shadowRoot.querySelector('c-generic-merge')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-auto-merge-panel')).not.toBeNull();
  });
});
