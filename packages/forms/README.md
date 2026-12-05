# BarnCRM Forms

## Purpose

Forms staff build once and fill in many times: multi-step forms, conditional questions, matching
to existing people and organizations through Core's matchers, and records created or updated in
BarnCRM. The engine other modules reuse: Event
Management registrations, volunteer sign-up, the donation page and Scholarships applications.
Forms can be public, on a Salesforce Site, with file upload and save and resume.

## Depends on

- BarnCRM Core

Nothing in this package references another module. A module attaches a form to its own records
through Core's `FormAttachmentExtension` seam and holds the form's record identifier as text.

## Contents

- Objects: `Form__c`, `Form_Version__c`, `Form_Submission__c`. A submission is a lookup of its form, set null on delete, so it outlives the form;
  `FormDeleteGuard` lets only a holder of `Forms_Manage` (in Forms Admin) delete a form or version
  that submissions answer, and `FormSubmissionNames` stores the form name and version number on
  each submission and its Queue Key, by which `FormPublicProcessor` reads the
  waiting ones.
- Permission sets `Forms_Admin`, `Forms_Staff`, `Forms_Read_Only`, given by role through
  `FormsAccessSync`; install steps in `FormsPostInstall`.
- No app: Forms and Form Submissions join BarnCRM Console through the catalog row's
  `Staff_Tabs__c`, and Forms Home and Forms join BarnCRM Admin Console through
  `Admin_Tabs__c`, both by `scripts/org/module-app-tabs.py`; the Form and Form Submission record pages
  are each object's org default.
