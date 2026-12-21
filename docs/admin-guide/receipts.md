# Receipts and Year-End Statements

## What It Does

BarnCRM produces the numbered PDF a donor needs at tax time: one receipt for one gift,
or one consolidated statement listing everything a donor gave in a year. Each document
carries a number that is used once and never again, and the file is stored on the receipt
record, and on the gift for a single gift receipt, so anyone working with giving can find
the exact copy the donor received.

A receipt never changes after it is issued. If something on it is wrong, you void it and
issue a new one; both stay on the record, so you can always answer the question "which
document does this donor actually hold".

The required tax wording is written by BarnCRM, not by you. You write the letter around
it.

## How to Turn It On

Everything is on one page: **BarnCRM, then BarnCRM Settings, then Receipts**.

### 1. Check Your Organization Details

The Organization section of BarnCRM Settings holds your legal name, your tax
identification number, your address, your logo, your signature image, and the name and
title of whoever signs your letters. A receipt prints these. If you completed the Setup
Assistant they are already filled in. If your legal name is blank, receipts will not
generate and BarnCRM tells you which field is missing.

Your legal name and address print at the top of every document, under your logo (the address
as one line per part, with City, State and Zip Code together), and your
tax identification number prints at the bottom. That letterhead is not part of the letter you
edit: BarnCRM prints it from these settings, so a receipt can never go out without your
organization on it. To change it, change the settings, not the letter.

### 2. Set Your Numbering

In the Receipts section:

- **Receipt number prefix.** Two or three letters, usually your initials. The number is
  built as prefix, year, counter: `HFH-2026-000001`.
- **First receipt number each year.** Leave it at 1 unless you are moving from another system and want to
  carry on from where it stopped. Set it once, before you issue anything. This is the only
  place a receipt number is ever chosen by a person: BarnCRM issues every number itself,
  from this counter, when it creates the receipt. Gift receipts and year-end statements share
  one counter per year, so no two documents ever carry the same number.
- **Year-end statement tax year.** The tax year the year-end run covers. It starts at 0, which means last
  year, so a January run needs no change; type a year only to run a different one.
- **Place of issue.** The city and region you issue from. Optional in the United States. Left
  blank, the receipt has no "Issued at" line. A Canadian receipt must state where it was
  issued, so when your organization's country in Setup, Company Information, is Canada, BarnCRM
  issues no receipt until this is filled in and says so. The EIN stays optional: US law does
  not require it on a donor thank-you.

Three more details print at the bottom of a receipt and each says what a blank means in its
box: **Receipt signer name** (blank: no signer name; a template that uses it shows an empty
space), **Receipt signer title** (blank: the name prints with no title) and **Organization EIN**
(blank: no tax identification number prints; fill it in, since a donor needs it to claim the
deduction).

One piece of first-time setup needs Salesforce Setup: the **Receipts** panel, which is where
you issue, void and reissue, lives on a gift's record page, and BarnCRM ships a page
called **Gift Record Page** with the panel already on it. Assign it once, as your org default
for Gift, and every gift shows the panel from then on. If your organization has built a gift
record page of its own, add the **Receipts** component to that page instead. This is the same
one-time assignment the soft credits and tributes panels need, so if you have already done it
for those, the Receipts panel is there too.

### 3. Choose How Your Logo Prints

Still in the Receipts section:

- **Print the logo on receipts.** On by default, and only does anything once a logo has been
  uploaded in the Organization section. Turn it off to send plain documents. **A receipt with
  no logo is a valid receipt**, so this costs you nothing legally.
- **Logo width in millimetres.** Forty is about a third of the width of the page, which suits
  a wide wordmark. A tall square logo usually wants twenty five.
- **How the logo gets into the PDF.** Leave it on File download (recommended), the default. It exists because how an image reaches the PDF has
  not been confirmed in a real org yet (see the last section of this page), and it lets you
  try another route without waiting for a new version. Its dropdown offers the three routes:
  File download (recommended), Embedded image (try if the logo is missing) and Document server
  (try if the logo is missing).

### 4. Write Your Two Letters

The letters are on the **Receipts and Letters** tab of [Fundraising Settings](fundraising-settings.md)
(**BarnCRM Settings**, **Fundraising**, **Open Fundraising Settings**), which has two tabs of its
own. On the **Receipt Templates** tab,
BarnCRM ships one letter of each kind:

- **Per gift receipt**, for a single gift.
- **Consolidated statement**, for a donor's whole year.

The letters are document templates of those two kinds, kept with every other BarnCRM letter
template in the one **Document Templates** list, and this tab is where you edit them. Only a
person who may change BarnCRM settings can save a receipt letter.

Both letters are created when the package is installed. If the list is empty, that step did
not finish: click **Restore the Shipped Letters** and the two come back. Restoring is safe to
run at any time, and it never touches a letter you have already edited.

