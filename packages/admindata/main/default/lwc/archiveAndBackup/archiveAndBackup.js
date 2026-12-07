import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import canFind from '@salesforce/customPermission/Record_Finder_And_Export';
import canBulkDelete from '@salesforce/customPermission/Bulk_Delete_Records';
import canManageArchive from '@salesforce/customPermission/Manage_Archive';
import canViewArchive from '@salesforce/apex/ArchiveController.canViewArchive';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const BACKUP_AREA = 'backup';
const ARCHIVE_AREA = 'archive';
const ARCHIVED_AREA = 'archived';
const AREAS = [BACKUP_AREA, ARCHIVE_AREA, ARCHIVED_AREA];

/**
 * The Archive and Backup tab (admin guides backup-sets.md, archive-rules.md): Backup Sets,
 * Archive Rules and Archived Records, one tab each, each created only when first opened. Data
 * Manager's tiles and Org Optimizer's View Archived Records open it, with the area to show as
 * the `panel` page state. Each area shows only to someone its tool lets in; each embedded
 * component keeps its own server check.
 */
export default class ArchiveAndBackup extends LightningElement {
  helpReady = isHelpLoaded('AdminData');

  labels = {
    get title() {
      return helpText('AdminData', 'Core_ArchiveAndBackup_Title');
    },
    get intro() {
      return helpText('AdminData', 'Core_ArchiveAndBackup_Intro');
    },
    get backup() {
      return helpText('AdminData', 'Core_DataManager_BackupTitle');
    },
    get archive() {
      return helpText('AdminData', 'Core_ArchiveRules_Title');
    },
    get archived() {
      return helpText('AdminData', 'Core_ArchiveViewer_Title');
    },
    get noAccess() {
      return helpText('AdminData', 'Core_ArchiveAndBackup_NoAccess');
    }
  };

  activeArea;
  /** The areas opened so far; an area stays loaded once opened. */
  opened = {};
  /** The area the page state asks for, kept until the areas are known. */
  wanted;
  /** Archived Records shows to holders of the big object's grant (BarnCRM Admin, Archive Admin). */
  archiveViewable = false;
  archiveChecked = false;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('AdminData').then(() => {
        this.helpReady = true;
      });
    }
    this.openWanted();
  }

  /** The area a link names in the page state (`c__panel`, or the namespace's own prefix). */
  @wire(CurrentPageReference)
  wiredPageReference(reference) {
    const state = (reference && reference.state) || {};
    const key = Object.keys(state).find((name) => name.endsWith('__panel'));
    this.wanted = key && AREAS.includes(state[key]) ? state[key] : undefined;
    this.openWanted();
  }

  @wire(canViewArchive)
  wiredCanViewArchive({ data, error }) {
    if (data !== undefined || error) {
      this.archiveViewable = data === true;
      this.archiveChecked = true;
      this.openWanted();
    }
  }

  /** Backup Sets: an administrator's tool, as restoring is an import. */
  get canSeeBackup() {
    return Boolean(canManageSettings && canFind);
  }

  /** Archive Rules: BarnCRM Admin or Archive Admin; rules delete, so Bulk Delete Records too. */
  get canSeeArchive() {
    return Boolean(canFind && (canManageSettings || canManageArchive) && canBulkDelete);
  }

  get canSeeArchived() {
    return this.archiveViewable;
  }

  /** The areas this person may open, in the order the tabs show them. */
  get areas() {
    const areas = [];
    if (this.canSeeBackup) {
      areas.push(BACKUP_AREA);
    }
    if (this.canSeeArchive) {
      areas.push(ARCHIVE_AREA);
    }
    if (this.canSeeArchived) {
      areas.push(ARCHIVED_AREA);
    }
    return areas;
  }

  get hasAnyArea() {
    return this.areas.length > 0;
  }

  /** Nothing to show, said only once the archive grant has been checked. */
  get showNoAccess() {
    return this.archiveChecked && !this.hasAnyArea;
  }

  get backupOpened() {
    return Boolean(this.opened[BACKUP_AREA]);
  }

  get archiveOpened() {
    return Boolean(this.opened[ARCHIVE_AREA]);
  }

  get archivedOpened() {
    return Boolean(this.opened[ARCHIVED_AREA]);
  }

  /** Opens the area the page state names when this person may, else the first they may. */
  openWanted() {
    const areas = this.areas;
    if (this.wanted && areas.includes(this.wanted)) {
      this.open(this.wanted);
    } else if (!this.activeArea && areas.length) {
      this.open(areas[0]);
    }
  }

  open(name) {
    this.activeArea = name;
    if (!this.opened[name]) {
      this.opened = { ...this.opened, [name]: true };
    }
  }

  handleActive(event) {
    this.open(event.target.value);
  }
}
