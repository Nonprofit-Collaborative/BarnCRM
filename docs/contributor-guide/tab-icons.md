# Tab Icons

Every BarnCRM tab, Core and module, carries a motif whose number matches the icon Salesforce documents for it. A tab's icon comes from the `CustomN` number only; the name after the colon is a note, so a guessed name hides a wrong icon (`Custom25` is the alarm clock, never an envelope). Use the Metadata API's documented `CustomTab.motif` list, Custom1 to Custom100.

Rules:

- Write the motif as `CustomN: Name`, with the name the documented list gives for N.
- No two Core tabs share a number, and no two tabs in one package share a number, so each tab is recognizable in the navigation, the page header and a console tab. Salesforce documents only 100 motifs and BarnCRM uses all of them, so a module tab may reuse a number another module uses, never a Core tab's. One exception: Job History and the Job Runs object tab (`Merge_Journal__c`) show the same records and share Custom36; the object tab is in no app's navigation and opens from the App Launcher for its list views.
- A new tab takes a number no Core tab and no tab in its own package uses; prefer one no tab uses. Add it to the table below; `scripts/ci/tests/test_core_navigation.py` fails if it is invalid or reused against these rules.
- Add the tab to the icon registry, `packages/core/main/default/lwc/barnIcons/barnIcons.js`, keyed by the tab's API name, in the same pull request. The same test fails when a tab is missing from the registry or listed with another number.
- Navigation icon equals tab icon: a link or tile that opens a tab takes its icon from `iconFor('<tab API name>')` (c/barnIcons). See the [Visual Standard](ux-kit.md#visual-standard).
- A card's header icon is its own page's or object's tab icon (`custom:customN` with that tab's number), never another tab's. See Card Icons below.

