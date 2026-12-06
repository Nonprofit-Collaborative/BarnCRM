# Pull request

## Summary

<!-- What does this change do, and why? -->

## Org shapes tested

- [ ] Platform only
- [ ] Sales or Service Cloud
- [ ] NPSP installed
- [ ] Nonprofit Cloud or Person Accounts

## Definition of done

- [ ] Metadata, Apex, LWC complete with tests passing.
- [ ] Settings for the feature exposed in the Settings console with descriptions; no Setup step required for normal use.
- [ ] Permission sets updated; no new permission requires cloning.
- [ ] Error paths logged to Error Log with human-readable messages.
- [ ] Admin-guide page written (what it does, how to turn it on, a five-minute walkthrough, common mistakes).
- [ ] Docs updated in this PR: Admin Guide page, User Guide page (if users touch it), Testing Guide script(s), `docs/overview.md` (if the module list changes); each index's "Applies to" line updated.
- [ ] Sample data updated if the feature adds objects.
- [ ] Reviewed by a second person against the review checklist below.

## Repository rules

- [ ] No em dashes anywhere in this change.
- [ ] No hard-coded namespace anywhere in this change.
- [ ] No standard-object reference outside Fundraising's gift mirror and Nonprofit Cloud kit classes (dynamic only).
- [ ] Every new Apex test runs inside `System.runAs(TestUsers.admin())` (or `TestUsers.adminWith(...)` in a module), or says why not with `// runs-as: deploying user (reason)`.

## Tests

- [ ] Jest (`npm run test:unit`) and the `scripts/ci` checks passed locally.

## DCO sign-off

- [ ] Every commit in this PR is signed off (`git commit -s`, or `git rebase --signoff` for an existing branch).

## Reviewer checklist

- [ ] Does it meet the definition of done?
- [ ] Could Maria do this without Setup and without the docs? If not, why not?
- [ ] Are the numbers right? (Rollups recalculated in tests after every path: insert, update, delete, undelete, reparent, merge.)
- [ ] Does it work on the Platform-only org shape?
- [ ] Does it degrade gracefully when a module is off or a standard object is absent?
- [ ] Is anything overwritten on upgrade that an admin might have changed?
- [ ] Is the label language a nonprofit's language?
- [ ] Are the Overview, Admin Guide, User Guide and Testing Guide updated for this change?
