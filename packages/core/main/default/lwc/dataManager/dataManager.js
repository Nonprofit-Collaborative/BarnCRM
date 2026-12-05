import { LightningElement, wire } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import canFind from '@salesforce/customPermission/Find_And_Export_Records';
import canBulkUpdate from '@salesforce/customPermission/Bulk_Update_Records';
import canBulkDelete from '@salesforce/customPermission/Bulk_Delete_Records';
import canReviewDuplicates from '@salesforce/customPermission/Review_Duplicate_Suggestions';
import canManageMetadata from '@salesforce/customPermission/Manage_BarnCRM_Metadata';
import getMappings from '@salesforce/apex/DataManagerController.getMappings';
import findToolStateKey from '@salesforce/apex/DataManagerController.findToolStateKey';
import orgOptimizerInstalled from '@salesforce/apex/DataManagerController.orgOptimizerInstalled';
import panelStateKey from '@salesforce/apex/DataManagerController.panelStateKey';
import getToolLinks from '@salesforce/apex/DataManagerController.getToolLinks';
import BarnConfirmModal from 'c/barnConfirmModal';

import UNEXPECTED_ERROR from '@salesforce/label/c.Core_UnexpectedError';
import TITLE from '@salesforce/label/c.Core_DataManager_Title';
import GROUP_BRING_IN from '@salesforce/label/c.Core_DataManager_GroupBringIn';
import GROUP_FIND_CHANGE from '@salesforce/label/c.Core_DataManager_GroupFindChange';
import GROUP_CHECK from '@salesforce/label/c.Core_DataManager_GroupCheck';
import GROUP_CAREFUL from '@salesforce/label/c.Core_DataManager_GroupCareful';
import IMPORT_TITLE from '@salesforce/label/c.Core_DataJobs_KindImport';
import FIND_TITLE from '@salesforce/label/c.Core_Find_Title';
import DUPLICATES_TITLE from '@salesforce/label/c.Core_DuplicateMatching_Title';
import TASK_SEARCH from '@salesforce/label/c.Core_DataManager_TaskSearch';
import UPDATE_TITLE from '@salesforce/label/c.Core_SuperTransform_Title';
import DELETE_TITLE from '@salesforce/label/c.Core_DataManager_DeleteTitle';
import DELETE_CONTINUE from '@salesforce/label/c.Core_DataManager_DeleteContinue';
import DELETE_CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import OPTIMIZER_TITLE from '@salesforce/label/c.Core_OrgOptimizer_Title';
import MAPPINGS_HEADING from '@salesforce/label/c.Core_DataManager_MappingsHeading';
import MAPPINGS_EMPTY from '@salesforce/label/c.Core_DataManager_MappingsEmpty';
import CREATE_TEMPLATE from '@salesforce/label/c.Core_DataManager_CreateTemplate';
import COLUMN_NAME from '@salesforce/label/c.Core_Import_StepTemplate';
import COLUMN_LOADS from '@salesforce/label/c.Core_DataManager_ColumnLoads';
import COLUMN_SOURCE from '@salesforce/label/c.Core_DataManager_ColumnSource';
import COLUMN_LAST_LOADED from '@salesforce/label/c.Core_DataManager_ColumnLastLoaded';
import LOADS_PEOPLE from '@salesforce/label/c.Core_DataManager_LoadsPeople';
import SALESFORCE_HEADING from '@salesforce/label/c.Core_DataManager_SalesforceHeading';
import WEEKLY_EXPORT from '@salesforce/label/c.Core_DataManager_WeeklyExport';
import RECYCLE_BIN from '@salesforce/label/c.Core_DataManager_RecycleBin';
import DATA_IMPORT_WIZARD from '@salesforce/label/c.Core_DataManager_DataImportWizard';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { iconFor } from 'c/barnIcons';
import { matchTasks } from 'c/dataManagerTasks';
import { tabPageReference } from 'c/barnTabs';

/** The tabs the tiles open, by API name. */
const TABS = {
  import: 'Import',
  find: 'Find',
  // The Grid shows in the Find tab, chosen by the page's view state.
  grid: 'Find',
  // Super Transformer on the tab that kept the Bulk Update API name.
  update: 'Bulk_Update',
  optimizer: 'Data_Hygiene',
  duplicates: 'Duplicate_Matching',
  delete: 'Find'
};
/** The tiles whose tool opens on this page, in place of the hub, with a way back. */
const PANELS = ['files', 'maps'];
/** Where a module's tool tile shows when it names no group. */
const LINK_GROUP = 'findChange';
/** The tiles that open Find for a bulk tool, and the tool Find's note names. */
const BULK_TOOLS = { delete: 'delete' };

