# Form Builder

Scripts for the Form Builder module: the Form Builder, conditions, publishing, the Form
Runner, matching, Process Again, and public forms on a Salesforce Site. Setup detail:
[Form Builder](../admin-guide/forms.md).

Before you start: an org from [Before you test](before-you-test.md), with Core and Form Builder
deployed. Form Builder works on the platform-only shape and in both editions. Give the testers their
roles on the **Access** page: admin (Admin role), staff (Team Member role) and read-only (Read
Only role). Each gets its Form Builder permission set from the role.

## T-FORM-01: Build and Publish a Form

**Purpose:** confirm the Form Builder builds steps, questions and records, checks them, and
publishes a version.
**Prerequisites:** admin.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the **BarnCRM Admin Console** app, **Forms** tab (before **Error Log**; staff find it in **BarnCRM Console**), **New**. Name `Volunteer Interest`, save. | The record page opens on the **Builder** tab (the **Form Builder** panel) with one step, a person under **Records to Write**, and **Fix Before Publishing** listing that the person needs a question written to Last Name. **Publish** is disabled. |
| 2 | Set **Step Title** to `You`. Select **Add Question**: **Question** `Last Name`, **Required**, **Write To** `person (Person)`, **Field** `Last Name (LastName)`. Add `First Name` written to `FirstName` and `Email` (type Email) written to `Email`. | The three questions are under `You`. **Fix Before Publishing** is gone; **Publish** is enabled. |
| 3 | Select **Add Question** on `You`: `Age`, type Number, not written to a record. Select **Add Step**: title `Guardian`, a question `Guardian Name`, required, written to the person's `Description`. | Two steps in the left column. |
| 4 | Select the `Guardian` step. Under **Show When** choose **All Are True**, then the test `Age`, **is less than**, value `18`. | The condition shows one row. |
| 5 | Select **Preview**. Answer `Lee`, `Pat`, `pat@example.org`, then Age `16`; then change Age to `30`. | With `16` the step offers **Next** and the path shows `Guardian`; with `30` the path drops it and the step offers **Submit**, disabled, under the note that nothing is sent. Select **Preview** again to close it. |
| 6 | Select **Save Draft**. | `Draft saved...` shows. The status line still says Draft. |
| 7 | Select **Publish**. | The status says Published and `Version 1 is published...`. The **Versions** related list has V-0001. |
| 8 | Change the step title to `About You`, select **Publish**. | `Version 2 is published...`. |

**Cleanup:** None (the later scripts use this form).

## T-FORM-02: Fill In a Form and Match the Person

**Purpose:** confirm the runner checks answers, follows conditions and writes the person, found
or added.
**Prerequisites:** staff, the form from T-FORM-01, a contact `Pat Lee` with email
`pat@example.org` and a blank Description.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open `Volunteer Interest`, **Fill In** tab. Select **Next** with nothing answered. | `Answer this question.` under Last Name; the step stays. |
| 2 | Answer `Lee`, `Pat`, `pat@example.org`, `16`, select **Next**. | The `Guardian` step shows. |
| 3 | Answer `Sam Lee`, select **Submit**. | `Thank you. The answers are saved and written to BarnCRM.` |
| 4 | Select **Open Submission**. | Status Processed; the answers by question; **Records Written** shows `person (Person): found and filled in`, linked to Pat Lee. |
| 5 | Open Pat Lee. | Description is `Sam Lee`; nothing else changed. |
| 6 | Select **Fill In Another** and answer `Rivera`, `Jo`, `jo@example.org`, `40`, **Submit**. | **Submit** is on the first step (no guardian step); the submission's record is `added`, a new contact Jo Rivera. |

**Cleanup:** delete Jo Rivera.

## T-FORM-03: A Held Submission and Process Again

**Purpose:** confirm two matching people are never guessed and Process Again finishes the
submission.
**Prerequisites:** staff, the form from T-FORM-01, two contacts named `Pat Lee` with email
`twins@example.org`.

| Step | Action | Expected result |
|---|---|---|
| 1 | Fill in `Lee`, `Pat`, `twins@example.org`, `30`, **Submit**. | A message that more than one person matches and nobody was changed. |
| 2 | Open the submission. | Status Needs Review, the same message, no **Records Written**, **Process Again** offered. |
| 3 | On **Details**, set **Person** to one of the two, save. On **Submission**, select **Process Again**. | Status Processed; **Records Written** links to the person chosen. **Process Again** is gone. |

**Cleanup:** None.

