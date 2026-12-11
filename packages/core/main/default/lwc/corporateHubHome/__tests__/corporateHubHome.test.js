/* eslint-disable @lwc/lwc/no-unexpected-wire-adapter-usages */
import { createElement } from 'lwc';
import CorporateHubHome from 'c/corporateHubHome';
import { getObjectInfos } from 'lightning/uiObjectInfoApi';
import getHome from '@salesforce/apex/CorporateHubController.getHome';
import acknowledge from '@salesforce/apex/CorporateHubController.acknowledge';
import addMissingTemplates from '@salesforce/apex/CorporateHubController.addMissingTemplates';
import isOn from '@salesforce/apex/FeatureController.isOn';

jest.mock('@salesforce/apex/CorporateHubController.getHome', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/FeatureController.isOn', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/CorporateHubController.acknowledge', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/CorporateHubController.addMissingTemplates',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const HOME = {
  canManage: true,
  requests: [
    {
      id: 'a03000000000001AAA',
      name: 'Conflict of Interest',
      due: '2000-01-01',
      recordId: 'a02000000000001AAA'
    }
  ],
  obligations: [
    { id: 'a04000000000001AAA', name: 'Annual report', due: '2999-01-01', detail: 'Maria' }
  ],
  agreements: []
};

const LIST_INFOS = [
  ['Library_Document__c', 'Library Documents'],
  ['Compliance_Obligation__c', 'Compliance Obligations'],
  ['Agreement__c', 'Agreements'],
  ['Processing_Activity__c', 'Processing Activities'],
  ['Data_Subject_Request__c', 'Data Subject Requests'],
  ['Data_Breach__c', 'Data Breaches']
];

function flush() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function mount() {
  const element = createElement('c-corporate-hub-home', { is: CorporateHubHome });
  document.body.appendChild(element);
  return element;
}

const find = (element, id) => element.shadowRoot.querySelector(`[data-id="${id}"]`);