const LEARN_MORE_URL =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/admin-guide/data-manager.md';

/** Salesforce's own pages, for administrators; each opens in a new browser tab. */
const SALESFORCE_TILES = [
  {
    name: 'export',
    label: WEEKLY_EXPORT,
    get description() {
      return helpText('Core', 'Core_DataManager_WeeklyExportText');
    },
    iconName: 'standard:dataset',
    href: '/lightning/setup/DataManagementExport/home',
    newTab: true
  },
  {
    name: 'recycle',
    label: RECYCLE_BIN,
    get description() {
      return helpText('Core', 'Core_DataManager_RecycleBinText');
    },
    iconName: 'standard:recycle_bin',
    href: '/lightning/o/DeleteEvent/home',
    newTab: true
  },
  {
    name: 'wizard',
    label: DATA_IMPORT_WIZARD,
    get description() {
      return helpText('Core', 'Core_DataManager_DataImportWizardText');
    },
    iconName: 'standard:data_mapping',
    href: '/lightning/setup/DataManagementDataImporter/home',
    newTab: true
  }
];

/**
 * The Data Manager tab (admin guide data-manager.md), built on the UX kit: a hub of tool tiles
 * in groups, the import templates, every data job with its undo (c-data-job-history), and tiles
 * for Salesforce's own export, Recycle Bin and Data Import Wizard. Each tool keeps its own
 * permission check; the tiles only hide what the tool would refuse. Delete Many Records is last,
 * alone in the Careful group, and first shows in a confirmation box that the records go to the
 * Recycle Bin and can be undone; only Continue opens the tool. Find, Import and Bulk
 * Update are in no app's navigation, so these tiles are how they are reached. Above the tiles,
 * What Do You Want to Do? matches a typed task to the tile that does it (the task
 * table is the framework-free c/dataManagerTasks).
 *
 * Tools an installed module adds (Backup Sets, Archive Rules, Archived Records) come from the
 * server as links (`ToolLinkProvider`): each tile opens the tab the tool lives on, with its
 * panel as page state, so this page embeds no module component.
 */
