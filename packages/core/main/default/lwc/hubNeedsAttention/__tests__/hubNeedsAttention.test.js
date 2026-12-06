import { createElement } from 'lwc';
import HubNeedsAttention, { needsAttentionRows } from 'c/hubNeedsAttention';
import getHomeModel from '@salesforce/apex/HubController.getHomeModel';
import getErrorReportId from '@salesforce/apex/HubController.getErrorReportId';
import getSettingsLink from '@salesforce/apex/SettingsController.getSettingsLink';
import { expectAccessible } from 'barn/a11y';

jest.mock(
  '@salesforce/apex/HubController.getHomeModel',
  () => {
    const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock('@salesforce/apex/HubController.getErrorReportId', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.getSettingsLink', () => ({ default: jest.fn() }), {
  virtual: true
});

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

const ALL_CLEAR = {
  healthCheckTab: 'Org_Checkup',
  healthCheckRanAt: '2026-12-01T10:00:00.000Z',
  healthCheckErrors: 0,
  healthCheckWarnings: 0,
  healthCheckInfos: 4,
  newErrorCount: 0,
  rollupsInstalled: true,
  rollupsLastCalculated: '2026-12-04T02:00:00.000Z',
  rollupsStale: false,
  seasonalAddressEnabled: true,
  seasonalAddressScheduled: true,
  seasonalAddressStale: false,
  seasonalAddressLastRun: '2026-12-04T02:00:00.000Z'
};

function build() {
  const element = createElement('c-hub-needs-attention', { is: HubNeedsAttention });
  document.body.appendChild(element);
  return element;
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function rowKeys(element) {
  return Array.from(element.shadowRoot.querySelectorAll('[data-id="attention-row"]')).map(
    (row) => row.dataset.key
  );
}

function linkOf(element, kind) {
  return element.shadowRoot.querySelector(`[data-id="attention-link"][data-kind="${kind}"]`);
}

describe('c-hub-needs-attention', () => {
  afterEach(() => {
    jest.clearAllMocks();
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('hides when all is clear', async () => {
    const element = build();
    getHomeModel.emit(ALL_CLEAR);
    await settle();

    expect(element.shadowRoot.querySelector('lightning-card')).toBeNull();
  });

  it('lists every problem, errors first, and passes the accessibility checks', async () => {
    const element = build();
    getHomeModel.emit({
      ...ALL_CLEAR,
      newErrorCount: 3,
      installProblemCount: 2,
      healthCheckErrors: 1,
      rollupsStale: true,
      seasonalAddressStale: true
    });
    await settle();

    expect(rowKeys(element)).toEqual(['errors', 'healthCheck', 'rollups', 'seasonal']);
    const texts = Array.from(element.shadowRoot.querySelectorAll('[data-id="attention-text"]')).map(
      (p) => p.textContent
    );
    expect(texts[0]).toBe('c.Core_HubHome_AttentionErrors c.Core_HubHome_AttentionInstallProblems');
    expect(texts[1]).toBe('c.Core_HubHome_AttentionHealthCheck');
    expect(texts[2]).toBe('c.Core_Rollups_FreshnessStale');
    expect(texts[3]).toBe('c.Core_SeasonalAddress_Stale');
    await expectAccessible(element);
  });

  it('opens the new errors list and the error report', async () => {
    getErrorReportId.mockResolvedValue('00O000000000001AAA');
    const element = build();
    getHomeModel.emit({ ...ALL_CLEAR, newErrorCount: 1 });
    await settle();

    linkOf(element, 'errorLog').click();
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__objectPage',
      attributes: { objectApiName: 'Error_Log__c', actionName: 'list' },
      state: { filterName: 'New_Errors' }
    });
    linkOf(element, 'errorReport').click();
    await settle();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__recordPage',
      attributes: { recordId: '00O000000000001AAA', objectApiName: 'Report', actionName: 'view' }
    });
  });

  it('opens the Reports tab when the report cannot be found', async () => {
    getErrorReportId.mockResolvedValue(null);
    const element = build();
    getHomeModel.emit({ ...ALL_CLEAR, newErrorCount: 2 });
    await settle();

    linkOf(element, 'errorReport').click();
    await settle();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__objectPage',
      attributes: { objectApiName: 'Report', actionName: 'home' }
    });
  });

  it('opens Org Checkup and the Settings pages by page reference', async () => {
    getSettingsLink.mockResolvedValue({ tabApiName: 'BarnCRM_Settings', sectionKey: 'c__section' });
    const element = build();
    getHomeModel.emit({
      ...ALL_CLEAR,
      healthCheckRanAt: null,
      rollupsStale: true,
      seasonalAddressScheduled: false
    });
    await settle();

    linkOf(element, 'healthCheck').click();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Org_Checkup' }
    });
    linkOf(element, 'rollups').click();
    await settle();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'BarnCRM_Settings' },
      state: { c__section: 'Rollups' }
    });
    linkOf(element, 'addresses').click();
    await settle();
    expect(mockNavigate).toHaveBeenLastCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'BarnCRM_Settings' },
      state: { c__section: 'Addresses' }
    });
  });

  it('shows the load error when the home model fails', async () => {
    const element = build();
    getHomeModel.error();
    await settle();

    expect(element.shadowRoot.querySelector('[data-id="load-error"]')).not.toBeNull();
  });
});

describe('needsAttentionRows', () => {
  it('is empty without a model', () => {
    expect(needsAttentionRows(undefined)).toEqual([]);
  });

  it('says one error, and the cap with a plus', () => {
    expect(needsAttentionRows({ newErrorCount: 1 })[0].text).toBe(
      'c.Core_HubHome_AttentionErrorOne'
    );
    expect(needsAttentionRows({ newErrorCount: 999, newErrorCountCapped: true })[0].text).toBe(
      'c.Core_HubHome_AttentionErrors'
    );
  });

  it('reports an Org Checkup that never ran, and warnings as a warning', () => {
    const never = needsAttentionRows({ ...ALL_CLEAR, healthCheckRanAt: null });
    expect(never.map((r) => r.text)).toEqual(['c.Core_HubHome_HealthCheckNever']);
    const warned = needsAttentionRows({ ...ALL_CLEAR, healthCheckWarnings: 2 });
    expect(warned[0].severity).toBe('warning');
    expect(needsAttentionRows({ ...ALL_CLEAR, healthCheckErrors: 1 })[0].severity).toBe('error');
  });

  it('leaves out Org Checkup for someone the model gives no tab', () => {
    expect(
      needsAttentionRows({ ...ALL_CLEAR, healthCheckTab: undefined, healthCheckRanAt: null })
    ).toEqual([]);
  });

  it('says nothing of a nightly run that has not had its first turn', () => {
    expect(
      needsAttentionRows({
        ...ALL_CLEAR,
        rollupsStale: true,
        rollupsLastCalculated: null,
        seasonalAddressStale: true,
        seasonalAddressLastRun: null
      })
    ).toEqual([]);
  });

  it('says rollups only while Rollup Builder is installed', () => {
    expect(
      needsAttentionRows({ ...ALL_CLEAR, rollupsInstalled: false, rollupsStale: true })
    ).toEqual([]);
  });

  it('says the swap is not scheduled only while seasonal addresses are on', () => {
    expect(needsAttentionRows({ ...ALL_CLEAR, seasonalAddressScheduled: false })[0].text).toBe(
      'c.Core_SeasonalAddress_NotScheduled'
    );
    expect(
      needsAttentionRows({
        ...ALL_CLEAR,
        seasonalAddressEnabled: false,
        seasonalAddressScheduled: false
      })
    ).toEqual([]);
  });
});
