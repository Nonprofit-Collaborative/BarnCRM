import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfos } from 'lightning/uiObjectInfoApi';
import getHome from '@salesforce/apex/CorporateHubController.getHome';
import BOARD from '@salesforce/schema/Board__c';
import ACKNOWLEDGMENT from '@salesforce/schema/Policy_Acknowledgment__c';
import OBLIGATION from '@salesforce/schema/Compliance_Obligation__c';
import AGREEMENT from '@salesforce/schema/Agreement__c';
import DOCUMENT from '@salesforce/schema/Library_Document__c';
import PROCESSING from '@salesforce/schema/Processing_Activity__c';
import SUBJECT_REQUEST from '@salesforce/schema/Data_Subject_Request__c';
import BREACH from '@salesforce/schema/Data_Breach__c';
import acknowledge from '@salesforce/apex/CorporateHubController.acknowledge';
import addMissingTemplates from '@salesforce/apex/CorporateHubController.addMissingTemplates';
import { messageFrom } from 'c/findCsv';
import { iconFor } from 'c/barnIcons';
import { recordHref } from 'c/barnFormat';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { toolIsOn } from 'c/toolOffPanel';
import { DUE_NONE, DUE_OVERDUE, DUE_TODAY, dueState, todayIso } from 'c/corporateHubModel';

const HELP_PACKAGES = ['CorporateHub'];

/**
 * The lists the page opens: the records every Governance Hub user keeps, then the data
 * protection lists, shown only with the Data protection (GDPR) setting on. A tile's name is the
 * object as written (its icon key), its label the object's plural, so a list the person cannot
 * read is left out.
 */
const RECORD_LISTS = [
  {
    name: 'Library_Document__c',
    object: DOCUMENT,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_DocumentsTile')
  },
  {
    name: 'Compliance_Obligation__c',
    object: OBLIGATION,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_ObligationsTile')
  },
  {
    name: 'Agreement__c',
    object: AGREEMENT,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_AgreementsTile')
  }
];
const PRIVACY_LISTS = [
  {
    name: 'Processing_Activity__c',
    object: PROCESSING,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_ProcessingTile')
  },
  {
    name: 'Data_Subject_Request__c',
    object: SUBJECT_REQUEST,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_RequestsTile')
  },
  {
    name: 'Data_Breach__c',
    object: BREACH,
    help: () => helpText('CorporateHub', 'CorporateHub_Home_BreachesTile')
  }
];
const LIST_OBJECTS = [...RECORD_LISTS, ...PRIVACY_LISTS].map((list) => list.object.objectApiName);

/** When a line is due, in words. */
function dueText(dateIso, today) {
  const due = dueState(dateIso, today);
  if (due.state === DUE_NONE) {
    return helpText('CorporateHub', 'CorporateHub_Due_None');
  }
  if (due.state === DUE_OVERDUE) {
    return helpText('CorporateHub', 'CorporateHub_Due_Overdue', due.count);
  }
  if (due.state === DUE_TODAY) {
    return helpText('CorporateHub', 'CorporateHub_Due_Today');
  }
  return helpText('CorporateHub', 'CorporateHub_Due_InDays', due.count);
}

/**
 * The Governance Hub page: the policies the person is asked to read, with
 * I Have Read This; the compliance obligations due in the next 60 days; the agreements whose
 * notice or end date is in the next 90; and, for a holder of Manage Governance Hub, Add Missing
 * Templates. The lists come from `CorporateHubController.getHome`. Before the first board or
 * committee, a first-run panel offers New Board or Committee. Tiles open the library documents,
 * compliance obligations and agreements, and, with Data protection (GDPR) on, the data
 * protection lists. While Governance Hub is turned off in BarnCRM Settings, the page shows the
 * short "this tool is off" panel instead, as the other Core tools do.
 */
