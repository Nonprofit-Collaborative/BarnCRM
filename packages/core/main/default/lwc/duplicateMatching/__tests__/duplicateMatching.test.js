// Test wire adapters are emitted to on purpose, which is how a wired component is driven from a test.
/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import DuplicateMatching from 'c/duplicateMatching';
import { expectAccessible } from 'barn/a11y';
import getToolLinks from '@salesforce/apex/DuplicateController.getToolLinks';
import panelStateKey from '@salesforce/apex/DuplicateController.panelStateKey';

const mockNavigate = jest.fn();
jest.mock(
  'lightning/navigation',
  () => {
    const Navigate = Symbol('Navigate');
    const NavigationMixin = (Base) =>
      class extends Base {
        [Navigate](...args) {
          mockNavigate(...args);
        }
      };
    NavigationMixin.Navigate = Navigate;
    return { NavigationMixin, __esModule: true };
  },
  { virtual: true }
);
// An administrator: Manage BarnCRM Settings, without Metadata Admin.
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Review_Duplicate_Suggestions', () => ({ default: false }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Metadata', () => ({ default: false }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/MatchSourceController.getView',
  () => ({
    default: jest.fn(() => Promise.resolve({ canEdit: false, sources: [], normalizations: [] }))
  }),
  { virtual: true }
);
jest.mock('@salesforce/apex/DuplicateController.getToolLinks', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/DuplicateController.panelStateKey',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  '@salesforce/label/c.Core_DuplicateMatching_ReviewCount',
  () => ({ default: 'Review ({0})' }),
  {
    virtual: true
  }
);

const LINKS = [
  {
    name: 'autoMerge',
    label: 'Auto-Merge',
    description: 'Merges the pairs a rule is sure of.',
    iconName: 'standard:merge',
    groupName: 'findChange',
    tabName: 'Advanced_Duplicates',
    panel: 'autoMerge'
  },
  {
    name: 'mergeRecords',
    label: 'Merge Records',
    description: 'Merges two records of any object.',
    iconName: 'standard:record',
    groupName: 'findChange',
    tabName: 'Advanced_Duplicates',
    panel: 'mergeRecords'
  }
];

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function one(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

async function render(links = LINKS) {
  getToolLinks.mockResolvedValue(links);
  const element = createElement('c-duplicate-matching', { is: DuplicateMatching });
  document.body.appendChild(element);
  panelStateKey.emit('c__panel');
  await flush();
  return element;
}

describe('c-duplicate-matching for an administrator', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows the page name in its shell, on its tab, with no card around the page', async () => {
    const element = await render();

    const shell = element.shadowRoot.querySelector('c-barn-page-shell');
    expect(shell.titleHidden).toBe(false);
    expect(shell.title).toBe('c.Core_DuplicateMatching_Title');
    expect(shell.purpose).toBe('c.Core_DuplicateMatching_Intro');
    expect(element.shadowRoot.querySelector('lightning-card')).toBeNull();
    await expectAccessible(element);
  });

  it('opens on the review list, and offers Matching Logic', async () => {
    const element = await render();

    const tabs = Array.from(element.shadowRoot.querySelectorAll('lightning-tab')).map(
      (tab) => tab.value
    );
    expect(tabs).toEqual(['review', 'matchingLogic']);
    expect(element.shadowRoot.querySelector('lightning-tabset').activeTabValue).toBe('review');
    expect(element.shadowRoot.querySelector('c-duplicate-review')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-match-source-manager')).toBeNull();
  });

  it('names the Review tab with the pairs waiting, as the review list counts them', async () => {
    const element = await render();
    const tab = element.shadowRoot.querySelector('[data-id="tab-review"]');
    const review = element.shadowRoot.querySelector('c-duplicate-review');
    expect(tab.label).toBe('c.Core_DuplicateMatching_Review');

    review.dispatchEvent(new CustomEvent('countchange', { detail: { count: '50+' } }));
    await flush();
    expect(tab.label).toBe('Review (50+)');

    review.dispatchEvent(new CustomEvent('countchange', { detail: { count: '' } }));
    await flush();
    expect(tab.label).toBe('c.Core_DuplicateMatching_Review');
  });

  it('creates Matching Logic when it is first opened, and keeps the review list', async () => {
    const element = await render();

    const logic = element.shadowRoot.querySelector('lightning-tab[data-id="tab-matchingLogic"]');
    logic.dispatchEvent(new CustomEvent('active'));
    await flush();

    expect(element.shadowRoot.querySelector('c-match-source-manager')).not.toBeNull();
    expect(element.shadowRoot.querySelector('c-duplicate-review')).not.toBeNull();
  });

  it('lists the duplicate tools on other tabs under More Duplicate Tools', async () => {
    const element = await render();

    const groups = one(element, 'more-tools').groups;
    expect(groups.map((group) => group.label)).toEqual(['c.Core_DuplicateMatching_MoreTools']);
    expect(groups[0].tiles.map((tile) => tile.name)).toEqual(['autoMerge', 'mergeRecords']);
    expect(groups[0].tiles[0].label).toBe('Auto-Merge');
    expect(element.shadowRoot.querySelector('c-auto-merge-panel')).toBeNull();
    expect(element.shadowRoot.querySelector('c-generic-merge')).toBeNull();
  });

  it('opens the tab a tool lives on, on its panel', async () => {
    const element = await render();

    one(element, 'more-tools').dispatchEvent(
      new CustomEvent('select', { detail: { name: 'mergeRecords' } })
    );
    await flush();

    expect(mockNavigate).toHaveBeenCalledTimes(1);
    const reference = mockNavigate.mock.calls[0][0];
    expect(reference.type).toBe('standard__navItemPage');
    expect(reference.attributes.apiName).toBe('Advanced_Duplicates');
    expect(reference.state).toEqual({ c__panel: 'mergeRecords' });
  });

  it('shows no tool grid when no module adds a tool', async () => {
    const element = await render([]);

    expect(one(element, 'more-tools')).toBeNull();
    expect(element.shadowRoot.querySelector('lightning-tabset')).not.toBeNull();
  });

  it('still shows its areas when the tools cannot be read', async () => {
    getToolLinks.mockRejectedValue(new Error('No access'));
    const element = createElement('c-duplicate-matching', { is: DuplicateMatching });
    document.body.appendChild(element);
    await flush();

    expect(one(element, 'more-tools')).toBeNull();
    expect(element.shadowRoot.querySelector('c-duplicate-review')).not.toBeNull();
  });
});
