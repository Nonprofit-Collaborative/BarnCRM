import tabApiNames from '@salesforce/apex/NamespaceUtil.tabApiNames';
import { loadTabNames, tabApiName, tabPageReference } from 'c/barnTabs';

jest.mock(
  '@salesforce/apex/NamespaceUtil.tabApiNames',
  () => ({
    default: jest.fn((params) =>
      Promise.resolve(Object.fromEntries(params.tabs.map((t) => [t, `barn__${t}`])))
    )
  }),
  { virtual: true }
);

describe('c/barnTabs', () => {
  it('opens a tab by the name Apex qualified, asking once per tab', async () => {
    expect(tabApiName('Record_Finder')).toBe('Record_Finder');
    const reference = await tabPageReference('Record_Finder', { c__x: '1' });
    expect(reference).toEqual({
      type: 'standard__navItemPage',
      attributes: { apiName: 'barn__Record_Finder' },
      state: { c__x: '1' }
    });
    await loadTabNames(['Record_Finder', 'Super_Importer']);
    expect(tabApiNames).toHaveBeenCalledTimes(2);
    expect(tabApiNames).toHaveBeenLastCalledWith({ tabs: ['Super_Importer'] });
    expect(tabApiName('Super_Importer')).toBe('barn__Super_Importer');
  });

  it('keeps the name as written when Apex fails', async () => {
    tabApiNames.mockImplementationOnce(() => Promise.reject(new Error('offline')));
    const reference = await tabPageReference('Receipts');
    expect(reference).toEqual({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Receipts' }
    });
  });
});
