import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import DONOR_LEVEL from '@salesforce/schema/Donor_Level__c';
import { refreshApex } from '@salesforce/apex';
import getLadder from '@salesforce/apex/DonorLevelController.getLadder';
import recalculate from '@salesforce/apex/DonorLevelController.recalculate';

import TITLE from '@salesforce/label/c.Core_SettingsGroup_DonorLevels';
import MEASURED_ON from '@salesforce/label/c.Giving_DonorLevels_MeasuredOn';
import LAST_RECALCULATED from '@salesforce/label/c.Giving_DonorLevels_LastRecalculated';
import NEVER_RECALCULATED from '@salesforce/label/c.Giving_DonorLevels_NeverRecalculated';
import NEW_LEVEL from '@salesforce/label/c.Giving_DonorLevels_NewLevel';
import RECALCULATE from '@salesforce/label/c.Giving_DonorLevels_Recalculate';
import COLUMN_LEVEL from '@salesforce/label/c.Giving_DonorLevels_ColumnLevel';
import COLUMN_FROM from '@salesforce/label/c.Core_SetupChanges_From';
import EMPTY_HEADING from '@salesforce/label/c.Giving_DonorLevels_EmptyHeading';
import COLUMN_UP_TO from '@salesforce/label/c.Giving_DonorLevels_ColumnUpTo';
import COLUMN_DONORS from '@salesforce/label/c.Giving_DonorLevels_ColumnDonors';
import COLUMN_ACTIVE from '@salesforce/label/c.Core_MatchLogic_Active';
import TOP_OF_LADDER from '@salesforce/label/c.Giving_DonorLevels_TopOfLadder';
import INACTIVE from '@salesforce/label/c.Core_MatchLogic_Inactive';
import { bodyMessage } from 'c/findCsv';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

/**
 * The ladder, as Maria reads it: every rung lowest first, how many donors are on each, what the
 * levels are measured on, when everybody was last placed, and the button that places them now.
 *
 * The rungs themselves are edited as records, so this page navigates to them rather than carrying
 * a second editor.
 */
export default class DonorLevels extends NavigationMixin(LightningElement) {
  /** True inside another page: a section with no card or icon of its own. */
  @api embedded = false;
  helpReady = isHelpLoaded('Giving');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Giving').then(() => {
        this.helpReady = true;
      });
    }
  }

  labels = {
    title: TITLE,
    get intro() {
      return helpText('Giving', 'Giving_DonorLevels_Intro');
    },
    measuredOn: MEASURED_ON,
    lastRecalculated: LAST_RECALCULATED,
    never: NEVER_RECALCULATED,
    get off() {
      return helpText('Giving', 'Giving_DonorLevels_Off');
    },
    get empty() {
      return helpText('Giving', 'Giving_DonorLevels_Empty');
    },
    emptyHeading: EMPTY_HEADING,
    newLevel: NEW_LEVEL,
    recalculate: RECALCULATE,
    columnLevel: COLUMN_LEVEL,
    columnFrom: COLUMN_FROM,
    columnUpTo: COLUMN_UP_TO,
    columnDonors: COLUMN_DONORS,
    columnActive: COLUMN_ACTIVE,
    topOfLadder: TOP_OF_LADDER,
    inactive: INACTIVE
  };

  ladder;
  wiredLadder;
  errorMessage;
  noticeMessage;
  busy = false;

  @wire(getLadder)
  wiredResult(result) {
    this.wiredLadder = result;
    if (result.data) {
      this.ladder = result.data;
      this.errorMessage = undefined;
      // A view saying "off" may be one cached before donor levels were turned on in Settings:
      // ask the server once for a fresh one.
      if (result.data.enabled === false && !this.checkedOff) {
        this.checkedOff = true;
        refreshApex(result);
      }
    }
    if (result.error) {
      this.errorMessage = bodyMessage(
        result.error,
        helpText('Giving', 'Giving_DonorLevels_ActionFailed')
      );
    }
  }

  get hasLadder() {
    return !!(this.ladder && this.ladder.rungs && this.ladder.rungs.length);
  }

  get isEmpty() {
    return !!this.ladder && !this.hasLadder;
  }

  get showOffNotice() {
    return !!this.ladder && this.ladder.enabled === false;
  }

  get sourceFieldLabel() {
    return this.ladder ? this.ladder.sourceFieldLabel : '';
  }

  get lastRecalculatedText() {
    if (!this.ladder || !this.ladder.lastRecalculated) {
      return this.labels.never;
    }
    return new Date(this.ladder.lastRecalculated).toLocaleString();
  }

  /**
   * The rungs with the two things a raw record cannot say: the top rung has no ceiling, and an
   * inactive rung is still shown so that nobody wonders where it went.
   */
  get rungs() {
    if (!this.hasLadder) {
      return [];
    }
    return this.ladder.rungs.map((rung) => ({
      ...rung,
      isTopOfLadder: rung.maximumAmount === null || rung.maximumAmount === undefined,
      activeText: rung.active ? '' : this.labels.inactive
    }));
  }

  get recalculateDisabled() {
    return this.busy || !this.ladder || !this.ladder.canRecalculate || !this.ladder.enabled;
  }

  get hasError() {
    return !!this.errorMessage;
  }

  get hasNotice() {
    return !!this.noticeMessage;
  }

  handleNewLevel() {
    this[NavigationMixin.Navigate]({
      type: 'standard__objectPage',
      attributes: { objectApiName: DONOR_LEVEL.objectApiName, actionName: 'new' }
    });
  }

  handleOpenRung(event) {
    this[NavigationMixin.Navigate]({
      type: 'standard__recordPage',
      attributes: {
        recordId: event.currentTarget.dataset.recordId,
        objectApiName: DONOR_LEVEL.objectApiName,
        actionName: 'view'
      }
    });
  }

  handleRecalculate() {
    this.busy = true;
    this.errorMessage = undefined;
    this.noticeMessage = undefined;
    return recalculate()
      .then(() => {
        this.noticeMessage = helpText('Giving', 'Giving_DonorLevels_RecalculateStarted');
        return refreshApex(this.wiredLadder);
      })
      .catch((error) => {
        this.errorMessage = bodyMessage(
          error,
          helpText('Giving', 'Giving_DonorLevels_ActionFailed')
        );
      })
      .finally(() => {
        this.busy = false;
      });
  }
}