Pick a letter and edit the wording in the editor, the way you would in an email: bold,
italic, lists, headings and links are there. Keep the tokens (`{{DonorName}}`, `{{Amount}}`,
`{{GiftDate}}` and the rest, listed under the editor) exactly as written, with both pairs of
braces; BarnCRM swaps each one for the real value. The letterhead (your name, address and
logo) is not in the editor, because BarnCRM prints it on every document.

Click **Preview** to see the letter filled in for a sample gift from a sample donor, with the
tax sentences and signature BarnCRM adds. The preview is the wording, not the printed page:
to check the PDF layout, issue a receipt for a test gift. Then click **Save**. If the letter
you edited is not the one in use, **Use This Letter** switches it on and switches the other
one of its kind off. Only one letter of each kind is in use at a time. Whether a save, a
switch or a restore worked stays on the page as a notice above the tabs until your next
action, so you never miss it.

**You cannot delete the tax sentences by deleting them from the template.** BarnCRM adds
them to every document regardless of what the letter says. That is deliberate: those
sentences are what makes the document a valid receipt.

### 5. Give People Access

On the Access page, **Fundraising Staff Access** and **Fundraising Admin** can issue, void and reissue
receipts and start a run. Everyone with any Fundraising permission set can read receipts and open
the stored files. **Nobody can edit or delete an issued receipt or its file**, including
BarnCRM Admin. That is not an oversight, and there is no switch for it.

**Who can open a receipt PDF, exactly.** The file is attached to the **Receipt** record, and
for a single gift receipt to the **Gift** as well. It is not attached to the donor's household
or contact record. So a person can open a receipt PDF if, and only if, they hold one of the
three Fundraising permission sets: Fundraising Admin, Fundraising Staff Access or Fundraising Read Only. Somebody with
only a Core role, for example Team Member, can open the donor and
cannot open the donor's receipts or year-end statement. That is deliberate: a year-end
statement is a donor's whole giving history plus your tax identification number, and it should
not be in the Files list of a record that everybody reads.

To get to a donor's documents, open the donor, then the **Receipts** related list, then the
receipt, then the file on it.

**Editing the letters needs the BarnCRM Admin role.** Writing the letter every donor
receives is configuration, so saving a letter, switching one on, and restoring the shipped
letters all need the Manage BarnCRM Settings permission, exactly like every other page in
BarnCRM Settings. Issuing receipts does not: that is day to day work and needs only Fundraising Staff Access.

## A Five-Minute Walkthrough

Start from the sample data.

1. Open **BarnCRM Settings**, then **Receipts**. Set the prefix to `TEST`, leave the receipt next
   counter at 1, and set the statement year to last year.
2. In BarnCRM Settings, **Fundraising**, choose **Open Fundraising Settings**. On the
   **Receipts and Letters** tab, on the **Receipt Templates** tab,
   check that a letter of each kind is in use. If one is not, pick it and click **Use this
   letter**.
