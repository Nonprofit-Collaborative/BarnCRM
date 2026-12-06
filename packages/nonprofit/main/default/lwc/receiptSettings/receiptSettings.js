import { LightningElement, api, wire } from 'lwc';
import { gql, graphql } from 'lightning/graphql';
import TEMPLATE from '@salesforce/schema/Document_Template__c';
import TEMPLATE_TYPE from '@salesforce/schema/Document_Template__c.Kind__c';
import TEMPLATE_BODY from '@salesforce/schema/Document_Template__c.Body__c';
import TEMPLATE_ACTIVE from '@salesforce/schema/Document_Template__c.Active__c';
import RUN from '@salesforce/schema/Merge_Journal__c';
import RUN_KIND from '@salesforce/schema/Merge_Journal__c.Kind__c';
import RUN_YEAR from '@salesforce/schema/Merge_Journal__c.Statement_Year__c';
import RUN_STATUS from '@salesforce/schema/Merge_Journal__c.Status__c';
import RUN_DONORS from '@salesforce/schema/Merge_Journal__c.Processed__c';
import RUN_ISSUED from '@salesforce/schema/Merge_Journal__c.Produced__c';
import RUN_ERRORS from '@salesforce/schema/Merge_Journal__c.Errors__c';
import getCanManageTemplates from '@salesforce/apex/ReceiptController.getCanManageTemplates';
import restoreDefaultTemplates from '@salesforce/apex/ReceiptController.restoreDefaultTemplates';
import saveTemplate from '@salesforce/apex/ReceiptController.saveTemplate';
import previewTemplate from '@salesforce/apex/ReceiptController.previewTemplate';
import activateTemplate from '@salesforce/apex/ReceiptController.activateTemplate';
import getDefaultStatementYear from '@salesforce/apex/ReceiptController.getDefaultStatementYear';
import startStatementRun from '@salesforce/apex/ReceiptController.startStatementRun';

import TEMPLATES_TAB from '@salesforce/label/c.Giving_Receipt_TemplatesTab';
import STATEMENTS_TAB from '@salesforce/label/c.Giving_Receipt_StatementsTab';
import RESTORE from '@salesforce/label/c.Giving_Receipt_RestoreButton';
import LETTER_PICKER from '@salesforce/label/c.Giving_Receipt_LetterPicker';
import LETTER_OPTION from '@salesforce/label/c.Core_Format_Parenthetical';
import LETTER_OPTION_OFF from '@salesforce/label/c.Giving_Receipt_LetterOptionOff';
import EDITOR from '@salesforce/label/c.Giving_Receipt_EditorLabel';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import USE_LETTER from '@salesforce/label/c.Giving_Receipt_UseLetterButton';
import PREVIEW from '@salesforce/label/c.Core_BulkUpdate_Preview';
import PREVIEW_HEADING from '@salesforce/label/c.Giving_Receipt_PreviewHeading';
import STATEMENT_YEAR from '@salesforce/label/c.Giving_Receipt_StatementYear';
import GENERATE from '@salesforce/label/c.Core_Shared_Generate';
import REFRESH from '@salesforce/label/c.Core_OrgOptimizer_Refresh';
import COLUMN_RUN from '@salesforce/label/c.Giving_Acknowledgments_ColumnRun';
import COLUMN_YEAR from '@salesforce/label/c.Giving_Receipt_ColumnYear';
import COLUMN_STATUS from '@salesforce/label/c.Core_ImportRow_StatusLabel';
import COLUMN_DONORS from '@salesforce/label/c.Giving_DonorLevels_ColumnDonors';
import COLUMN_ISSUED from '@salesforce/label/c.Giving_Receipt_ColumnIssued';
import COLUMN_ERRORS from '@salesforce/label/c.Core_OrgOptimizer_Errors';
import NO_RUNS from '@salesforce/label/c.Giving_Receipt_NoRuns';
import NO_TEMPLATES_HEADING from '@salesforce/label/c.Giving_Receipt_NoTemplatesHeading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const TOKENS = [
  '{{OrganizationName}}',
  '{{OrganizationAddress}}',
  '{{OrganizationTaxId}}',
  '{{PlaceOfIssue}}',
  '{{SignerName}}',
  '{{SignerTitle}}',
  '{{DonorName}}',
  '{{ReceiptNumber}}',
  '{{IssueDate}}',
  '{{StatementYear}}',
  '{{Amount}}',
  '{{GiftDate}}',
  '{{GiftType}}',
  '{{GiftLines}}'
];

