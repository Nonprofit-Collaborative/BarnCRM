# BarnCRM Address Verification

## Purpose

Checks United States `Address__c` records with the organization's own Smarty account (it has a
free plan) and writes Verification Status and Latest Verified Date, plus the standardized street,
city, state and postal code when Apply Corrections is on. BarnCRM holds no key. Setup and
use: [Admin Guide, Address Verification](../../docs/admin-guide/address-verification.md).

## Depends on

- BarnCRM Core

## Contents

- Settings `Address_Verification_Settings__c` in BarnCRM Settings, Addresses, with the
  Smarty connection state (no secret).
- `AddressVerifier`: the Smarty lookups and the writes.
- `AddressVerificationHandler`: registry row `Address_Verification` on `Address__c`.
- `AddressVerificationJob`: the on-save queued job, the nightly batch and Verify Waiting Addresses.
- `AddressVerificationController` and `c/addressVerificationSetup`: the Address Verification Setup
  tab.
- Health Check extension, nightly step provider, access sync and post-install.
- External Credential `Barn_Smarty` (principal `Barn_Smarty_Key`, parameters `AuthId`,
  `AuthToken`), shipped with no value, and the Named Credential of the same name. Apex merges the
  keys into a header and never reads them.
- Permission sets `Address_Verification_Admin` (the setup tab and credential access) and
  `Address_Verification_User` (credential access only, for lookups on save; assigned in Setup).
