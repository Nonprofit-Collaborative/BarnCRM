import { LightningElement, api } from 'lwc';
import isOn from '@salesforce/apex/FeatureController.isOn';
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

/**
 * What a Core tool page shows in place of the tool while the tool is turned off: the tool's
 * name and a short line saying an administrator turns it on in BarnCRM Settings.
 */
export default class ToolOffPanel extends LightningElement {
  @api toolName;

  helpReady = isHelpLoaded('Core');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  get message() {
    return (helpText('Core', 'Core_Feature_ToolOff') || '').replace('{0}', this.toolName || '');
  }
}
