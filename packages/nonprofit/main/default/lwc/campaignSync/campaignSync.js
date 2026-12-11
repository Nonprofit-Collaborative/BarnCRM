import { LightningElement, api } from 'lwc';
import getStatus from '@salesforce/apex/CampaignSyncController.getStatus';
import syncAll from '@salesforce/apex/CampaignSyncController.syncAll';
import title from '@salesforce/label/c.Mirror_CampaignSync_Title';
import syncAllLabel from '@salesforce/label/c.Mirror_CampaignSync_SyncAll';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { iconFor } from 'c/barnIcons';

/**
 * The Campaign Sync section of Fundraising Settings. The controller decides what the org and the
 * person allow and refuses in words; the section shows the state, the counts, and the one button.
 */
export default class CampaignSync extends LightningElement {
  /** True inside another page: a section with no card or icon of its own. */
  @api embedded = false;
  helpReady = isHelpLoaded('Giving');

  /**
   * What this page needs from Setup, shown by Core's settingsSetupNotes with its Open in Setup
   * link (a c/setupLinks key). Campaign Sync itself is given on the Access page.
   */
  setupNotes = [
    {
      key: 'campaignAccess',
      get what() {
        return helpText('Giving', 'Mirror_SetupNote_CampaignSync_What');
      },
      get why() {
        return helpText('Giving', 'Mirror_SetupNote_CampaignSync_Why');
      },
      get steps() {
        return helpText('Giving', 'Mirror_SetupNote_CampaignSync_Steps');
      },
      link: 'permissionSets'
    },
    {
      key: 'marketingUser',
      get what() {
        return helpText('Giving', 'Mirror_SetupNote_MarketingUser_What');
      },
      get why() {
        return helpText('Giving', 'Mirror_SetupNote_MarketingUser_Why');
      },
      get steps() {
        return helpText('Giving', 'Mirror_SetupNote_MarketingUser_Steps');
      },
      link: 'users'
    }
  ];

  labels = {
    title,
    get intro() {
      return helpText('Giving', 'Mirror_CampaignSync_Intro');
    },
    get unavailable() {
      return helpText('Giving', 'Mirror_CampaignSync_Unavailable');
    },
    get switchedOff() {
      return helpText('Giving', 'Mirror_CampaignSync_SwitchedOff');
    },
    get switchedOn() {
      return helpText('Giving', 'Mirror_CampaignSync_SwitchedOn');
    },
    get noCampaignAccess() {
      return helpText('Giving', 'Mirror_CampaignSync_NoCampaignAccess');
    },
    get noManagePermission() {
      return helpText('Giving', 'Mirror_CampaignSync_NoManagePermission');
    },
    syncAll: syncAllLabel,
    get running() {
      return helpText('Giving', 'Mirror_CampaignSync_Running');
    }
  };

  icons = { campaignSync: iconFor('Fundraising_Settings') };

  status;
  working = false;
  error;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Giving').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  async load() {
    this.error = undefined;
    try {
      this.status = await getStatus();
    } catch (failure) {
      this.error = this.messageOf(failure);
    }
  }

  get loaded() {
    return Boolean(this.status);
  }

  get unavailableShown() {
    return this.loaded && !this.status.available;
  }

  get offShown() {
    return this.loaded && this.status.available && !this.status.switchedOn;
  }

  get onShown() {
    return this.loaded && this.status.available && this.status.switchedOn;
  }

  get countsText() {
    if (!this.loaded || this.status.linkedCount == null || this.status.appealCount == null) {
      return undefined;
    }
    const linked = `${this.status.linkedCount}${this.status.linkedCountCapped ? '+' : ''}`;
    const appeals = `${this.status.appealCount}${this.status.appealCountCapped ? '+' : ''}`;
    return helpText('Giving', 'Mirror_CampaignSync_Counts')
      .replace('{0}', linked)
      .replace('{1}', appeals);
  }

  get linkedCount() {
    return this.status.linkedCount;
  }

  get appealCount() {
    return this.status.appealCount;
  }

  get noAccessShown() {
    return this.onShown && !this.status.canSync;
  }

  get noManageShown() {
    return this.onShown && !this.status.canManage;
  }

  get runningShown() {
    return this.onShown && this.status.running;
  }

  get syncDisabled() {
    return (
      this.working ||
      !this.onShown ||
      !this.status.canSync ||
      !this.status.canManage ||
      this.status.running
    );
  }

  async handleSyncAll() {
    this.error = undefined;
    this.working = true;
    try {
      this.status = await syncAll();
    } catch (failure) {
      this.error = this.messageOf(failure);
    } finally {
      this.working = false;
    }
  }

  messageOf(failure) {
    return (
      (failure && failure.body && failure.body.message) ||
      helpText('Giving', 'Mirror_CampaignSync_ErrorFailed')
    );
  }
}
