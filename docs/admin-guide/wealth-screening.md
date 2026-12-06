# Wealth Screening Data

## What It Does

BarnCRM keeps what an outside wealth screening said about a person, so fundraisers see it
beside the person's giving. BarnCRM buys nothing and calls no screening service: you
choose a vendor, send them your list, and load the file they send back.

Five fields on the person, in the **Giving Details** section of the **Details** tab:

| Field | What it holds |
|---|---|
| **Capacity Rating** | The vendor's capacity rating or range, as they wrote it (text, because vendors differ) |
| **Affinity Rating** | The vendor's affinity or propensity rating, as they wrote it |
| **Screening Score** | The vendor's overall score, a number so it sorts and filters in Record Finder |
| **Screening Date** | When the screening was run |
| **Screening Source** | The vendor or researcher it came from |

Nothing in BarnCRM reads, recalculates or totals these fields. Record Finder, reports and donor
segments can filter on them like any other field.

## Who Sees It

**Fundraising Admin** and **Fundraising Staff Access** read and edit the five fields. **Fundraising Read Only** does
not see them: screening data is a judgment about a person's means, so it stays with the people
who fundraise. To show it to someone else, give them field access in a permission set of your
own.

## How to Turn It On

Nothing to turn on: the fields and the import template come with the Fundraising module.

## A Five-Minute Walkthrough

Do this as David, with the sample data loaded.

1. Pick a person from the sample data and note their email address. Make a small spreadsheet
   with the headings **Email**, **Capacity Rating**, **Affinity Rating**, **Screening
   Score**, **Screening Date** and **Screening Source**, and save it as a CSV.
2. Add two rows. In the first, use the person's email and fill in the other columns with
   values of your own, such as a rating of `A`, a score of `72` and a source of `Test
   Vendor`. In the second, use an email address that nobody in BarnCRM has.
3. Open BarnCRM's import, upload the file, and choose the **Wealth Screening** template.
4. Run it. The first row updates the person. The second row is reported as matching nobody and
   is not loaded: the screening file did not add a person.
5. Open the person and look at the **Giving Details** section of the **Details** tab. The five
   screening fields hold what you entered.
6. In Record Finder, show **Screening Score** as a column or a condition, and see the person
   sort and filter by it.

## Loading a Vendor's File

1. Ask the vendor for a CSV with one row per person and the person's email address.
2. Open BarnCRM's import and upload the file. Choose the **Wealth Screening** template.
3. The template expects the headings **Email**, **Capacity Rating**, **Affinity Rating**,
   **Screening Score**, **Screening Date** and **Screening Source**. Rename the vendor's
   headings to these before uploading, or map each one on the mapping step.
4. Run it. Each row updates the person whose email matches. A row whose email matches nobody
   is reported and not loaded, so a screening file never adds a person.

Where people are person accounts, the same template works through the person's email on the
account.

## Things to Know

- **A new screening replaces the old one.** Loading a new file overwrites the five fields. Keep
  the vendor's file if you need the history.
- **Not a data source for scores or levels.** Donor scoring and donor levels use giving only.
- **Removing it.** Clear the five fields with Bulk Editor when a screening is out of date or a
  person asks.

## Common Mistakes

**Nothing loaded for a row.** Rows are found by email, and a row whose email matches nobody is
reported and not loaded. Check the address in the vendor's file against the person's email in
BarnCRM, correct one of them, and load the file again.

**The vendor's headings were not renamed.** The template expects **Email**, **Capacity
Rating**, **Affinity Rating**, **Screening Score**, **Screening Date** and **Screening
Source**. Rename the headings in the file, or map each column on the mapping step, before you
run the import.

**A fundraiser cannot see the fields.** **Fundraising Read Only** does not see screening data
by design. Give the person **Fundraising Staff Access**, or field access in a permission set of
your own.

**A good earlier rating vanished.** Loading a new file replaces the five fields on every
matched person. Keep each vendor file if you need the history.