| Package | Tab | Motif |
|---|---|---|
| core | Address__c | Custom78: Map |
| core | Affiliation__c | Custom33: Desk |
| core | Automation | Custom32: Factory |
| core | BarnCRM_Home | Custom1: Heart |
| core | BarnCRM_Settings | Custom67: Gears |
| core | Bulk_Update | Custom19: Wrench |
| core | Data_Manager | Custom57: BuildingBlock |
| core | Document_Template__c | Custom29: PDA |
| core | Duplicate_Matching | Custom90: Scales |
| core | Error_Log__c | Custom53: Bell |
| core | Find | Custom39: Telescope |
| core | Household_Member__c | Custom14: Hands |
| core | Households | Custom15: People |
| core | Import | Custom18: Form |
| core | Import_Row__c | Custom83: Pencil |
| core | Job_History | Custom36: Train |
| core | Merge_Journal__c | Custom36: Train |
| core | Message_Log__c | Custom22: Telephone |
| core | Org_Checkup | Custom58: Caduceus |
| core | Organizations | Custom24: Building |
| core | Record_Inspector | Custom38: Camera |
| core | Relationship__c | Custom37: Bridge |
| core | Sample_Data | Custom6: Triangle |
| events | Event_Speaker__c | Custom75: IPPhone |
| events | Event__c | Custom89: Saxophone |
| events | Events_Calendar | Custom66: Dice |
| events | Events_Home | Custom81: MusicalNote |
| nonprofit | Funders_Board | Custom100: TVWidescreen |
| nonprofit | Grant_Answer__c | Custom87: Safe |
| nonprofit | Grant_Calendar | Custom82: Whistle |
| nonprofit | Grant_Checklist_Item__c | Custom70: Handsaw |
| nonprofit | Grant_Finder | Custom80: Motorcycle |
| nonprofit | Grant_Pipeline | Custom92: Ship |
| nonprofit | Grant_Requirement__c | Custom84: Presenter |
| nonprofit | Grant__c | Custom8: Diamond |
| nonprofit | Acknowledgments | Custom71: Headset |
| nonprofit | Appeal__c | Custom11: Star |
| nonprofit | Ask_Pipeline | Custom54: Boat |
| nonprofit | Ask__c | Custom64: Compass |
| nonprofit | Commitment__c | Custom46: Stamp |
| nonprofit | Donor_Level__c | Custom48: Trophy |
| nonprofit | Donor_Segments | Custom68: Globe |
| nonprofit | Fund__c | Custom42: Treasurechest |
| nonprofit | Fundraising_Home | Custom61: Castle |
| nonprofit | Fundraising_Settings | Custom63: Chip |
| nonprofit | Gift_Allocation__c | Custom17: Sack |
| nonprofit | Gift_Batch__c | Custom13: Box |
| nonprofit | Gift__c | Custom41: Cash |
| nonprofit | Installment__c | Custom45: Ticket |
| nonprofit | Quick_Gift_Entry | Custom40: Creditcard |
| nonprofit | Receipt__c | Custom23: Envelope |
| nonprofit | Recurring_Donor_Health | Custom94: Stethoscope |
| nonprofit | Recurring_Gift_Event__c | Custom21: Computer |
| nonprofit | Soft_Credit__c | Custom26: Flag |
| nonprofit | Stewardship_Plan_Template__c | Custom7: Square |
| nonprofit | Stewardship_Plan__c | Custom43: Jewel |
| nonprofit | Tribute__c | Custom5: Leaf |
| forms | Form_Submission__c | Custom51: Apple |
| forms | Form__c | Custom28: Cellphone |
| forms | Forms_Home | Custom27: Laptop |
| nonprofit | Logic_Model__c | Custom62: Chalkboard |
| portal | Portal_Access__c | Custom77: Locked |
| portal | Portal__c | Custom47: Knight |
| portal | Portal_Builder_Home | Custom68: Globe |
| core | Agreement__c | Custom93: ShoppingCart |
| core | Board__c | Custom12: Circle |
| core | Board_Meeting__c | Custom10: Moon |
| core | Compliance_Obligation__c | Custom97: Thermometer |
| core | Corporate_Hub | Custom72: Helicopter |
| core | Data_Breach__c | Custom86: RedCross |
| core | Data_Subject_Request__c | Custom91: Shield |
| core | Hub_Document__c | Custom49: CD/DVD |
| core | Processing_Activity__c | Custom55: Books |
| payments | Payment__c | Custom40: Creditcard |
| payments | Payment_Event__c | Custom95: Stopwatch |
| memberships | Membership_Level__c | Custom48: Trophy |
| memberships | Membership_Term__c | Custom45: Ticket |
| memberships | Memberships_Home | Custom11: Star |
| admindata | Address_Verification_Setup | Custom73: HighwaySign |
| connector | Super_Connector | Custom76: Keys |
| payments | Payments_Setup | Custom70: Handsaw |
| nonprofit | Award__c | Custom51: Apple |
| nonprofit | Award_Application__c | Custom28: Cellphone |
| nonprofit | Award_Program__c | Custom47: Knight |
| nonprofit | Scholarships | Custom34: Insect |
| projects | Project__c | Custom62: Chalkboard |
| projects | Projects_Home | Custom64: Compass |
| projects | Time_Entry__c | Custom95: Stopwatch |
| projects | Project_Expense__c | Custom40: Creditcard |
| admindata | Advanced_Duplicates | Custom26: Flag |
| admindata | Archive_And_Backup | Custom13: Box |
| admindata | Advanced_Reporting | Custom84: Presenter |
| admindata | Migration_Assistant | Custom98: Truck |
| admindata | Data_Hygiene | Custom94: Stethoscope |
| nonprofit | Case_Note__c | Custom56: Bottle |
| nonprofit | Cohort__c | Custom50: Bigtop |
| nonprofit | Enrollment__c | Custom60: Umbrella |
| nonprofit | Goal__c | Custom96: StreetSign |
| nonprofit | Program__c | Custom88: Sailboat |
| nonprofit | Programs_Dashboard | Custom9: Lightning |
| nonprofit | Programs_Settings | Custom73: HighwaySign |
| nonprofit | Referral__c | Custom85: RealEstateSign |
| nonprofit | Record_Service | Custom81: MusicalNote |
| nonprofit | Service_Count__c | Custom75: IPPhone |
| nonprofit | Service_Delivery__c | Custom89: Saxophone |
| nonprofit | Session__c | Custom20: Airplane |
| rollups | Rollup_Builder | Custom63: Chip |
| nonprofit | Log_Hours | Custom66: Dice |
| nonprofit | Skill__c | Custom69: Guitar |
| nonprofit | Volunteer_Approve_Hours | Custom59: Can |
| nonprofit | Volunteer_Hours__c | Custom3: Sun |
| nonprofit | Volunteer_Job__c | Custom44: Hammer |
| nonprofit | Volunteer_Requirement__c | Custom77: Locked |
| nonprofit | Volunteer_Shift__c | Custom74: HotAirBalloon |
| nonprofit | Volunteer_Signup__c | Custom2: Fan |
| nonprofit | Volunteers_Home | Custom52: Balls |