## T-FORM-04: Access

**Purpose:** confirm staff fill in but never build, and read-only only looks.
**Prerequisites:** the form from T-FORM-01.

| Step | Action | Expected result |
|---|---|---|
| 1 | As staff, open the form's **Builder** tab. | The panel says you can look but not change it; no Save Draft, Publish, Add Step or Add Question. **Preview** works. |
| 2 | As read-only, open the **Form Submissions** tab and a submission. | The answers and records show; no **Process Again**. |
| 3 | As read-only, open the form's **Fill In** tab. | The form cannot be sent (an error, or Submit unavailable); nothing is written. |

**Cleanup:** None.

## T-FORM-05: Publish Refuses a Missing Field

**Purpose:** confirm a form never publishes a target the org lacks.
**Prerequisites:** admin, a sandbox where you can delete a custom field on Contact, or a form
written to a related record's object you then remove from the org.

| Step | Action | Expected result |
|---|---|---|
| 1 | Write a question to a custom Contact field, **Publish**. Then delete that field in Setup. | Version published. |
| 2 | Change any title, **Publish**. | An error naming the missing field; no new version. |
| 3 | Fill the form in. | The submission is Failed, `Nothing was written:` with the missing field; nothing else changed. |

**Cleanup:** remove the question, publish.

## T-FORM-06: Public Form on a Salesforce Site

**Purpose:** confirm a public form stores answers with no access to records, and processing
matches and fills blanks only.
**Prerequisites:** admin; the form from T-FORM-01; a person on file, `Sam Zztest`,
`sam.zztest@example.org`, mailing postal code `11111`; an active Salesforce Site set up as the
Admin Guide page Public Site shows (Setup steps 1 to 5).