/**
 * What the editor offers: only what the PDF rendering service prints. No images, fonts, sizes or colors, because
 * the renderer accepts no web fonts and no `data:` images.
 */
const FORMATS = ['bold', 'italic', 'underline', 'list', 'indent', 'align', 'link', 'header'];

// The letters and the recent runs, read as the user through GraphQL, every name
// from a schema import (A1) so the queries work with any namespace.
const TEMPLATE_OBJECT = TEMPLATE.objectApiName;
const RUN_OBJECT = RUN.objectApiName;
const RECENT_RUNS = 10;
// Statement runs are Run Log rows of this kind (ReceiptRunService.KIND); every Run Log read names its kind.
const RECEIPT_RUN_KIND = 'Receipt Run';
// Receipt letters are the document templates of the two receipt kinds (GivingDocumentTemplates.KINDS).
const RECEIPT_KINDS = '"Per gift", "Consolidated statement"';

const TEMPLATES_QUERY = gql`
  query receiptTemplates {
    uiapi {
      query {
        ${TEMPLATE_OBJECT}(
          where: { ${TEMPLATE_TYPE.fieldApiName}: { in: [${RECEIPT_KINDS}] } }
          orderBy: { ${TEMPLATE_TYPE.fieldApiName}: { order: ASC }, Name: { order: ASC } }
          first: 2000
        ) {
          edges {
            node {
              Id
              Name {
                value
              }
              ${TEMPLATE_TYPE.fieldApiName} {
                value
              }
              ${TEMPLATE_BODY.fieldApiName} {
                value
              }
              ${TEMPLATE_ACTIVE.fieldApiName} {
                value
              }
            }
          }
        }
      }
    }
  }
`;

const RUNS_QUERY = gql`
  query receiptRuns {
    uiapi {
      query {
        ${RUN_OBJECT}(
          where: { ${RUN_KIND.fieldApiName}: { eq: "${RECEIPT_RUN_KIND}" } }
          orderBy: { CreatedDate: { order: DESC } }
          first: ${RECENT_RUNS}
        ) {
          edges {
            node {
              Id
              Name {
                value
              }
              ${RUN_YEAR.fieldApiName} {
                value
              }
              ${RUN_STATUS.fieldApiName} {
                value
              }
              ${RUN_DONORS.fieldApiName} {
                value
              }
              ${RUN_ISSUED.fieldApiName} {
                value
              }
              ${RUN_ERRORS.fieldApiName} {
                value
              }
            }
          }
        }
      }
    }
  }
`;

const valueOf = (node, field) => {
  const name = typeof field === 'string' ? field : field.fieldApiName;
  return node[name] ? node[name].value : null;
};

/** A count as a whole number, blank as 0 (as the run history always showed it). */
const countOf = (node, field) => Math.trunc(Number(valueOf(node, field)) || 0);

function templateOf(node) {
  return {
    id: node.Id,
    name: valueOf(node, 'Name'),
    type: valueOf(node, TEMPLATE_TYPE),
    body: valueOf(node, TEMPLATE_BODY),
    active: valueOf(node, TEMPLATE_ACTIVE) === true
  };
}

function runOf(node) {
  return {
    id: node.Id,
    name: valueOf(node, 'Name'),
    statementYear: countOf(node, RUN_YEAR),
    status: valueOf(node, RUN_STATUS),
    donorsProcessed: countOf(node, RUN_DONORS),
    receiptsIssued: countOf(node, RUN_ISSUED),
    errors: countOf(node, RUN_ERRORS)
  };
}

/** A statement run's Status__c value as a word of the suite status vocabulary (c/barnStatus). */
const TONE_BY_STATUS = {
  Queued: 'queued',
  Running: 'running',
  Completed: 'completed',
  'Completed with errors': 'warning',
  Failed: 'failed'
};

