import { LightningElement, api } from 'lwc';
import getMissingStandardAccess from '@salesforce/apex/AccessController.getMissingStandardAccess';
import CHECK_AGAIN from '@salesforce/label/c.Core_SuiteChoice_CheckAgain';
import CHECKING from '@salesforce/label/c.Core_AccessExplorer_Loading';
import NEEDED_TITLE from '@salesforce/label/c.Core_Access_StandardNeededTitle';
import NEW_TAB from '@salesforce/label/c.Core_Kit_NewTab';
import OPEN_IN_SETUP from '@salesforce/label/c.Core_SetupNote_OpenInSetup';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { setupPath } from 'c/setupLinks';

/**
 * After someone is given BarnCRM access: which standard Salesforce access they still lack for
 * it, with the Setup steps that give it, or that nothing is missing. It only reads; the admin
 * makes the change in Setup and selects Check Again, which also finds what a module's own
 * permission sets need once they have followed the role.
 *
 * Checks once when it is placed on the page, so a host shows it only after access was given
 * and takes it off before the next change.
 */
export default class StandardAccessCheck extends LightningElement {
  /** The person to check. */
  @api userId;

  labels = {
    checkAgain: CHECK_AGAIN,
    checking: CHECKING,
    neededTitle: NEEDED_TITLE,
    newTab: NEW_TAB,
    openInSetup: OPEN_IN_SETUP
  };
  permissionSetsUrl = setupPath('permissionSets');

  helpReady = isHelpLoaded('Core');
  checking = false;
  /** The last answer from Apex, or undefined before the first and after a failed call. */
  result;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.check();
  }

  async check() {
    this.checking = true;
    try {
      this.result = await getMissingStandardAccess({ userId: this.userId });
    } catch {
      this.result = undefined;
    } finally {
      this.checking = false;
    }
  }

  get answered() {
    return !this.checking;
  }

  /** Why there is no answer, or null when there is one. */
  get problem() {
    if (this.result && this.result.success) {
      return null;
    }
    return (
      (this.result && this.result.message) || helpText('Core', 'Core_Access_StandardUnreadable')
    );
  }

  get missing() {
    return (this.result && this.result.missingStandardAccess) || [];
  }

  get isMissing() {
    return this.missing.length > 0;
  }

  get completeMessage() {
    return helpText('Core', 'Core_Access_StandardComplete', this.result.userName);
  }

  get missingMessage() {
    return helpText('Core', 'Core_Access_StandardMissing', this.result.userName);
  }

  get steps() {
    return [
      helpText('Core', 'Core_Access_StandardStep1'),
      helpText('Core', 'Core_Access_StandardStep2'),
      helpText('Core', 'Core_Access_StandardStep3'),
      helpText('Core', 'Core_Access_StandardStep4', this.result.userName),
      helpText('Core', 'Core_Access_StandardStep5')
    ];
  }

  handleCheckAgain() {
    return this.check();
  }
}