## Card Icons

A `lightning-card` header shows the icon of the page or object the card belongs to, so a card reads as part of its tab. Rules:

- A card on a tab's own page, or about one object, uses that tab's `custom:customN`, with N the tab's motif number.
- A card never uses another tab's number: a borrowed motif tells people the card is about something else.
- Card headers use `standard:*` or `custom:*` icons only; a `utility:*` glyph renders small and grey beside colored icon tiles.
- A card with no tab of its own keeps a `standard:*` icon. The people panels (Household, Members, Relationships, Affiliations, Addresses) each have a tab, so they use its icon; the rows inside them use `lightning-avatar` with initials or a `standard:*` object icon.

Every card with a `custom:*` icon is listed here. `scripts/ci/tests/test_core_navigation.py` fails when a card uses a `custom:*` icon that is not listed, when the listed tab's motif number differs, when the component names neither the icon nor `iconFor('<Tab>')` (c/barnIcons), or when a card header uses a `utility:*` icon.

| Package | Component | Card icon | Tab |
|---|---|---|---|
| core | addressPanel | custom:custom78 | Address__c |
| core | affiliationPanel | custom:custom33 | Affiliation__c |
| core | automationControl | custom:custom32 | Automation |
| core | errorLogTile | custom:custom53 | Error_Log__c |
| core | householdMembersPanel | custom:custom15 | Households |
| core | householdOfPerson | custom:custom15 | Households |
| core | relationshipPanel | custom:custom37 | Relationship__c |
| nonprofit | fundersBoard | custom:custom100 | Funders_Board |
| nonprofit | grantAnswerLibrary | custom:custom87 | Grant_Answer__c |
| nonprofit | grantBudget | custom:custom8 | Grant__c |
| nonprofit | grantCalendar | custom:custom82 | Grant_Calendar |
| nonprofit | grantChecklist | custom:custom70 | Grant_Checklist_Item__c |
| nonprofit | grantDocuments | custom:custom84 | Grant_Requirement__c |
| nonprofit | grantFinder | custom:custom80 | Grant_Finder |
| nonprofit | grantLinkedRecord | custom:custom88 | Program__c |
| nonprofit | grantLinkedRecord | custom:custom42 | Fund__c |
| nonprofit | grantRenewals | custom:custom8 | Grant__c |
| nonprofit | grantOutcomes | custom:custom62 | Logic_Model__c |
| nonprofit | grantPipeline | custom:custom92 | Grant_Pipeline |
| nonprofit | grantReport | custom:custom29 | Document_Template__c |
| nonprofit | acknowledgments | custom:custom71 | Acknowledgments |
| nonprofit | askPipeline | custom:custom54 | Ask_Pipeline |
| nonprofit | commitmentNew | custom:custom46 | Commitment__c |
| nonprofit | donorLevels | custom:custom63 | Fundraising_Settings |
| nonprofit | donorSegments | custom:custom68 | Donor_Segments |
| nonprofit | giftAllocations | custom:custom17 | Gift_Allocation__c |
| nonprofit | giftBatchEntry | custom:custom13 | Gift_Batch__c |
| nonprofit | giftSoftCredits | custom:custom26 | Soft_Credit__c |
| nonprofit | pledgeReminders | custom:custom71 | Acknowledgments |
| nonprofit | quickGiftEntry | custom:custom40 | Quick_Gift_Entry |
| nonprofit | receiptActions | custom:custom23 | Receipt__c |
| nonprofit | recurringDonorHealth | custom:custom94 | Recurring_Donor_Health |
| nonprofit | stewardshipPlans | custom:custom63 | Fundraising_Settings |
| nonprofit | tributeNotification | custom:custom5 | Tribute__c |
| core | hubBoardPanel | custom:custom12 | Board__c |
| core | hubMeetingPanel | custom:custom10 | Board_Meeting__c |
| admindata | reportingHome | custom:custom84 | Advanced_Reporting |
| admindata | migrationHome | custom:custom98 | Migration_Assistant |
| forms | formBuilder | custom:custom28 | Form__c |
| forms | formRunner | custom:custom28 | Form__c |
| forms | formSubmission | custom:custom51 | Form_Submission__c |
| nonprofit | logicModelBuilder | custom:custom62 | Logic_Model__c |
| nonprofit | applicationReview | custom:custom28 | Award_Application__c |
| nonprofit | awardCycleBoard | custom:custom47 | Award_Program__c |
| nonprofit | awardPanel | custom:custom51 | Award__c |
| projects | projectBoard | custom:custom62 | Project__c |
| projects | projectsAtRisk | custom:custom62 | Project__c |
| nonprofit | accountingExport | custom:custom63 | Fundraising_Settings |
| nonprofit | campaignSync | custom:custom63 | Fundraising_Settings |
| nonprofit | cohortMembers | custom:custom50 | Cohort__c |
| nonprofit | personEnrollments | custom:custom60 | Enrollment__c |
| nonprofit | programDashboard | custom:custom9 | Programs_Dashboard |
| nonprofit | programRoster | custom:custom60 | Enrollment__c |
| nonprofit | programsSettings | custom:custom73 | Programs_Settings |
| nonprofit | serviceDeliveryLog | custom:custom89 | Service_Delivery__c |
| nonprofit | servicePlan | custom:custom96 | Goal__c |
| nonprofit | sessionScheduler | custom:custom20 | Session__c |
| nonprofit | sessionScheduleSessions | custom:custom20 | Session__c |
| rollups | rollupDefinitions | custom:custom63 | Rollup_Builder |
| nonprofit | shiftScheduleShifts | custom:custom74 | Volunteer_Shift__c |
| nonprofit | shiftSignups | custom:custom2 | Volunteer_Signup__c |
| nonprofit | volunteerHoursApproval | custom:custom59 | Volunteer_Approve_Hours |