/**
 * The Receipts and Letters section of Fundraising Settings: the letters, and the year end run.
 *
 * The letter is edited as rich text, and the letterhead is not in it: the package prints the
 * organization's name, address and logo above every document. The panel also does
 * not offer a way to edit the tax sentences. They are not on this screen because they are not
 * editable: whatever the letter says, BarnCRM adds what IRS Publication 1771 requires. The note under the editor says so, so that an administrator looking for them stops
 * looking rather than typing them in twice.
 */
export default class ReceiptSettings extends LightningElement {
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

  /**
   * What Giving needs from Setup, shown by Core's settingsSetupNotes with its Open in Setup
   * link. Giving's permission sets are given on the Access page, so they need no note here.
   */
  setupNotes = [
    {
      key: 'recordPages',
      get what() {
        return helpText('Giving', 'Giving_SetupNote_RecordPages_What');
      },
      get why() {
        return helpText('Giving', 'Giving_SetupNote_RecordPages_Why');
      },
      get steps() {
        return helpText('Giving', 'Giving_SetupNote_RecordPages_Steps');
      },
      link: 'lightningPages'
    }
  ];

  labels = {
    get pageTitle() {
      return helpText('Giving', 'Giving_Receipt_PageTitle');
    },
    get pageIntro() {
      return helpText('Giving', 'Giving_Receipt_PageIntro');
    },
    templatesTab: TEMPLATES_TAB,
    statementsTab: STATEMENTS_TAB,
    get noTemplates() {
      return helpText('Giving', 'Giving_Receipt_NoTemplates');
    },
    noTemplatesHeading: NO_TEMPLATES_HEADING,
    restore: RESTORE,
    get readOnly() {
      return helpText('Giving', 'Giving_Receipt_NoTemplatePermission');
    },
    letterPicker: LETTER_PICKER,
    editor: EDITOR,
    get letterheadNote() {
      return helpText('Giving', 'Giving_Receipt_LetterheadNote');
    },
    save: SAVE,
    useLetter: USE_LETTER,
    preview: PREVIEW,
    previewHeading: PREVIEW_HEADING,
    get previewNote() {
      return helpText('Giving', 'Giving_Receipt_PreviewNote');
    },
    get taxNote() {
      return helpText('Giving', 'Giving_Receipt_TaxNote');
    },
    get tokensIntro() {
      return helpText('Giving', 'Giving_Receipt_TokensIntro');
    },
    statementYear: STATEMENT_YEAR,
    generate: GENERATE,
    refresh: REFRESH,
    columnRun: COLUMN_RUN,
    columnYear: COLUMN_YEAR,
    columnStatus: COLUMN_STATUS,
    columnDonors: COLUMN_DONORS,
    columnIssued: COLUMN_ISSUED,
    columnErrors: COLUMN_ERRORS,
    noRuns: NO_RUNS,
    get noRunsMessage() {
      return helpText('Giving', 'Giving_Receipt_NoRunsMessage');
    }
  };

  templates = [];
  /** Each query's refresh function, from its wire result. */
  refreshTemplates;
  runs = [];
  refreshRuns;
  selectedTemplateId;
  draftBody = '';
  previewHtml;
  statementYear;
  working = false;
  loadError;
  resultMessage;
  resultVariant;
  canManage = false;
  permissionKnown = false;

  tokens = TOKENS;
  formats = FORMATS;

  @wire(graphql, { query: TEMPLATES_QUERY })
  handleTemplates(result) {
    this.refreshTemplates = result.refresh;
    if (result.errors && result.errors.length) {
      this.loadError = helpText('Giving', 'Giving_Receipt_UnexpectedError');
    } else if (result.data) {
      this.templates = result.data.uiapi.query[TEMPLATE_OBJECT].edges.map(({ node }) =>
        templateOf(node)
      );
      this.loadError = undefined;
      if (!this.selectedTemplateId && this.templates.length > 0) {
        this.selectTemplate(this.templates[0]);
      }
    }
  }

  @wire(getCanManageTemplates)
  handleCanManage({ data, error }) {
    if (data !== undefined || error) {
      this.canManage = data === true;
      this.permissionKnown = true;
    }
  }

  @wire(graphql, { query: RUNS_QUERY })
  handleRuns(result) {
    this.refreshRuns = result.refresh;
    if (result.data) {
      this.runs = result.data.uiapi.query[RUN_OBJECT].edges.map(({ node }) => runOf(node));
    }
  }