3. Open any gift from the sample data. Click **Issue Receipt** on the **Receipts** panel. A
   Pending or Cancelled gift is refused ("A pending or cancelled gift cannot be receipted,
   because no money has arrived"): mark it Received first. Year-end statements leave those two
   statuses out too.
   You will see a receipt number appear on the gift, and a PDF in the Files list on the gift
   and on the receipt. Deliberately not on the donor's household: see "Give people access"
   above.
4. Click **View PDF** beside the receipt on the panel. It states your organization's name
   and address at the top, the amount, the date, your tax identification number, and the sentence "No goods or services were provided
   in exchange for this contribution." If you have uploaded a logo, it is above the name; if
   it is missing, read the last section of this page before you go looking for a mistake.
5. Now break it on purpose. Try to change the gift's amount. The save is refused with "This
   gift has a receipt number, so its amount, date, donor and in-kind description cannot
   change. Void the receipt and reissue it, or record a refund."
6. On the gift, click **Void and Reissue**. Type a reason, for example "Amount was entered
   wrongly". You get a second receipt with the next number, the first one is marked Void with
   your reason and today's date, and **the original PDF is still there, untouched**. Open
   both files and compare them.
7. Go to the **Receipts** tab and look at the two records. The voided one points at its
   replacement, the replacement points back at what it replaces.
8. Back in Fundraising Settings, on the **Receipts and Letters** tab, open the **Year End
   Statements** tab, check
   the statement year, and click **Generate**. A run appears in the list below and counts up
   as it goes; **Refresh** updates it. When it finishes, open a household with several gifts
   in that year, open its **Receipts** related list, open the statement, and read the file:
   every gift is a line, each line carries its own status, and the total at the bottom is the
   sum of the lines.

That is the whole feature. Steps 5 and 6 are the ones worth doing twice, because they are
what makes the rest trustworthy.

## Common Mistakes

**Changing the prefix or the counter after you have issued receipts.** The numbering
sequence is created the first time a receipt or statement is issued in a given year, and
it keeps the prefix and starting counter it was created with. Changing the settings later
affects next year's series, not this one. If you have issued one test receipt with the wrong
prefix, void it and say so in the reason, then fix the setting before you issue anything
real.

**Expecting the numbers to have no gaps.** They will occasionally have gaps, and that is
normal and safe. If a document fails to generate after its number was handed out, BarnCRM does not hand that number to somebody else. It creates a receipt record with status
Void and the reason "Generation failed", so if an auditor asks what happened to number 47,
you can show them. A gap you cannot explain would be the problem; a gap with a Void record
against it is an answer.

**Typing a receipt number onto a gift.** You cannot, and there is nothing to fix: the
Receipt Number on a gift is read only for everyone, and a save that tries to fill it in is
refused with "A receipt number is issued by BarnCRM when it creates the receipt, and
cannot be filled in by hand." A number typed in belongs to no receipt, so there is no PDF and
nothing to send; it locks the gift's amount, date and donor as if a donor were holding a
document; the same number can still come out of the counter later and land on somebody's
year-end statement; and the gift itself can never be receipted afterwards, because BarnCRM
sees a number already there. Use **Issue Receipt** on the gift instead. If a gift in your org
already carries a number that no receipt matches, see "Lifting the receipt lock" in
[Gifts](gifts.md): clearing the number there puts the gift back in reach of Issue receipt.
**Looking for a receipt in the Files list on a donor's household.** It is not there, and it
is not missing. A receipt PDF lives on the Receipt record, and on the Gift for a single gift
receipt, so that reading it takes a Fundraising permission set rather than read access to a contact.
Open the donor, then the **Receipts** related list.

**Deleting a receipt's file to "cancel" it.** Voiding is the way to cancel a receipt, and it
deliberately leaves the file alone: the donor still has their copy, so the org should too.
Nobody has delete access on receipts or their files, so this mostly shows up as a puzzled
"why can't I delete this". Void it instead.

**Running year-end statements before the year's gifts are all entered.** A donor who already
has a statement for the year is skipped when you run again, so late gifts will not appear on
a second run. Fix that donor by voiding their statement and reissuing it, which picks up
everything. Running the batch twice is safe and cheap; it is only the donors already
receipted that are skipped.

**Putting a value on an in-kind gift's receipt.** You cannot, and you should not want to. For
a gift of goods, BarnCRM prints the description the donor gave and never a value, because
in the United States valuing a donated item is the donor's responsibility and not yours. Where
your letter asks for an amount, an in-kind receipt says "the goods or services described
below" instead, and the document states in plain words that no value has been stated. On a
year-end statement the gift is a line with no amount, it is left out of the total, and the
statement says why. The fair market value you record stays in BarnCRM for your own
reporting. The description on a receipted in-kind gift is locked from then on, exactly as the
amount is on a cash gift, because it is printed on the document the donor holds; the fair
market value stays editable, because it is on no document. See
[In-kind gifts](in-kind-gifts.md).

## Three Things to Know Before You Rely on This

Recorded here rather than hidden, because each may change what you see:

1. **Logos and signature images on the PDF may not appear yet.** How an image reaches the PDF
   renderer has not been confirmed in a real org. A receipt with no logo and no
   signature is a legally valid receipt, so this does not stop you sending them. If your logo
   does not print, that is this, not your setup. Three things are worth trying before you
   conclude anything: check that the logo file is shared with the people who issue receipts,
   because BarnCRM will not print a file the running user cannot see and writes an Error
   Log warning saying so; try the other two values of **How the logo gets into the PDF**; and if none of
   them works, turn **Print the logo on receipts** off so your documents are deliberately
   plain rather than accidentally so.
2. **Two people cannot issue receipts at the same instant.** Receipt numbers come from one
   counter, and whoever is using it holds it until their receipt or their statement run
   finishes. A second person issuing at that moment waits, and if the wait reaches ten seconds
   they see a "record is currently locked" error. Nothing is lost and no number is duplicated:
   try again. This matters most while a year-end run is going, so issue single receipts before
   or after the run rather than during it.
3. **The speed of a very large year-end run has not been measured.** If you have tens of
   thousands of donors, run your statements early in January rather than the night before you
   want to post them, and watch the run on the **Job History** tab (or the **Receipt Runs**
   list view of **Job Runs**).

## Statement Runs in Job History

Each year-end statement run is a **Job Run** record of Kind **Receipt Run**, listed on the
**Job History** tab in Fundraising (select it to open the record). It shows the type and statement year, the status, when it started and
finished, how many donors it examined (**Processed**), how many statements it issued
(**Produced**), how many chunks failed (**Errors**), and the receipts it issued in its
**Receipts** related list. The **Receipt Runs** list view of **Job Runs**, from the App
Launcher, lists them all. Everyone with a
Fundraising permission set sees every statement run, whoever started it, so the team can tell
whether this year's run has already happened. Runs are kept until someone deletes them.

## Fields, for a Report Builder

| What you want to report on | Object |
|---|---|
| Each document issued, its number, status and amount | Receipt |
| Each generation run, its counts and outcome | Job Run, filtered on Kind **Receipt Run** |
| The number series and where each one has got to | Receipt Number Sequence |
| The letters themselves | Document Template, filtered on Kind **Per gift** or **Consolidated statement** |