## App Tabs

Rules for the tabs an app lists (`packages/*/main/default/applications/*.app-meta.xml`); there
are nine console apps:

- Every app is a console app, and every tab it lists has a workspace mapping.
- **Error Log is an admin tool.** `Error_Log__c` is listed only in
  `BarnCRM_Admin_Console`, as its last tab. No staff app lists it: BarnCRM Console, BarnCRM
  Members and Partners, and every module app (Events, Projects, Fundraising, Grants, Programs,
  Volunteers). A new app is a staff app unless it is added to `ADMIN_APPS` in
  `scripts/ci/tests/test_module_app_tabs.py`.
- A module's catalog row (`BarnCRM_Module__mdt`) never names `Error_Log__c` in `Staff_Tabs__c`,
  since `scripts/org/module-app-tabs.py` would carry it into a staff app at deploy. Module tabs
  go before an app's Reports, Dashboards and Error Log tabs.
- Record Finder, Import, Bulk Editor, Import Rows and Record Inspector are in no app: they open from Data
  Manager cards or buttons.
- Salesforce does not let an app name a tab its own package does not ship, so a module's tabs
  reach the Core apps from its catalog row, not from the app file. Deployed from source,
  `scripts/org/deploy-packages.sh` adds the tabs of every module it deployed as its last step,
  setting each app to exactly its own tabs plus those modules' tabs (before Reports, Dashboards
  and Error Log, or at the end of BarnCRM Console). Before deleting a module's components from
  a source install, set the apps back without its tabs, naming only the module folders you keep:

  ```
  python3 scripts/org/module-app-tabs.py --all apps-out rollups giving
  sf project deploy start --metadata-dir apps-out --target-org myorg
  ```

  With no module left, leave the folder names out. In a package install the admin adds the
  tabs by hand in App Manager (the Admin Guide's BarnCRM Apps page gives the steps).
- Scratch and Developer Edition orgs allow only about 10 custom apps; the nine apps fit, so
  `scripts/org/capped-org-apps.py` leaves none out.
- Home's module quick links come from the module's catalog row (`Quick_Links__c` on
  `BarnCRM_Module__mdt`), never from module code; each one's description is Core BarnHelp text.

`test_error_log_is_in_admin_apps_only_and_always_last` in
`scripts/ci/tests/test_module_app_tabs.py` enforces the Error Log rules; the same file and
`scripts/ci/tests/test_core_navigation.py` hold the rest.