export default class DataManager extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Core');

  /** The tools installed modules add, each opening the tab it lives on. */
  toolLinks = [];

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    getToolLinks()
      .then((links) => {
        this.toolLinks = Array.isArray(links) ? links : [];
      })
      .catch(() => {
        // A module tool that cannot be listed leaves its tile out; Core's tools still show.
        this.toolLinks = [];
      });
  }

  labels = {
    title: TITLE,
    get intro() {
      return helpText('Core', 'Core_DataManager_Intro');
    },
    get helpChange() {
      return helpText('Core', 'Core_DataManager_HelpChange');
    },
    get helpDelete() {
      return helpText('Core', 'Core_DataManager_HelpDelete');
    },
    mappingsHeading: MAPPINGS_HEADING,
    get mappingsIntro() {
      return helpText('Core', 'Core_DataManager_MappingsIntro');
    },
    mappingsEmpty: MAPPINGS_EMPTY,
    get mappingsEmptyHint() {
      return helpText('Core', 'Core_DataManager_MappingsEmptyHint');
    },
    createTemplate: CREATE_TEMPLATE,
    taskSearch: TASK_SEARCH,
    get taskSearchPlaceholder() {
      return helpText('Core', 'Core_DataManager_TaskSearchPlaceholder');
    },
    get taskSearchNone() {
      return helpText('Core', 'Core_DataManager_TaskSearchNone');
    },
    get back() {
      return helpText('Core', 'Core_DataManager_Back');
    }
  };

  /** What was typed in What Do You Want to Do?. */
  taskQuery = '';

  /** The tool open on this page in place of the hub (PANELS), or undefined. */
  panel;

  get showFiles() {
    return this.panel === 'files';
  }

  get showMaps() {
    return this.panel === 'maps';
  }

  handleBack() {
    this.panel = undefined;
  }

  learnMoreUrl = LEARN_MORE_URL;

  mappingColumns = [
    { label: COLUMN_NAME, fieldName: 'name' },
    { label: COLUMN_LOADS, fieldName: 'loads' },
    { label: COLUMN_SOURCE, fieldName: 'sourceName' },
    {
      label: COLUMN_LAST_LOADED,
      fieldName: 'lastImportDate',
      type: 'date-local',
      typeAttributes: { year: 'numeric', month: 'short', day: 'numeric' }
    }
  ];

  mappings = [];
  mappingsError;

  /** Find's tool state key, with the namespace's prefix (never a literal `c__`). */
  toolStateKey;

  get isAdmin() {
    return Boolean(canManageSettings);
  }

  @wire(getMappings)
  wiredMappings({ data, error }) {
    if (data) {
      this.mappings = data.map((mapping) => ({
        ...mapping,
        // The server names what each mapping loads (an object label, Gifts, or people and
        // organizations), never an API name.
        loads: mapping.loads || LOADS_PEOPLE
      }));
      this.mappingsError = undefined;
    } else if (error) {
      this.mappings = [];
      this.mappingsError = (error && error.body && error.body.message) || UNEXPECTED_ERROR;
    }
  }

  @wire(findToolStateKey)
  wiredToolStateKey({ data }) {
    if (data) {
      this.toolStateKey = data;
    }
  }

  /** The page state key that opens a panel (`c__panel`, with the namespace's prefix). */
  panelKey;
  /** The page's state, kept until the panel key arrives. */
  pageState;

  @wire(panelStateKey)
  wiredPanelKey({ data }) {
    if (data) {
      this.panelKey = data;
      this.openPanelFromState();
    }
  }

  @wire(CurrentPageReference)
  wiredPageReference(reference) {
    this.pageState = (reference && reference.state) || {};
    this.openPanelFromState();
  }

  /** A link that names one of this page's panels (Import Files, Saved Maps) opens it in place of the hub. */
  openPanelFromState() {
    const wanted = this.panelKey && this.pageState ? this.pageState[this.panelKey] : undefined;
    if (wanted && PANELS.includes(wanted)) {
      this.panel = wanted;
    }
  }

  /** The module tool tiles for one group of the hub. */
  linkTiles(groupName) {
    return this.toolLinks
      .filter((link) => (link.groupName || LINK_GROUP) === groupName)
      .map((link) => tile(link.name, link.label, link.description, link.iconName));
  }

  /** The module tool a tile name opens, or undefined for one of Core's own tiles. */
  linkFor(name) {
    return this.toolLinks.find((link) => link.name === name);
  }

  /** The Org Optimizer card shows only once the Org Optimizer module is installed. */
  optimizerInstalled = false;

  @wire(orgOptimizerInstalled)
  wiredOptimizerInstalled({ data }) {
    this.optimizerInstalled = data === true;
  }

  /** The tool tiles, grouped, for the tools the person may use. Empty groups are left out. */
  get toolGroups() {
    const bringIn = [];
    if (canManageSettings) {
      bringIn.push(
        tile(
          'import',
          IMPORT_TITLE,
          helpText('Core', 'Core_DataManager_ImportText'),
          iconFor('Import')
        )
      );
      // Import Files: documents from a zip into Files, as every import, for admins.
      bringIn.push(
        tile(
          'files',
          helpText('Core', 'Core_DataManager_FilesTitle'),
          helpText('Core', 'Core_DataManager_FilesText'),
          'standard:file'
        )
      );
      // Maps: the Mapper and every saved map, for admins, who make and change maps.
      bringIn.push(
        tile(
          'maps',
          helpText('Core', 'Core_DataManager_MapsTitle'),
          helpText('Core', 'Core_DataManager_MapsText'),
          'standard:data_mapping'
        )
      );
    }
    const findChange = [];
    if (canFind) {
      findChange.push(
        tile('find', FIND_TITLE, helpText('Core', 'Core_DataManager_FindText'), iconFor('Find'))
      );
      findChange.push(
        tile(
          'grid',
          helpText('Core', 'Core_DataManager_GridTitle'),
          helpText('Core', 'Core_DataManager_GridText'),
          iconFor('Find')
        )
      );
    }
    // Modules' tools (Backup Sets, Archive Rules, Archived Records), each shown only to
    // someone the tool lets in, as the server decides.
    findChange.push(...this.linkTiles('findChange'));
    if (canBulkUpdate) {
      findChange.push(
        tile(
          'update',
          UPDATE_TITLE,
          helpText('Core', 'Core_DataManager_UpdateText'),
          iconFor('Bulk_Update')
        )
      );
    }
    const check = [];
    if (this.optimizerInstalled && (canFind || canManageSettings)) {
      check.push(
        tile(
          'optimizer',
          OPTIMIZER_TITLE,
          helpText('Core', 'Core_DataManager_OptimizerText'),
          iconFor('Data_Hygiene')
        )
      );
    }
    // The permissions the Duplicate Matching tab itself shows to.
    if (canManageSettings || canReviewDuplicates || canManageMetadata) {
      check.push(
        tile(
          'duplicates',
          DUPLICATES_TITLE,
          helpText('Core', 'Core_DataManager_DuplicatesText'),
          iconFor('Duplicate_Matching')
        )
      );
    }
    // Always last: the one destructive tool.
    const careful = [];
    if (canBulkDelete) {
      careful.push(
        tile(
          'delete',
          DELETE_TITLE,
          helpText('Core', 'Core_DataManager_DeleteText'),
          'standard:record_delete'
        )
      );
    }
    bringIn.push(...this.linkTiles('bringIn'));
    check.push(...this.linkTiles('check'));
    return [
      { name: 'bringIn', label: GROUP_BRING_IN, tiles: bringIn },
      { name: 'findChange', label: GROUP_FIND_CHANGE, tiles: findChange },
      { name: 'check', label: GROUP_CHECK, tiles: check },
      { name: 'careful', label: GROUP_CAREFUL, tiles: careful }
    ];
  }

  /** The tasks matching what was typed, each with the title of the tile it opens. */
  get taskResults() {
    const titles = {};
    this.toolGroups.forEach((group) =>
      group.tiles.forEach((item) => {
        titles[item.name] = item.label;
      })
    );
    return matchTasks(this.taskQuery, Object.keys(titles)).map((task) => ({
      ...task,
      toolLabel: titles[task.tool]
    }));
  }

  get hasTaskResults() {
    return this.taskResults.length > 0;
  }

  get showNoTasks() {
    return this.taskQuery.trim().length > 0 && !this.hasTaskResults;
  }

  handleTaskInput(event) {
    this.taskQuery = event.target.value || '';
  }

  /** A task opens its tool exactly as its tile does, the delete confirmation included. */
  handleTaskSelect(event) {
    this.handleSelect({ detail: { name: event.currentTarget.dataset.tool } });
  }

  get salesforceGroups() {
    return [{ name: 'salesforce', label: SALESFORCE_HEADING, tiles: SALESFORCE_TILES }];
  }

  get hasMappings() {
    return this.mappings.length > 0;
  }

  async handleSelect(event) {
    const name = event.detail && event.detail.name;
    if (PANELS.includes(name)) {
      this.panel = name;
      return;
    }
    const link = this.linkFor(name);
    if (link) {
      const state = link.panel && this.panelKey ? { [this.panelKey]: link.panel } : undefined;
      this[NavigationMixin.Navigate](await tabPageReference(link.tabName, state));
      return;
    }
    if (!TABS[name]) {
      return;
    }
    if (name === 'delete') {
      const confirmed = await BarnConfirmModal.open({
        size: 'small',
        label: DELETE_TITLE,
        message: helpText('Core', 'Core_DataManager_DeleteWarning'),
        confirmLabel: DELETE_CONTINUE,
        cancelLabel: DELETE_CANCEL,
        confirmVariant: 'destructive'
      });
      if (!confirmed) {
        return;
      }
    }
    let state;
    // The bulk tiles open Find with a note saying where the bulk tool is.
    if (BULK_TOOLS[name] && this.toolStateKey) {
      state = { [this.toolStateKey]: BULK_TOOLS[name] };
    }
    // The Grid tile opens Find's tab on the Grid view: the view key is the tool key's sibling.
    if (name === 'grid' && this.toolStateKey) {
      state = { [this.toolStateKey.replace(/tool$/, 'view')]: 'grid' };
    }
    this[NavigationMixin.Navigate](await tabPageReference(TABS[name], state));
  }

  /** A template is made in Import's One Kind of Record step, so the empty state opens Import. */
  async handleCreateTemplate() {
    this[NavigationMixin.Navigate](await tabPageReference(TABS.import));
  }
}

function tile(name, label, description, iconName) {
  return { name, label, description, iconName };
}
