import { LightningElement, api } from 'lwc';

// Stands in for c/organizationAddressSettings in the settings console tests. It counts refresh()
// calls, the way a mounted panel re-reads its data when the console asks.
export default class OrganizationAddressSettings extends LightningElement {
  static refreshCount = 0;

  @api
  refresh() {
    OrganizationAddressSettings.refreshCount += 1;
  }
}