  @wire(getDefaultStatementYear)
  handleDefaultYear({ data }) {
    if (data && this.statementYear === undefined) {
      this.statementYear = data;
    }
  }

  get templateOptions() {
    return this.templates.map((template) => ({
      label: (template.active ? LETTER_OPTION : LETTER_OPTION_OFF)
        .replace('{0}', template.name)
        .replace('{1}', template.type),
      value: template.id
    }));
  }

  get selectedTemplate() {
    return this.templates.find((template) => template.id === this.selectedTemplateId);
  }

  get showUseLetter() {
    const template = this.selectedTemplate;
    return !!template && !template.active;
  }

  get busy() {
    return this.working;
  }

  /** Saving and switching a letter on both need the manage settings permission. */
  get cannotEdit() {
    return this.working || !this.canManage;
  }

  /** Said in words once the answer is known, rather than only greying the buttons out. */
  get readOnly() {
    return this.permissionKnown && !this.canManage;
  }

  get hasTemplates() {
    return this.templates.length > 0;
  }

  get hasRuns() {
    return this.runs.length > 0;
  }

  get runRows() {
    return this.runs.map((run) => ({ ...run, tone: TONE_BY_STATUS[run.status] || 'neutral' }));
  }

  selectTemplate(template) {
    this.selectedTemplateId = template.id;
    this.draftBody = template.body;
    this.previewHtml = undefined;
  }

  handleTemplateChange(event) {
    const chosen = this.templates.find((template) => template.id === event.detail.value);
    if (chosen) {
      this.selectTemplate(chosen);
    }
  }

  handleBodyChange(event) {
    this.draftBody = event.target.value;
  }

  handleYearChange(event) {
    this.statementYear = parseInt(event.detail.value, 10);
  }

  /**
   * The recovery path for an install whose bootstrap step failed. The letters are created at
   * install; this is the button that says so out loud when they are not there.
   */
  async handleRestore() {
    await this.act(
      () => restoreDefaultTemplates(),
      helpText('Giving', 'Giving_Receipt_RestoredMessage'),
      'refreshTemplates'
    );
  }

  async handleSave() {
    await this.act(
      () => saveTemplate({ templateId: this.selectedTemplateId, body: this.draftBody }),
      helpText('Giving', 'Giving_Receipt_SavedMessage'),
      'refreshTemplates'
    );
  }

  /** The draft as it stands, unsaved, filled in for a sample gift. */
  async handlePreview() {
    const template = this.selectedTemplate;
    this.working = true;
    this.showResult();
    try {
      this.previewHtml = await previewTemplate({
        receiptType: template ? template.type : undefined,
        body: this.draftBody
      });
    } catch (error) {
      this.previewHtml = undefined;
      this.showResult(this.messageOf(error), 'error');
    } finally {
      this.working = false;
    }
  }

  async handleActivate() {
    await this.act(
      () => activateTemplate({ templateId: this.selectedTemplateId }),
      helpText('Giving', 'Giving_Receipt_ActivatedMessage'),
      'refreshTemplates'
    );
  }

  async handleGenerate() {
    await this.act(
      () => startStatementRun({ statementYear: this.statementYear }),
      helpText('Giving', 'Giving_Receipt_StartedMessage'),
      'refreshRuns'
    );
  }

  async handleRefreshRuns() {
    await this.reread('refreshRuns');
  }

  /** Reads a list again through its query's refresh function, once the wire has given one. */
  async reread(refreshName) {
    const refresh = this[refreshName];
    if (refresh) {
      await refresh();
    }
  }

  /**
   * Every write is the same four steps, so they are written once. The outcome stays on the page
   * as a notice above the tabs rather than a toast that disappears.
   */
  async act(call, successMessage, refreshName) {
    this.working = true;
    this.showResult();
    try {
      await call();
      this.showResult(successMessage, 'success');
      await this.reread(refreshName);
    } catch (error) {
      this.showResult(this.messageOf(error), 'error');
    } finally {
      this.working = false;
    }
  }

  showResult(message, variant) {
    this.resultMessage = message;
    this.resultVariant = variant;
  }

  messageOf(error) {
    if (error && error.body && error.body.message) {
      return error.body.message;
    }
    return helpText('Giving', 'Giving_Receipt_UnexpectedError');
  }
}
