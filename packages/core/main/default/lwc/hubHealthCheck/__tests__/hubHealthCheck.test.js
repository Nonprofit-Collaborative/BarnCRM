import { createElement } from 'lwc';
import HubHealthCheck from 'c/hubHealthCheck';
import getHomeModel from '@salesforce/apex/HubController.getHomeModel';
import { expectAccessible } from 'barn/a11y';

jest.mock(
  '@salesforce/apex/HubController.getHomeModel',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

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

// A namespaced org's tab arrives qualified.
const TAB = 'ns__Org_Checkup';

function build() {
  const element = createElement('c-hub-health-check', { is: HubHealthCheck });
  document.body.appendChild(element);
  return element;
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function byId(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

describe('c-hub-health-check', () => {
  afterEach(() => {
    jest.clearAllMocks();
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows the last run: its badge, when it ran and its counts by severity', async () => {
    const element = build();
    getHomeModel.emit({
      healthCheckTab: TAB,
      healthCheckRanAt: '2026-11-20T09:00:00.000Z',
      healthCheckErrors: 2,
      healthCheckWarnings: 1,
      healthCheckInfos: 4
    });
    await settle();

    expect(byId(element, 'health-check-badge').label).toBe('c.Core_OrgOptimizer_BadgeErrors');
    expect(byId(element, 'health-check-badge').status).toBe('error');
    expect(byId(element, 'health-check-ran-at').value).toBe('2026-11-20T09:00:00.000Z');
    expect(byId(element, 'health-check-result').textContent).toBe('c.Core_HealthCheck_LastResult');
    expect(byId(element, 'health-check-never')).toBeNull();
    await expectAccessible(element);
  });

  it('says Not Run Yet before the first full run', async () => {
    const element = build();
    getHomeModel.emit({ healthCheckTab: TAB, healthCheckRanAt: null });
    await settle();

    expect(byId(element, 'health-check-badge').label).toBe('c.Core_OrgOptimizer_BadgeNotRun');
    expect(byId(element, 'health-check-badge').status).toBe('neutral');
    expect(byId(element, 'health-check-never').textContent).toBe('c.Core_HubHome_HealthCheckNever');
    expect(byId(element, 'health-check-result')).toBeNull();
  });

  it('shows no tile when the home model cannot load, which the other tiles report', async () => {
    const element = build();
    getHomeModel.error();
    await settle();

    expect(byId(element, 'health-check-card')).toBeNull();
  });

  it('opens the Org Checkup tab the model named', async () => {
    const element = build();
    getHomeModel.emit({ healthCheckTab: TAB, healthCheckRanAt: null });
    await settle();

    byId(element, 'open-health-check').click();
    await settle();
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: TAB }
    });
  });
});
