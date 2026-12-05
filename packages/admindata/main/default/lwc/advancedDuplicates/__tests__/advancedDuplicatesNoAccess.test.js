import { createElement } from 'lwc';
import AdvancedDuplicates from 'c/advancedDuplicates';
import { expectAccessible } from 'barn/a11y';

// Someone who reached the tab without Manage BarnCRM Settings.
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: false }), {
  virtual: true
});

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

describe('c-advanced-duplicates without access', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('says why nothing is shown, and loads no area', async () => {
    const element = createElement('c-advanced-duplicates', { is: AdvancedDuplicates });
    document.body.appendChild(element);
    await flush();

    expect(element.shadowRoot.querySelector('[data-id="no-access"]').textContent).toBe(
      'c.Core_AdvancedDuplicates_NoAccess'
    );
    expect(element.shadowRoot.querySelector('lightning-tabset')).toBeNull();
    expect(element.shadowRoot.querySelector('c-auto-merge-panel')).toBeNull();
    await expectAccessible(element);
  });
});
