# Phase 4: End-to-End Testing

## Overview

This final phase validates the complete end-to-end implementation of the **AI-Powered Business Partner Validation & Enrichment** solution in SAP MDG. Using a single test scenario, we will verify all four governance capabilities in one click of the **Check** button:

**Testing Scope:**
- Expand an abbreviated company name (`ESB`) into its official legal name (`Electricity Supply Board`) and auto-generate SAP Search Terms (`ESB` / `DUBLIN`)
- Automatically fetch and populate the missing Street, House Number, Postal Code, and City from the official **G20 GLEIF** registry
- Validate the European VAT number (`IE8Y52604J`) live against the official **European Commission VIES** government database
- Detect an acronym-based duplicate against an existing Business Partner in table `BUT000` (`0001000825 — Electricity Supply Board`)

---

## 4.1 Prerequisite: Existing Record in `BUT000` (For Duplicate Check)

To verify that our dynamic acronym duplicate check catches a duplicate even when the abbreviation (`ESB`) is **not** stored in the existing record's search terms, table `BUT000` contains the following active organization record:

| Field | Value in `BUT000` | Description |
| --- | --- | --- |
| **Business Partner (`PARTNER`)** | `0001000825` | Active SAP Business Partner ID |
| **Name 1 (`NAME_ORG1`)** | `Electricity Supply Board` | Full legal name (does not contain `"ESB"`) |
| **Search Term 1 (`BU_SORT1`)** | `UTILITY` | Generic search term (does not contain `"ESB"`) |
| **Search Term 2 (`BU_SORT2`)** | `DUBLIN` | City search term |

> **Why this matters:** Standard SAP character-based duplicate check compares the user's input (`"ESB"`) against `"Electricity Supply Board"`, finds no character similarity, and misses the duplicate. Our BAdI dynamically generates the initials pattern `'E* S* B*'` (`BUILD_ACRONYM_PATTERN`) and passes the candidate to Azure OpenAI for semantic verification.

---

## 4.2 Execute End-to-End Test in SAP MDG

### Step 1: Create a New Business Partner Change Request (Before Check)

1. Open the SAP MDG **Create Business Partner** (or Create Customer / Supplier) application.
2. Enter only the minimal abbreviated details below, leaving **Search Terms**, **Street**, **House Number**, **Postal Code**, and **City** completely blank:

![Create Business Partner - Before Check](images/phase4/01-bp-before-check.png)
![Create Business Partner - Before Check](images/phase4/01-bp-before-check-1.png)

**Sample Test Data Entered by User:**

| Section | Field | Value Entered | Notes |
| --- | --- | --- | --- |
| **Change Request** | **Description** | `Onboard ESB Utility` | Change request description |
| **General Data** | **Name 1** | `ESB` | Only the 3-letter abbreviation is typed |
| **General Data** | **Search Term 1 / 2** | *(Leave Blank)* | Will be auto-derived by AI |
| **Address** | **Country/Region** | `IE` | Ireland (initializes the MDG address entity) |
| **Address** | **Street / House No / Postal Code / City** | *(Leave Blank)* | Will be auto-filled from official GLEIF registry |
| **Tax Numbers** | **Tax Category** | `IE0` | Ireland VAT Number category |
| **Tax Numbers** | **Tax Number** | `IE8Y52604J` | Official Irish EU VAT number for ESB |

---

### Step 2: Click "Check" and Verify Automated Enrichment & Validation

1. Click the **Check** button at the top of the Change Request screen.
2. Observe that the system calls the cloud orchestration workflow and automatically populates the missing fields and displays four governance messages at the top of the screen:

![Business Partner Enriched and Validated - After Check](images/phase4/02-bp-after-check.png)
![Business Partner Enriched and Validated - After Check](images/phase4/02-bp-after-check-1.png)

**Expected Field Derivations on Screen (Before vs. After Clicking Check):**

| MDG Screen Field | Before Clicking `Check` | After Clicking `Check` (Auto-Populated) | Source of Truth |
| --- | --- | --- | --- |
| **Name 1 (`NAME_ORG1`)** | `ESB` | **`Electricity Supply Board`** | Official GLEIF Registry + AI Standardization |
| **Search Term 1 (`BU_SORT1`)** | *(Blank)* | **`ESB`** | AI Brand/Acronym Extraction |
| **Search Term 2 (`BU_SORT2`)** | *(Blank)* | **`DUBLIN`** | AI Standardized City |
| **Street (`STREET`)** | *(Blank)* | **`Fitzwilliam Street Lower`** | Official G20 GLEIF Registry (`api.gleif.org`) |
| **House Number (`HOUSE_NR1`)** | *(Blank)* | **`27`** | AI Street/House Number Split |
| **Postal Code (`POST_COD1`)** | *(Blank)* | **`D02 KT92`** | Official G20 GLEIF Registry (`api.gleif.org`) |
| **City (`CITY1`)** | *(Blank)* | **`Dublin`** | Official G20 GLEIF Registry (`api.gleif.org`) |

**Expected Validation & Governance Messages Displayed at Top of Screen:**

* ℹ️ `EU VAT IE8Y52604J verified (IE): ELECTRICITY SUPPLY BOARD` *(Verified live via EU Commission VIES API)*
* ℹ️ `Address verified & enriched: Postal D02 KT92, City Dublin, Region (ENRICHED)` *(Verified live via G20 GLEIF API)*
* ℹ️ `AI Standardized Name: Electricity Supply Board | Search Terms: ESB / DUBLIN` *(Standardized via Azure OpenAI)*
* ⚠️ `AI Duplicate Alert: 100% match with existing BP 0001000825 (Electricity Supply Board)` *(Matched against `BUT000` via dynamic acronym pattern `E* S* B*`)*

---

### Step 3: Verify Cloud Execution Log in n8n

Open the **Executions** tab in your **n8n** workflow to inspect the live payload received from SAP MDG, the official JSON responses from **EU VIES** and **GLEIF**, and the structured JSON returned to SAP:

![n8n Execution Log](images/phase4/03-n8n-execution-log.png)

---

## ✅ Phase 4 Testing Checklist

- [ ] Entered abbreviated Name 1 (`ESB`), Country (`IE`), and VAT (`IE0` / `IE8Y52604J`) in SAP MDG
- [ ] Clicked **Check** and verified `Name 1` updated to `Electricity Supply Board`
- [ ] Verified `Search Term 1` (`ESB`) and `Search Term 2` (`DUBLIN`) populated automatically
- [ ] Verified `Street` (`Fitzwilliam Street Lower`), `House Number` (`27`), `Postal Code` (`D02 KT92`), and `City` (`Dublin`) populated automatically in the Address section
- [ ] Verified EU VIES VAT confirmation message appeared at the top of the screen
- [ ] Verified AI Duplicate Alert matched existing Business Partner `0001000825` in `BUT000`

---

