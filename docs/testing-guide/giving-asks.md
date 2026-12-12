# Fundraising: Asks

Scripts for the Ask Pipeline: stages, the board, moving and closing asks, and the gift or pledge a won ask can produce. Setup detail: [Ask Pipeline](../admin-guide/ask-pipeline.md).

Before you start: an org from [Before you test](before-you-test.md), with Core and Fundraising deployed and sample data loaded. Work in the **BarnCRM Fundraising** app. A default fund must be set (script T-GIFT-01 in [Fundraising: gifts, funds and batches](giving-gifts-funds-batches.md)). Sample data adds 11 asks: seven open across every default stage (one past its target date, one for an organization), one declined, one withdrawn and two won as pledges.

## T-ASK-01: Stages in Settings

**Purpose:** confirm the default stages, a changed list, and that an unlisted stage is refused.
**Prerequisites:** an admin (see [Test users](before-you-test.md#test-users)).
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **BarnCRM Settings**, **Fundraising**, and find **Ask Pipeline stages, in order**. | It shows the default `Identified;Qualified;Cultivating;Ask Planned;Asked`. |
| 2 | Open the **Ask Pipeline** tab in the **BarnCRM Fundraising** app. | Five columns in that order, each with a count of 0. Page title **Ask Pipeline**. |
| 3 | Set **Ask Pipeline stages, in order** to `Prospect;Cultivating;Asked` and save. Reload **Ask Pipeline**. | Three columns: **Prospect**, **Cultivating**, **Asked**. |
| 4 | Open the **Asks** tab, click **New**, choose **Donor Contact** `Luis Garcia`, set **Stage** to `Maybe`, save. | Refused: the stage is not in the list. |
| 5 | Set **Ask Pipeline stages, in order** back to the default (or clear it) and save. | The five default columns return. |

**Cleanup:** none.

## T-ASK-02: Create an Ask From a Person's Page

**Purpose:** confirm an ask saves with its defaults and one-donor rule.
**Prerequisites:** staff.
**Smoke:** yes

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the person `Luis Garcia`. In the **Asks** related list click **New**. | The form opens with the donor already chosen. |
| 2 | Enter **Ask Amount** `5000`, **Target Date** 30 days out, **Next Step** `Call about the roof`. Leave **Stage** empty. Save. | The ask is saved and numbered like ASK-000001. |
| 3 | Read the fields. | **Stage** is the first stage, **Outcome** is Open, **Assigned To** is you, **Stage Changed Date** is filled in, **Closed Date** is empty. |
| 4 | Click **New** again. Choose both **Donor Contact** and **Donor Account**. Save. | Refused: an ask needs exactly one donor. |
| 5 | Clear both donors. Save. | Refused for the same reason. |
| 6 | Cancel. Open **Ask Pipeline**. | The first column shows 1 ask. |

**Cleanup:** keep the ask for the next scripts.

## T-ASK-03: Board Totals, Drag and Move To

**Purpose:** confirm totals, the card contents, dragging and the card menu.
**Prerequisites:** staff; the ask from T-ASK-02. Add a second open ask of `2000` for `Harper Garcia`, Assigned To a different user if you can.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Ask Pipeline**, **Board**. Read the top. | **Open Asks** 2, **Open Ask Total** 7,000.00, **Won This Fiscal Year** 0, **Declined This Fiscal Year** 0. |
| 1a | In an org with no asks, open **Ask Pipeline** as staff. | The empty state shows one **New Ask** button; the top of the page has none. |
| 2 | Read the first column. | Count 2 and total 7,000.00. Each card shows donor, ask amount, target date, next step, assigned to and "0 days in this stage". |
| 3 | Drag the Luis Garcia card to **Cultivating**. | The card moves. **Identified** shows 1 and 2,000.00; **Cultivating** shows 1 and 5,000.00. |
| 4 | Open the Harper Garcia card's menu. | It offers **Move to** each other stage, **Open** and **Close Ask**. |
| 5 | Choose **Move to Ask Planned**. | The card moves to **Ask Planned**, and a screen reader hears "Moved the ask from Identified to Ask Planned." |
| 5a | Focus the Harper Garcia card, press Space, then the Right arrow, then Enter. On a touch screen, press and hold the Luis Garcia card and drag it to **Qualified**. | Each card moves one column and the move is announced; Escape before Enter leaves the card where it was. |
| 5b | On a card choose **Close Ask**, **Won**, **Link a Gift or Commitment Already Entered**, and type in the gift picker, then the **Or a Commitment** picker. Cancel. | Each gift shows its name with gift date and amount; each commitment its start date and expected total. |
| 6 | Click **List**. | A table with **Ask**, **Donor**, **Stage**, **Ask Amount**, **Target Date**, **Next Step**, **Assigned To** and **Days in Stage**, in stage order. Click **Board** to return. |
| 7 | Click **My Asks**, then **Everyone's Asks**. | **My Asks** shows only asks assigned to you; **Everyone's Asks** shows both. |

**Cleanup:** none.

## T-ASK-04: Close an Ask as Won

**Purpose:** confirm each of the four results of a won ask.
**Prerequisites:** staff; four open asks for `Luis Garcia`, each with an **Ask Amount** of `1000` (A, B, C, D). Create a gift of `500` for `Harper Garcia` and a gift of `300` for `Luis Garcia` for the link steps.

| Step | Action | Expected result |
|---|---|---|
| 1 | On card A choose **Close Ask**. **How Did It End?** `Won`. | **What Did It Produce?** shows **Record the Gift Now**, **Record a Pledge**, **Link a Gift or Commitment Already Entered** and **Record It Later**. |
| 2 | Choose **Record the Gift Now**: **Amount** `1000`, **Gift Date** today, a **How It Arrived** value. Save. | The card moves to **Recently Closed** with a **Won** badge. **Won This Fiscal Year** counts it. |
| 3 | Open ask A. | **Outcome** Won, **Closed Date** today, **Resulting Gift** filled in. Open the gift: donor, fund and appeal match the ask, and the gift is posted as Quick Gift Entry would post it. |
| 4 | On card B choose **Close Ask**, **Won**, **Record a Pledge**: **Pledge Total** `1200`, **First Payment Date** today, **How Often** `Monthly`, **Number of Payments** `12`. Save. | Ask B shows **Resulting Commitment**. The commitment is type Pledge with a 12 row payment schedule of 100.00 each. |
| 5 | On card C choose **Close Ask**, **Won**, **Link a Gift or Commitment Already Entered**, and pick the 300 gift of Luis Garcia. Save. | Ask C shows that gift as **Resulting Gift**. |
| 6 | Repeat on card D but try to pick the gift of Harper Garcia. | Refused: it belongs to a different donor. Nothing is saved and the ask stays open. |
| 7 | On card D choose **Record It Later**. Save. | Ask D is Won with no resulting gift. Edit it and set **Resulting Gift** to a Luis Garcia gift. It saves. |

**Cleanup:** keep the asks for T-ASK-06.

## T-ASK-05: Declined, Withdrawn and Next Ask Date

**Purpose:** confirm the other two outcomes and the optional next ask date.
**Prerequisites:** staff; two more open asks (E, F).

| Step | Action | Expected result |
|---|---|---|
| 1 | On card E choose **Close Ask**, **Declined**, **Next Ask Date** a date six months out. Save. | The card moves to **Recently Closed** with a **Declined** badge and cannot be dragged. **Declined This Fiscal Year** counts it. |
| 2 | Open ask E. | **Outcome** Declined, **Closed Date** today, **Next Ask Date** as typed. |
| 3 | On card F choose **Close Ask**, **Withdrawn**, no **Next Ask Date**. Save. | The card moves to **Recently Closed**. **Declined This Fiscal Year** does not change. |
| 4 | Open ask F. | **Outcome** Withdrawn, **Closed Date** today. |

**Cleanup:** keep E for T-ASK-06.

## T-ASK-06: Reopen and History

**Purpose:** confirm reopening and the history list.
**Prerequisites:** staff; ask E (Declined) and ask F (Withdrawn).

| Step | Action | Expected result |
|---|---|---|
| 1 | On **Ask Pipeline**, in **Recently Closed**, open card E's menu and choose **Reopen Ask**. | A window says the ask goes back on the board at its stage and a linked gift or pledge stays linked. Choose **Cancel**: nothing changes. |
| 2 | Choose **Reopen Ask** again and confirm. | "The ask from ... is open again, at ..." Ask E is back in its stage column. Open it: **Outcome** Open, **Closed Date** empty. |
| 2a | Open ask F, edit it, set **Outcome** to `Open`. Save. | Saved. **Closed Date** is empty and F is back on the board. |
| 3 | Change E's **Ask Amount** to `2500` and **Target Date**. Save. | Saved. |
| 4 | On ask E, read the **Ask History** list. | Rows for the **Outcome** change (Declined to Open), the **Ask Amount** change and the **Target Date** change, each with who and when. |

**Cleanup:** none.

## T-ASK-07: A Read Only User

**Purpose:** confirm Fundraising Read Only sees the board and cannot change it.
**Prerequisites:** a user with **Fundraising Read Only** only; open asks exist.

| Step | Action | Expected result |
|---|---|---|
| 1 | Log in as that user. Open **Ask Pipeline**. | The board and totals show. |
| 2 | Look at the top of the page, then try to drag a card and open a card's menu. | A line says you can see asks but not change them. **New Ask** is not shown. Cards do not drag, and the menu offers only **Open**. |
| 3 | Open an ask and try to edit it. | Refused: no edit access. |

## T-ASK-08: Open Asks Set the Donor's Next Ask Date

**Purpose:** confirm the earliest open ask's Target Date lands on the donor, moves with the asks, takes a closed last ask's own Next Ask Date, and is cleared only when the asks had set it.
**Prerequisites:** a user with **Fundraising Staff Access**; a person with no Next Ask Date and no asks; **Next Ask Date** on the Contact page layout.

| Step | Action | Expected result |
|---|---|---|
| 1 | Create two open asks for the person, Target Dates in 30 days and in 10 days. Open the person. | **Next Ask Date** is the date 10 days out. |
| 2 | Change the 10-day ask's Target Date to 5 days out. Reload the person. | **Next Ask Date** is 5 days out. |
| 3 | Close that ask as **Won** (or **Declined**). Reload the person. | **Next Ask Date** is 30 days out, from the ask still open. |
| 4 | Close the last ask as **Declined**. Reload the person. | **Next Ask Date** is empty. |
| 5 | Create an open ask with a Target Date 15 days out. Then edit the person's **Next Ask Date** by hand to 90 days out. Close the ask as **Withdrawn**. | **Next Ask Date** stays 90 days out: a date entered by hand is kept. |
| 6 | Clear the person's **Next Ask Date**. Create an open ask with a Target Date 20 days out. Close it as **Won** and, in the same save, set the ask's **Next Ask Date** to a year from today. Reload the person. | **Next Ask Date** is a year from today, carried from the closed ask. |
| 7 | Create an open ask with a Target Date 20 days out, then close it as **Declined** with the ask's **Next Ask Date** set to yesterday. Reload the person. | **Next Ask Date** is empty: a past ask-again date is not carried. |

**Cleanup:** delete the test asks and clear the person's **Next Ask Date**.

## T-ASK-11: A Person Account Is One Donor

**Purpose:** confirm that in a person account org an ask saved on the contact behind a person account is saved on the account, so the person is one donor.
**Prerequisites:** a person account org (not a Platform-only org); a user with Fundraising Staff Access; a person account, Eli.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open **Ask Pipeline**, click **New Ask**, and choose Eli's contact as **Donor Contact**. Fill **Ask Amount** and **Target Date** and save. | The ask saves. Its **Donor Account** is Eli's account and **Donor Contact** is empty. |
| 2 | Open Eli's account. | The ask is in its **Asks** list, and its **Next Ask Date** is the ask's Target Date. |
| 3 | Create an ask for an ordinary contact (not a person account). | It keeps that contact as **Donor Contact**. |
| 4 | Read the new asks' record numbers. | Each reads `ASK-` and six digits. |

**Cleanup:** delete the test asks and clear Eli's **Next Ask Date**.

## T-ASK-12: Reopen Ask From the Ask Page

**Purpose:** confirm the Reopen Ask action on an ask's page reopens a closed ask of any age, and says so on an open one (people-giving-19).
**Prerequisites:** a user with Fundraising Staff Access; one closed ask (Outcome Declined) and one open ask.

| Step | Action | Expected result |
|---|---|---|
| 1 | Open the closed ask and click **Reopen Ask** at the top of the page. | A **Reopen Ask** window asks to confirm, with **Reopen Ask** and **Cancel**. |
| 2 | Click **Cancel**. | The window closes; the ask is unchanged. |
| 3 | Click **Reopen Ask** again and confirm. | A success toast. **Outcome** is **Open** and **Closed Date** is empty. |
| 4 | Open the open ask and click **Reopen Ask**. | The window says the ask is already open and offers only **Close**. |

**Cleanup:** close the reopened ask as Declined again, or delete it.