export default class CorporateHubHome extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded(HELP_PACKAGES);
  icon = iconFor('Governance_Hub');
  toolOff = false;
  home;
  isLoading = true;
  isWorking = false;
  errorMessage;
  objectInfos = {};

  /** The plural names of the lists the person can read, for the tiles. */
  @wire(getObjectInfos, { objectApiNames: LIST_OBJECTS })
  wiredInfos({ data }) {
    const infos = {};
    ((data && data.results) || []).forEach((entry) => {
      if (entry && entry.statusCode === 200 && entry.result) {
        infos[entry.result.apiName] = entry.result;
      }
    });
    this.objectInfos = infos;
  }

  /** The list tiles: records always, data protection only with its setting on. */
  get listGroups() {
    const groups = [
      {
        name: 'records',
        label: helpText('CorporateHub', 'CorporateHub_Home_RecordsGroup'),
        tiles: this.listTiles(RECORD_LISTS)
      }
    ];
    if (this.home && this.home.dataProtection === true) {
      groups.push({
        name: 'data-protection',
        label: helpText('CorporateHub', 'CorporateHub_Home_Privacy'),
        tiles: this.listTiles(PRIVACY_LISTS)
      });
    }
    return groups;
  }

  listTiles(lists) {
    return lists
      .filter((list) => this.objectInfos[list.object.objectApiName])
      .map((list) => ({
        name: list.name,
        label: this.objectInfos[list.object.objectApiName].labelPlural,
        description: list.help(),
        iconName: iconFor(list.name),
        href: listHref(list.object)
      }));
  }

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp(HELP_PACKAGES).then(() => {
        this.helpReady = true;
      });
    }
    toolIsOn('GovernanceHub').then((on) => {
      this.toolOff = !on;
    });
    this.load();
  }

  get labels() {
    return {
      title: helpText('CorporateHub', 'CorporateHub_Home_Title'),
      intro: helpText('CorporateHub', 'CorporateHub_Home_Intro'),
      requests: helpText('CorporateHub', 'CorporateHub_Home_Requests'),
      noRequests: helpText('CorporateHub', 'CorporateHub_Home_NoRequests'),
      obligations: helpText('CorporateHub', 'CorporateHub_Home_Obligations'),
      noObligations: helpText('CorporateHub', 'CorporateHub_Home_NoObligations'),
      agreements: helpText('CorporateHub', 'CorporateHub_Home_Agreements'),
      noAgreements: helpText('CorporateHub', 'CorporateHub_Home_NoAgreements'),
      privacy: helpText('CorporateHub', 'CorporateHub_Home_Privacy'),
      haveRead: helpText('CorporateHub', 'CorporateHub_Home_HaveRead'),
      addTemplates: helpText('CorporateHub', 'CorporateHub_Home_AddTemplates'),
      firstRunHeading: helpText('CorporateHub', 'CorporateHub_Home_FirstRunHeading'),
      firstRunMessage: helpText('CorporateHub', 'CorporateHub_Home_FirstRunMessage'),
      firstRunNew: helpText('CorporateHub', 'CorporateHub_Home_FirstRunNew')
    };
  }

  /** True while Governance Hub is turned off: the page shows the "this tool is off" panel. */
  get showToolOff() {
    return this.toolOff && this.helpReady;
  }

  /** True before the org's first board or committee, for someone who may create one. */
  get firstRun() {
    return this.home?.firstRun === true;
  }

  handleNewBoard() {
    this[NavigationMixin.Navigate]({
      type: 'standard__objectPage',
      attributes: { objectApiName: BOARD.objectApiName, actionName: 'new' }
    });
  }

  async load() {
    this.isLoading = true;
    try {
      this.home = await getHome();
      this.errorMessage = undefined;
    } catch (error) {
      this.home = undefined;
      this.errorMessage = messageFrom(
        error,
        helpText('CorporateHub', 'CorporateHub_Error_Generic')
      );
    } finally {
      this.isLoading = false;
    }
  }

  decorate(rows) {
    const today = todayIso();
    return (rows || []).map((row) => ({
      ...row,
      href: recordHref(row.recordId || row.id),
      dueText: dueText(row.due, today),
      dueClass: dueState(row.due, today).state === DUE_OVERDUE ? 'slds-text-color_error' : ''
    }));
  }

  get requests() {
    return this.decorate(this.home && this.home.requests);
  }

  get obligations() {
    return this.decorate(this.home && this.home.obligations);
  }

  get agreements() {
    return this.decorate(this.home && this.home.agreements);
  }

  get hasRequests() {
    return this.requests.length > 0;
  }

  get hasObligations() {
    return this.obligations.length > 0;
  }

  get hasAgreements() {
    return this.agreements.length > 0;
  }

  /** Open data subject requests and unreported breaches; the section hides when empty. */
  get privacy() {
    return this.decorate(this.home && this.home.privacy);
  }

  get hasPrivacy() {
    return this.privacy.length > 0;
  }

  get canManage() {
    return Boolean(this.home && this.home.canManage);
  }

  get showTiles() {
    return Boolean(this.home && !this.firstRun);
  }

  /** The figures row (Module Home pattern), each a link to the list behind it. */
  get tiles() {
    const figures = (this.home && this.home.figures) || {};
    return [
      {
        key: 'to-read',
        label: helpText('CorporateHub', 'CorporateHub_Home_FigureToRead'),
        value: this.requests.length,
        href: listHref(ACKNOWLEDGMENT)
      },
      {
        key: 'overdue',
        label: helpText('CorporateHub', 'CorporateHub_Home_FigureOverdue'),
        value: figures.overdue || 0,
        href: listHref(OBLIGATION)
      },
      {
        key: 'agreements',
        label: helpText('CorporateHub', 'CorporateHub_Home_FigureAgreements'),
        value: figures.agreements || 0,
        href: listHref(AGREEMENT)
      },
      {
        key: 'boards',
        label: helpText('CorporateHub', 'CorporateHub_Home_FigureBoards'),
        value: figures.boards || 0,
        href: listHref(BOARD)
      }
    ];
  }

  async handleHaveRead(event) {
    await this.run(
      () => acknowledge({ acknowledgmentId: event.currentTarget.dataset.rowId }),
      () => helpText('CorporateHub', 'CorporateHub_Home_Acknowledged')
    );
  }

  async handleAddTemplates() {
    await this.run(
      () => addMissingTemplates(),
      (added) => helpText('CorporateHub', 'CorporateHub_Home_TemplatesAdded', added || 0)
    );
  }

  /** One server call, then a toast and a fresh page, or the error where the person sees it. */
  async run(call, success) {
    this.isWorking = true;
    try {
      const result = await call();
      this.dispatchEvent(new ShowToastEvent({ title: success(result), variant: 'success' }));
      await this.load();
    } catch (error) {
      this.errorMessage = messageFrom(
        error,
        helpText('CorporateHub', 'CorporateHub_Error_Generic')
      );
    } finally {
      this.isWorking = false;
    }
  }
}

/** An object's list, from its schema import so the name carries any namespace. */
function listHref(schema) {
  return `/lightning/o/${schema.objectApiName}/list`;
}
