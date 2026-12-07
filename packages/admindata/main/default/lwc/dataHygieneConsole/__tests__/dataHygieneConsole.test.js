import { createElement } from 'lwc';
import Toast from 'lightning/toast';
import DataHygieneConsole from 'c/dataHygieneConsole';
import getChecks from '@salesforce/apex/DataHygieneController.getChecks';
import openInFind from '@salesforce/apex/DataHygieneController.openInFind';
import { setHelpTextForTest } from 'c/barnHelpText';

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
    return { NavigationMixin, CurrentPageReference: null, __esModule: true };
  },
  { virtual: true }
);
jest.mock('@salesforce/apex/DataHygieneController.getChecks', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/DataHygieneController.openInFind', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/label/c.Core_DataHygiene_NeedsAttention',
  () => ({ default: 'Needs Attention' }),
  { virtual: true }
);
jest.mock('@salesforce/label/c.Core_OrgOptimizer_BadgeAllClear', () => ({ default: 'All Clear' }), {
  virtual: true
});

const CHECKS = [
  {
    key: 'people_without_household',
    title: 'People with no household',
    description: 'Contacts with no account.',
    count: 214,
    countLabel: '214',
    canOpenInFind: true
  },
  {
    key: 'households_without_members',
    title: 'Households with nobody in them',
    description: 'Member Count is zero or empty.',
    count: 2001,
    countLabel: 'More than 2,000',
    canOpenInFind: true
  },
  {
    key: 'addresses_without_owner',
    title: 'Addresses that belong to nobody',
    description: 'Owner deleted.',
    errorMessage: 'You cannot see the records this check reads.',
    canOpenInFind: false
  },
  {
    key: 'memberships_without_person',
    title: 'Memberships that name nobody',
    description: 'Person deleted.',
    count: 3,
    countLabel: '3',
    canOpenInFind: false,
    note: 'Find cannot list these yet.'
  }
];

// A macrotask, because the page awaits an Apex call and then renders.
// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

async function render() {
  const element = createElement('c-data-hygiene-console', { is: DataHygieneConsole });
  document.body.appendChild(element);
  await flush();
  return element;
}

function row(element, key) {
  return element.shadowRoot.querySelector(`li[data-key="${key}"]`);
}

describe('c-data-hygiene-console', () => {
  beforeEach(() => {
    getChecks.mockResolvedValue(CHECKS);
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
    mockNavigate.mockClear();
  });

  it('lists every check with its count, labelled by its heading', async () => {
    const element = await render();

    const items = element.shadowRoot.querySelectorAll('li[data-key]');
    expect(items.length).toBe(4);
    const people = row(element, 'people_without_household');
    expect(people.querySelector('h3').textContent).toBe('People with no household');
    const count = people.querySelector('c-barn-stat-tile[data-id="count"]');
    expect(count.value).toBe('214');
    expect(count.label).toBe('c.Core_DataHygiene_RecordsFound');
    expect(count.align).toBe('start');
    expect(people.querySelector('section').getAttribute('aria-labelledby')).toBeTruthy();
    expect(
      row(element, 'households_without_members').querySelector('[data-id="count"]').value
    ).toBe('More than 2,000');
  });

  it('badges each count, and tells the page how many checks found records', async () => {
    const summary = jest.fn();
    const element = createElement('c-data-hygiene-console', { is: DataHygieneConsole });
    element.addEventListener('summary', summary);
    document.body.appendChild(element);
    await flush();

    const tile = row(element, 'people_without_household').querySelector('[data-id="count"]');
    expect(tile.badgeLabel).toBe('Needs Attention');
    expect(tile.badgeVariant).toBe('warning');
    expect(element.shadowRoot.querySelector('lightning-card')).toBeNull();
    expect(element.shadowRoot.querySelector('c-barn-help[data-id="help"]')).not.toBeNull();
    // 214, more than 2,000 and 3 found records; the refused check has no count.
    expect(summary).toHaveBeenCalledTimes(1);
    expect(summary.mock.calls[0][0].detail).toEqual({ needsAttention: 3 });
  });

  it('badges a check that found nothing as All Clear', async () => {
    getChecks.mockResolvedValue([{ ...CHECKS[0], count: 0, countLabel: '0' }]);
    const element = await render();

    const tile = row(element, 'people_without_household').querySelector('[data-id="count"]');
    expect(tile.badgeLabel).toBe('All Clear');
    expect(tile.badgeVariant).toBe('success');
  });

  it('shows a refusal instead of a number, and no Find button', async () => {
    const element = await render();

    const ownerless = row(element, 'addresses_without_owner');
    expect(ownerless.querySelector('[data-id="count"]')).toBeNull();
    const refusal = ownerless.querySelector('c-barn-notice[data-id="check-error"]');
    expect(refusal.variant).toBe('error');
    expect(refusal.message).toContain('You cannot see');
    expect(ownerless.querySelector('[data-id="open"]')).toBeNull();
  });

  it('shows the note on a check Find cannot list, with its count and no button', async () => {
    const element = await render();

    const memberships = row(element, 'memberships_without_person');
    expect(memberships.querySelector('[data-id="note"]').textContent).toContain('Find cannot');
    expect(memberships.querySelector('[data-id="count"]').value).toBe('3');
    expect(memberships.querySelector('[data-id="open"]')).toBeNull();
  });

  it('opens a check in Find with the tab and state key Apex returns', async () => {
    openInFind.mockResolvedValue({
      savedQueryId: 'a0X000000000001AAA',
      savedQueryName: 'Data Quality: People with no household',
      findTabApiName: 'Record_Finder',
      stateKey: 'c__savedQueryId'
    });
    setHelpTextForTest({ Core_DataHygiene_OpenedInFind: 'Opened {0} in Find.' });
    const element = await render();
    const toasts = jest.spyOn(Toast, 'show');

    row(element, 'people_without_household').querySelector('[data-id="open"]').click();
    await flush();

    expect(openInFind).toHaveBeenCalledWith({ checkKey: 'people_without_household' });
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Record_Finder' },
      state: { c__savedQueryId: 'a0X000000000001AAA' }
    });
    expect(toasts).toHaveBeenCalledTimes(1);
    // admin-5: Find opens the query itself, so the toast says it is open.
    expect(toasts.mock.calls[0][0].label).toBe(
      'Opened Data Quality: People with no household in Find.'
    );
  });

  it('says why when opening fails, and stays on the page', async () => {
    openInFind.mockRejectedValue({ body: { message: 'Find cannot list these yet.' } });
    const element = await render();

    row(element, 'people_without_household').querySelector('[data-id="open"]').click();
    await flush();

    expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
      'Find cannot list these yet.'
    );
    expect(mockNavigate).not.toHaveBeenCalled();
  });

  it('counts again on Recount', async () => {
    const element = await render();
    expect(getChecks).toHaveBeenCalledTimes(1);

    element.shadowRoot.querySelector('[data-id="recount"]').click();
    await flush();

    expect(getChecks).toHaveBeenCalledTimes(2);
  });

  it('shows the page error when the checks cannot be read', async () => {
    getChecks.mockRejectedValue({ body: { message: 'Data Quality needs the permission.' } });
    const element = await render();

    expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
      'needs the permission'
    );
    expect(element.shadowRoot.querySelectorAll('li[data-key]').length).toBe(0);
  });
});