describe('c-corporate-hub-home', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('lists the request, the obligation and an empty agreements list', async () => {
    getHome.mockResolvedValue(HOME);
    const element = mount();
    await flush();

    const request = find(element, 'requests');
    expect(request.querySelector('a').getAttribute('href')).toBe('/a02000000000001AAA');
    expect(request.textContent).toContain('c.CorporateHub_Due_Overdue');
    expect(request.querySelector('div.slds-text-color_error')).not.toBeNull();
    expect(find(element, 'obligations').textContent).toContain('Annual report');
    expect(find(element, 'no-agreements')).not.toBeNull();
    expect(find(element, 'add-templates')).not.toBeNull();
    expect(find(element, 'privacy')).toBeNull();
  });

  it('shows open data subject requests and unreported breaches under Data Protection', async () => {
    getHome.mockResolvedValue({
      ...HOME,
      privacy: [
        {
          id: 'a05000000000001AAA',
          name: 'Data subject request: DSR-00001',
          due: '2000-01-01',
          status: 'Access'
        }
      ]
    });
    const element = mount();
    await flush();

    const privacy = find(element, 'privacy');
    expect(privacy.textContent).toContain('c.CorporateHub_Home_Privacy');
    expect(privacy.textContent).toContain('DSR-00001');
    expect(privacy.querySelector('a').getAttribute('href')).toBe('/a05000000000001AAA');
    expect(privacy.querySelector('div.slds-text-color_error')).not.toBeNull();
  });

  it('opens documents, obligations and agreements from tiles, data protection only when on', async () => {
    getHome.mockResolvedValue(HOME);
    const element = mount();
    await flush();
    getObjectInfos.emit({
      results: LIST_INFOS.map(([apiName, labelPlural]) => ({
        statusCode: 200,
        result: { apiName, labelPlural }
      }))
    });
    await flush();

    const grid = find(element, 'lists');
    expect(grid.groups.map((group) => group.name)).toEqual(['records']);
    expect(grid.groups[0].tiles.map((tile) => tile.name)).toEqual([
      'Library_Document__c',
      'Compliance_Obligation__c',
      'Agreement__c'
    ]);
    expect(grid.groups[0].tiles[0].label).toBe('Library Documents');
    expect(grid.groups[0].tiles[0].href).toBe('/lightning/o/Library_Document__c/list');

    getHome.mockResolvedValue({ ...HOME, dataProtection: true });
    const withPrivacy = mount();
    await flush();
    getObjectInfos.emit({
      results: LIST_INFOS.map(([apiName, labelPlural]) => ({
        statusCode: 200,
        result: { apiName, labelPlural }
      }))
    });
    await flush();
    const privacyGroup = find(withPrivacy, 'lists').groups[1];
    expect(privacyGroup.label).toBe('c.CorporateHub_Home_Privacy');
    expect(privacyGroup.tiles.map((tile) => tile.name)).toEqual([
      'Processing_Activity__c',
      'Data_Subject_Request__c',
      'Data_Breach__c'
    ]);
  });

  it('records I Have Read This and reloads', async () => {
    getHome.mockResolvedValue(HOME);
    acknowledge.mockResolvedValue(undefined);
    const element = mount();
    await flush();

    find(element, 'have-read').click();
    await flush();

    expect(acknowledge).toHaveBeenCalledWith({ acknowledgmentId: 'a03000000000001AAA' });
    expect(getHome).toHaveBeenCalledTimes(2);
  });

  it('adds missing templates for a manager and hides the button from others', async () => {
    getHome.mockResolvedValue(HOME);
    addMissingTemplates.mockResolvedValue(3);
    const element = mount();
    await flush();
    find(element, 'add-templates').click();
    await flush();
    expect(addMissingTemplates).toHaveBeenCalled();

    getHome.mockResolvedValue({ ...HOME, canManage: false });
    const other = mount();
    await flush();
    expect(find(other, 'add-templates')).toBeNull();
  });

  it('offers a first board before any exists, and only then', async () => {
    getHome.mockResolvedValue({ ...HOME, firstRun: true });
    let element = mount();
    await flush();
    expect(find(element, 'first-run').heading).toBe('c.CorporateHub_Home_FirstRunHeading');
    expect(find(element, 'first-run-new').label).toBe('c.CorporateHub_Home_FirstRunNew');
    document.body.removeChild(element);

    getHome.mockResolvedValue(HOME);
    element = mount();
    await flush();
    expect(find(element, 'first-run')).toBeNull();
  });

  it('shows the figures row, each figure a link to its list', async () => {
    getHome.mockResolvedValue({ ...HOME, figures: { overdue: 2, agreements: 5, boards: 1 } });
    const element = mount();
    await flush();

    const tiles = [...element.shadowRoot.querySelectorAll('[data-id="tiles"] c-barn-stat-tile')];
    expect(tiles.map((tile) => tile.label)).toEqual([
      'c.CorporateHub_Home_FigureToRead',
      'c.CorporateHub_Home_FigureOverdue',
      'c.CorporateHub_Home_FigureAgreements',
      'c.CorporateHub_Home_FigureBoards'
    ]);
    expect(tiles.map((tile) => tile.value)).toEqual([1, 2, 5, 1]);
    expect(tiles[0].href).toBe('/lightning/o/Policy_Acknowledgment__c/list');
    expect(tiles[1].href).toBe('/lightning/o/Compliance_Obligation__c/list');
  });

  it('shows no figures on the first-run panel', async () => {
    getHome.mockResolvedValue({ ...HOME, firstRun: true, figures: {} });
    const element = mount();
    await flush();

    expect(find(element, 'tiles')).toBeNull();
  });

  it('shows the error when the page cannot load', async () => {
    getHome.mockRejectedValue({ body: { message: 'No access' } });
    const element = mount();
    await flush();

    expect(find(element, 'error-message').message).toBe('No access');
  });

  it('shows the tool off panel in place of the page while Governance Hub is off', async () => {
    isOn.mockResolvedValueOnce(false);
    getHome.mockResolvedValue(HOME);
    const element = mount();
    await flush();

    expect(isOn).toHaveBeenCalledWith({ key: 'GovernanceHub' });
    expect(find(element, 'tool-off')).not.toBeNull();
    expect(find(element, 'tool-off').toolName).toBe('c.CorporateHub_Home_Title');
    expect(find(element, 'shell')).toBeNull();
  });

  it('shows the page while Governance Hub is on', async () => {
    isOn.mockResolvedValueOnce(true);
    getHome.mockResolvedValue(HOME);
    const element = mount();
    await flush();

    expect(find(element, 'tool-off')).toBeNull();
    expect(find(element, 'shell')).not.toBeNull();
  });
});
