import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import isOn from '@salesforce/apex/FeatureController.isOn';
import getSettingsLink from '@salesforce/apex/SettingsController.getSettingsLink';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

/**
 * Whether the Core tool with this key (`DataManager`, `DuplicateReview`) is turned on in BarnCRM
 * Settings. Reads as on when the answer cannot be had, so a page never hides itself over a
 * failed check: the permission sets that open the tool are what guard it.
 */
export function toolIsOn(key) {
  return Promise.resolve()
    .then(() => isOn({ key }))
    .then(
      (on) => on !== false,
      () => true
    );
}

/** The switch that turns each tool on, and the BarnCRM Settings section it sits in. */
const SWITCHES = {
  DataManager: { label: 'Turn on Data Manager', section: 'Data Manager' },
  DuplicateReview: { label: 'Turn on Duplicate Manager', section: 'Duplicate Manager' },
  GovernanceHub: { label: 'Turn on Governance Hub', section: 'Governance Hub' }
};

/**
 * What a Core tool page shows in place of the tool while the tool is turned off: the tool's
 * name and a short line naming the switch in BarnCRM Settings that turns it on, with an Open
 * BarnCRM Settings button for people who hold Manage BarnCRM Settings. `toolKey` is the key
 * given to `toolIsOn`.
 */
export default class ToolOffPanel extends NavigationMixin(LightningElement) {
  @api toolName;
  @api toolKey;

  helpReady = isHelpLoaded('Core');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  get switchInfo() {
    return SWITCHES[this.toolKey];
  }

  get message() {
    const info = this.switchInfo;
    if (!info) {
      return (helpText('Core', 'Core_Feature_ToolOff') || '').replace('{0}', this.toolName || '');
    }
    return (helpText('Core', 'Core_Feature_ToolOffSwitch') || '')
      .replace('{0}', this.toolName || '')
      .replace('{1}', info.label)
      .replace('{2}', info.section);
  }

  get showSettingsButton() {
    return canManageSettings === true && Boolean(this.switchInfo);
  }

  get openSettingsLabel() {
    return helpText('Core', 'Core_Feature_ToolOffOpenSettings');
  }

  async handleOpenSettings() {
    try {
      const link = await getSettingsLink();
      this[NavigationMixin.Navigate]({
        type: 'standard__navItemPage',
        attributes: { apiName: link.tabApiName },
        state: { [link.sectionKey]: this.switchInfo.section }
      });
    } catch {
      // The notice above still names the switch; the button is only a shortcut.
    }
  }
}