| Step | Action | Expected result |
|---|---|---|
| 1 | In the Form Builder, turn on **Public on a Salesforce Site**, set **When Found** to **Replace field values with the answers**. | **Fix Before Publishing** says a public form can only fill in blank fields; Publish is unavailable. |
| 2 | Set **When Found** back to fill blanks, **Publish**. | Published; the panel lists the form's link on the Site. |
| 3 | Open **Org Checkup** in the Settings console. | **A Site Guest User Is Missing Guest Access**, naming the Site and **Form Builder Public Guest**, and **Public Form Answers Are Not Being Processed**. No finding that a guest can read people. |
| 4 | Select **Give Guest Access**, confirm; then **Schedule Processing**, confirm. | Both findings clear on the re-run. |
| 5 | In a private browser window (not signed in), open the link. Then open it on a phone, or narrow the window to phone width. | The form shows, with its steps; no BarnCRM data shows anywhere. The browser tab shows the form's name (if the Site doesn't allow it, the tab shows `Form` and the form still works: note it). At phone width it fills the screen at a readable size, with no sideways scrolling. After **Next**, a screen reader starts at the new step's "Step 2 of ..." heading. |
| 6 | Enter `Sam`, `Zztest`, `sam.zztest@example.org`, postal code `22222`, and send. | The thank-you message; nothing says whether Sam was found. |
| 7 | Leave the page open over a day, then send again. | Asked to reload the page; nothing is stored. |
| 8 | Signed in, open **Form Submissions**. | A submission with Status **Received**, Source **Public**, no Person. |
| 9 | Wait for the next quarter hour (or run Org Checkup's schedule again later), reopen it. | Status **Processed**; Person is Sam Zztest (no new contact); Sam's postal code is still `11111`. |
| 10 | Set the form's **Status** to **Closed** and reload the public page. | "This form isn't open right now." |

**Cleanup:** delete the submission, set the form back to Published or delete it, delete the
Site if you made one only for this.

## T-FORM-07: Files and Save for Later

**Purpose:** confirm a file is kept on the submission and the person, a wrong or large file is
refused, and saved answers reopen from the emailed link only.
**Prerequisites:** T-FORM-06 done (public form, Site, processing scheduled); Admin Guide Site
steps 6 and 7 done; an inbox you can read.

| Step | Action | Expected result |
|---|---|---|
| 1 | In the Form Builder add a question **Resume**, Type **File**, not written to a record; turn on **Let People Save and Finish Later**, **Days a Saved Link Works** `2`; **Publish**. | Published. Choosing a record for the file question instead shows a problem and blocks Publish. |
| 2 | In a private window open the public link; for Resume choose a `.html` file. | "Choose a PDF, picture, Word, Excel, CSV or text file." |
| 3 | Choose a PDF over 1 MB and send. | Says the files can be at most 1024 KB; nothing is sent. |
| 3a | Save a small web page (`<html>hello</html>`) as `fake.pdf`, fill in the other answers, choose it for Resume and send. | "Choose a PDF, picture, Word, Excel, CSV or text file." under Resume; nothing is stored. |
| 4 | Fill in `Sam`, `Zztest`, `sam.zztest@example.org`, choose a small PDF, then **Save and Finish Later**, enter your email, **Email Me the Link**. | "Your answers are saved..." and an email arrives with a link. |
| 5 | Open the link. | The form opens with the answers filled in and a note to choose files again. |
| 6 | Choose the PDF again and send. | The thank-you message. |
| 7 | Open the link again. | "This link to saved answers has expired or was already used." and an empty form. |
| 8 | Signed in, after processing, open the submission and Sam Zztest. | The PDF is under the submission's Files and Sam's Files. |
| 9 | As staff, fill in the form on its **Fill In** tab with a file. | Processed; the file is on the submission and the person. |
| 10 | In the private window, **Save and Finish Later** to one email address four times within an hour (reload the form between). | Three emails arrive; the fourth time the page says to try again later and no email is sent. |

**Cleanup:** delete the submissions and files, remove the file question, republish.

## T-FORM-08: Sample Data

**Purpose:** confirm the Form Builder sample data loads three example forms with submissions and takes away only itself.
**Prerequisites:** admin; Core's sample data not yet loaded; one form of your own with a submission.

| Step | Action | Expected result |
|---|---|---|
| 1 | **BarnCRM Settings**, **Load Sample Data**, wait for it to finish. | The Sample Data card shows a **Forms** count of `3`. |
| 2 | Open **Forms**. | **Volunteer Sign-Up** and **Event Registration** are Published, **Contact Us** is a Draft, beside your own form. None is public. |
| 3 | Open **Volunteer Sign-Up**, **Builder**. | Three steps; a **Parent or Guardian** step shown only for an age under 18; a person, an employer and an affiliation to write. |
| 4 | Open **Form Submissions**. | Five sample submissions: two Processed (linked to sample people), one Needs Review, two Received. |
| 5 | Fill in **Event Registration** on its **Fill In** tab. | Tick the meal question and the meal notes question appears. |
| 6 | **Remove Sample Data**. | The three sample forms with their versions and submissions are gone; your own form and its submission stay. |

**Cleanup:** None.

## T-FORM-09: Deleting a Form With Submissions

**Purpose:** confirm only a Form Builder administrator deletes a form that has submissions, and the submissions stay.
**Prerequisites:** admin with the BarnCRM Admin role (so Form Builder Admin and Manage Form Builder); a second
System Administrator user without the BarnCRM Admin role or any Form Builder set (may delete any record,
is not a Form Builder administrator); a published form `Zzdelete Test` with one submission, and a
second published form `Zzdelete Empty` with none.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the submission. | **Form Name** reads `Zzdelete Test` and **Version Number** `1`. |
| 2 | As the second administrator, delete `Zzdelete Test`. | Refused: "Zzdelete Test has submissions, so only a Form Builder administrator can delete it. To stop people filling it in, set its Status to Closed instead; its submissions stay." The form is still there. |
| 3 | As the second administrator, delete `Zzdelete Empty`. | It is deleted: a form nobody answered needs no Form Builder administrator. |
| 4 | As admin, delete `Zzdelete Test`. | It is deleted. |
| 5 | Open **Form Submissions** and the submission. | It is still there: **Form** and **Form Version** are empty, **Form Name** reads `Zzdelete Test`, **Version Number** `1`. The **Submission** tab shows the answers by question key and no **Process Again**. |

**Cleanup:** delete the submission.

## T-FORM-10: Form Builder Home

**Purpose:** confirm Form Builder Home shows the module's figures and lists, its first-run panel and New Form only for creators (Module Home pattern).
**Prerequisites:** admin and read-only testers; a production org or sandbox for the app (in a scratch org use the **Form Builder Home** tab in **BarnCRM Console**). Start with no forms for step 1.

| Step | Action | Expected result |
|---|---|---|
| 1 | As admin, before any form exists, open **BarnCRM Form Builder**. | **Form Builder Home** is the first tab and opens on **Build Your First Form** with **New Form**; no figures. |
| 2 | Click **New Form**, save a form `Home Test`, publish it, fill it in twice, the second time as someone who matches two people so it is held (as in T-FORM-03). Reload **Form Builder Home**. | Figures: **Published Forms** 1, **Submissions, Last 30 Days** 2, **Need Review** 1. **Recently Changed Forms** lists `Home Test` with a **Published** badge; **Newest Submissions** lists both, the held one with an amber **Needs Review** badge. |
| 3 | Click **Need Review**. | The Form Submissions list opens. |
| 4 | Narrow the window to phone width. | Two figures per row; each table row stacks with its column names. |
| 5 | As read-only, open **Form Builder Home**. | The same figures and lists; no **New Form**. |

**Cleanup:** delete `Home Test` and its submissions.

## T-FORM-11: A Paying Page Through the API

**Purpose:** confirm a donation page's form sent through the Form Builder API starts its checkout, and that another form sent with the same record starts no payment.
**Prerequisites:** admin; Form Builder and Fundraising installed, Payments turned on and connected in test mode; a published donation appeal with its public form; an integration user set up as in the Form Builder admin guide (Public Forms).

| Step | Action | Expected result |
|---|---|---|
| 1 | As the integration user, `GET .../forms/v1/pages/<appeal ID>`, then GET the `formId` it names and POST the answers with its `ticket` and `contextRecordId` = the appeal ID. | The answer is `Received` with a `checkoutUrl`; a **Pending** payment exists. |
| 2 | Load a different public form and POST its ticket and answers with the same `contextRecordId`. | The answer is `Received` with no `checkoutUrl`; no new payment; the submission is held as **Needs Review**. |

**Cleanup:** delete the test submissions and the pending payment.

## T-FORM-12: The Org-Wide Cap on Visitor Emails

**Purpose:** confirm save-for-later links stop at **Save-for-later emails per hour** across all forms, with the existing busy answer and one Error Log entry an hour, while each form's own caps still apply.
**Prerequisites:** T-FORM-07 done; a second public form with **Let People Save and Finish Later** on; an inbox you can read.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open BarnCRM Settings, **Forms**. | **Save-for-later emails per hour** shows `200` and **Days a personal form link works** shows `30`, neither blank. |
| 2 | Set **Save-for-later emails per hour** to `2` and save. Sign in as another admin and reopen the section. | The other admin sees `2`: the setting is org-wide. Typing `0` or `6000` is refused. |
| 3 | In a private window, **Save and Finish Later** on the first form to one address, then on the second form to another address. | Two emails arrive. |
| 4 | **Save and Finish Later** on either form to a third address. | "This form has had a lot of answers in the last hour. Try again later." No email is sent and no Form Draft is added. |
| 5 | Try a fourth address. Then open the **Error Log**. | Busy again. One Warning from `FormIntakeService.emailAllowed` says the limit of 2 was reached, not one per refusal. |
| 6 | Set the setting back to `200`; save for later once more. | The email arrives. |

**Cleanup:** set **Save-for-later emails per hour** to `200` if it is not.

## T-FORM-13: Personal Links Expire

**Purpose:** confirm a link to a person's own record works while fresh and, once older than **Days a personal form link works**, shows a kind note and opens nothing; a link changed by hand opens nothing.
**Prerequisites:** Volunteers with a **Volunteer profile form ID** set, or Events with a survey form on an event; Form Builder on a Site; a volunteer with a shift reminder sent, or an attendee with a follow-up sent.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the personal page link from the shift reminder (or the survey link from the follow-up). | The personal page (or the survey form) opens. The link's `record=` value reads `<record ID>.<number>.<code>`. |
| 2 | Change one letter of the code at the end of the link and open it. | The personal page says "This page isn't available right now." (a survey form opens, and sending it says "This form isn't open right now." and stores nothing). No mention of expiry. |
| 3 | In the original link, lower the number after the record ID by 2,678,400,000 (31 days) and open it. | The same as step 2: the code no longer matches, so a changed time opens nothing. |
| 4 | Set **Days a personal form link works** to `14` and open a link from a reminder or follow-up sent 15 or more days ago (keep one from an earlier run). | "This link has expired. To keep your details private, a personal link works only for a while..." No bookings, hours or questions show. |
| 5 | Send the next reminder (or a new follow-up) and open its link. | It opens: every reminder carries a fresh link. |
| 6 | Through the Form Builder API, `GET .../forms/v1/pages/<sign-up ID>.<expired claim>`; POST answers with that `contextRecordId`. | `{"linkExpired": true}`; the POST answers `LinkExpired` and stores nothing. |

**Cleanup:** set **Days a personal form link works** back to `30`.
