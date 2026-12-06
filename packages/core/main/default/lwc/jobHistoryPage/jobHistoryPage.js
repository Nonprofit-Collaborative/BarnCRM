import { LightningElement } from 'lwc';
import TITLE from '@salesforce/label/c.Core_DataJobs_Heading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const LEARN_MORE_URL =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/admin-guide/job-history.md';

/**
 * The Job History tab: the standard page header, purpose line and About This Tool help around the
 * Job History list. Data Manager, Super Importer and Bulk Editor keep placing the list on its
 * own, as a card.
 */
export default class JobHistoryPage extends LightningElement {
  title = TITLE;
  learnMoreUrl = LEARN_MORE_URL;
  helpReady = isHelpLoaded('Core');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  get purpose() {
    return helpText('Core', 'Core_JobHistory_Purpose');
  }

  get helpBody() {
    return helpText('Core', 'Core_JobHistory_Help');
  }
}
