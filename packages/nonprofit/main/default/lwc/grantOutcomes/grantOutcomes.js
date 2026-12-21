import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getOutcomes from '@salesforce/apex/GrantOutcomeController.getOutcomes';
import setOutcome from '@salesforce/apex/GrantOutcomeController.setOutcome';
import { indicatorLines } from 'c/grantReportModel';
import { messageFrom as messageOf } from 'c/findCsv';

import TITLE from '@salesforce/label/c.Funders_Outcomes_Title';
import NONE from '@salesforce/label/c.Core_Shared_NoOutcome';
import SAVED from '@salesforce/label/c.Funders_Outcomes_Saved';
import PERIOD_LINE from '@salesforce/label/c.Funders_Outcomes_PeriodLine';
import NOT_SET from '@salesforce/label/c.Funders_Outcomes_NotSet';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const NONE_VALUE = '';

/**
 * The Logic Model Outcomes card on a grant's page: each
 * requirement with the Logic Models outcome or output it reports on, chosen here and saved by
 * record identifier, and that outcome's indicator results for the award period. Without Logic
 * Models the card is not drawn at all (modules-6).
 */
export default class GrantOutcomes extends LightningElement {
  helpReady = isHelpLoaded('Funders');

  @api recordId;

  labels = {
    title: TITLE,
    get noRequirements() {
      return helpText('Funders', 'Funders_Outcomes_NoRequirements');
    }
  };

  card;
  choices = {};
  savingId;
  errorMessage;
  isLoading = true;
  wiredCard;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Funders').then(() => {
        this.helpReady = true;
      });
    }
  }

  // Cached read; Save refreshes it with load().
  @wire(getOutcomes, { grantId: '$recordId' })
  receiveOutcomes(result) {
    this.wiredCard = result;
    const { data, error } = result;
    if (data) {
      this.card = data;
      this.choices = {};
      this.errorMessage = undefined;
    } else if (error) {
      this.card = undefined;
      this.errorMessage = messageOf(error, helpText('Funders', 'Funders_Outcomes_ErrorLoad'));
    }
    if (data || error) {
      this.isLoading = false;
    }
  }

  load() {
    return refreshApex(this.wiredCard);
  }

  get notInstalled() {
    return Boolean(this.card) && !this.card.available;
  }

  get showCard() {
    return !this.notInstalled;
  }

  get noRequirements() {
    return Boolean(this.card && this.card.available) && this.card.rows.length === 0;
  }

  get hasRows() {
    return Boolean(this.card && this.card.available) && this.card.rows.length > 0;
  }

  get rows() {
    const card = this.card || { rows: [], options: [] };
    const options = [{ label: NONE, value: NONE_VALUE }, ...(card.options || [])];
    const words = { periodLine: PERIOD_LINE, notSet: NOT_SET };
    return card.rows.map((row) => {
      const saved = row.outcomeId || NONE_VALUE;
      const value = Object.prototype.hasOwnProperty.call(this.choices, row.requirementId)
        ? this.choices[row.requirementId]
        : saved;
      const indicators = indicatorLines(row.outcome, words);
      return {
        id: row.requirementId,
        heading: `${row.name} (${row.type})`,
        chooseLabel: helpText('Funders', 'Funders_Outcomes_ChooseFor', row.name),
        options,
        value,
        canEdit: card.canEdit,
        readOnlyName: row.outcome ? `${row.outcome.model}: ${row.outcome.name}` : NONE,
        saveLabel: SAVE,
        saveDisabled: value === saved || this.savingId === row.requirementId,
        missing: row.missing,
        missingText: helpText('Funders', 'Funders_Outcomes_Missing'),
        indicators,
        noIndicators: Boolean(row.outcome) && indicators.length === 0,
        noIndicatorsText: helpText('Funders', 'Funders_Outcomes_NoIndicators')
      };
    });
  }

  handleChange(event) {
    this.choices = { ...this.choices, [event.target.dataset.id]: event.detail.value };
  }

  async handleSave(event) {
    const requirementId = event.currentTarget.dataset.id;
    this.savingId = requirementId;
    try {
      await setOutcome({ requirementId, outcomeId: this.choices[requirementId] || null });
      this.dispatchEvent(new ShowToastEvent({ title: SAVED, variant: 'success' }));
      await this.load();
    } catch (error) {
      this.dispatchEvent(
        new ShowToastEvent({
          title: messageOf(error, helpText('Funders', 'Funders_Outcomes_ErrorLoad')),
          variant: 'error',
          mode: 'sticky'
        })
      );
    } finally {
      this.savingId = undefined;
    }
  }
}
