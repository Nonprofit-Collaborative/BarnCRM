# BarnCRM Scholarships and Outbound Grants

## Purpose

Grantmaking for organizations that give money: programs and cycles, applications through BarnCRM
Forms, rubric reviews with reviewer panels, awards and letters, disbursements recorded only
(BarnCRM moves no money), conditions, recipient reports and the applicant portal template.

## Depends on

- BarnCRM Core

Forms and Portal Builder are used when installed, through Core's `FormAttachmentExtension` and
`PortalActionExtension` seams; this package references neither. Fundraising and Grants are not
referenced.

## Contents

- Objects: `Award_Program__c`, `Award_Cycle__c`, `Award_Application__c`,
  `Application_Review__c`, `Award__c`, `Award_Payment__c` (Disbursement),
  `Award_Requirement__c`, settings `Scholarships_Settings__c`.
- Permission sets `Scholarships_Admin`, `Scholarships_Staff`, `Scholarships_Read_Only`, given by
  `ScholarshipsAccessSync`; custom permission `Scholarships_Manage`.
- No app of its own: the catalog row's `App_Name__c` is `BarnCRM_Funders`, so
  `scripts/org/module-app-tabs.py` adds `Staff_Tabs__c` to BarnCRM Grants after the grant pages,
  and to BarnCRM Console, which the Scholarships sets show.
- Settings in the Scholarships and Outbound Grants section of BarnCRM Settings; help text in
  `BarnHelp_Scholarships`.
