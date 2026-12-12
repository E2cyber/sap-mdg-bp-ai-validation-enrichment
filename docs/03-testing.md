# Phase 3: End-to-End Testing

## Overview

This final phase validates the complete end-to-end implementation of the **AI-Assisted Business Partner Enrichment & Standardization** solution in SAP MDG. Using a single test scenario, we will verify all three core capabilities in one click of the **Check** button:

**Testing Scope:**
1. **Company Name Standardization:** Expand an abbreviated company name (`ESB`) into its official registered legal name (`Electricity Supply Board`) and populate SAP Search Terms (`ESB` / `DUBLIN`).
2. **Address Enrichment and Formatting:** Retrieve the registered address from the external registry (**GLEIF**) and populate the separate SAP MDG address fields (`Street`, `House Number`, `Postal Code`, `City`).
3. **Acronym-Based Duplicate Detection:** Detect an acronym-based duplicate against an existing Business Partner in table `BUT000` (`0001000825 — Electricity Supply Board`).

---

## 3.1 Prerequisite: Existing Record in `BUT000` (For Duplicate Check)

To verify that our acronym-based duplicate check catches a duplicate even when the abbreviation (`ESB`) is **not** stored in the existing record's search terms, table `BUT000` contains the following active organization record:

| Field | Value in `BUT000` | Description |
| --- | --- | --- |
| **Business Partner (`PARTNER`)** | `0001000825` | Active SAP Business Partner ID |
| **Name 1 (`NAME_ORG1`)** | `Electricity Supply Board` | Full legal name (does not contain `"ESB"`) |
| **Search Term 1 (`BU_SORT1`)** | `UTILITY` | Generic search term (does not contain `"ESB"`) |
| **Search Term 2 (`BU_SORT2`)** | `DUBLIN` | City search term |

> **Why this matters:** Standard SAP character-based duplicate check compares the input (`"ESB"`) against `"Electricity Supply Board"`, finds no character similarity, and misses the duplicate. Our BAdI dynamically generates the initials pattern `'E* S* B*'` (`BUILD_ACRONYM_PATTERN`) and passes the candidate to Azure OpenAI for semantic verification.

---

## 3.2 Execute End-to-End Test in SAP MDG

### Step 1: Create a New Business Partner Change Request (Before Check)

1. Open the SAP MDG **Create Business Partner** (or Create Customer / Supplier) application.
2. Enter only the abbreviated name `ESB` and country `IE`, leaving **Search Terms**, **Street**, **House Number**, **Postal Code**, and **City** blank:

![Create Business Partner - Before Check](images/phase3/01-bp-before-check.png)

**Sample Test Data Entered:**

| Section | Field | Value Entered | Notes |
| --- | --- | --- | --- |
| **Change Request** | **Description** | `Onboard ESB Utility` | Change request description |
| **General Data** | **Name 1** | `ESB` | Only the 3-letter abbreviation is entered |
| **General Data** | **Search Term 1 / 2** | *(Leave Blank)* | Will be auto-derived by AI |
| **Address** | **Country/Region** | `IE` | Ireland (initializes the MDG address entity) |
| **Address** | **Street / House No / Postal Code / City** | *(Leave Blank)* | Will be auto-filled and split from GLEIF registry |

---

### Step 2: Click "Check" and Verify Automated Enrichment & Duplicate Detection

1. Click the **Check** button at the top of the Change Request screen.
2. Observe that the system calls the `n8n` workflow, populates the standardized company name, search terms, and split address fields on the screen, and displays the governance messages at the top:

![Business Partner Enriched and Validated - After Check](images/phase3/02-bp-after-check.png)

**Expected Field Derivations on Screen (Before vs. After Clicking Check):**

| MDG Screen Field | Before Clicking `Check` | After Clicking `Check` (Auto-Populated) | Function Verified |
| --- | --- | --- | --- |
| **Name 1 (`NAME_ORG1`)** | `ESB` | **`Electricity Supply Board`** | 1. Company Name Standardization |
| **Search Term 1 (`BU_SORT1`)** | *(Blank)* | **`ESB`** | 1. Company Name Standardization |
| **Search Term 2 (`BU_SORT2`)** | *(Blank)* | **`DUBLIN`** | 1. Company Name Standardization |
| **Street (`STREET`)** | *(Blank)* | **`Fitzwilliam Street Lower`** | 2. Address Enrichment & Formatting |
| **House Number (`HOUSE_NR1`)** | *(Blank)* | **`27`** | 2. Address Enrichment & Formatting |
| **Postal Code (`POST_COD1`)** | *(Blank)* | **`D02 KT92`** | 2. Address Enrichment & Formatting |
| **City (`CITY1`)** | *(Blank)* | **`Dublin`** | 2. Address Enrichment & Formatting |

**Expected Messages Displayed at Top of Screen:**

* ℹ️ `Address verified & enriched: Postal D02 KT92, City Dublin, Region (ENRICHED)`
* ℹ️ `AI Standardized Name: Electricity Supply Board | Search Terms: ESB / DUBLIN`
* ⚠️ `AI Duplicate Alert: 100% match with existing BP 0001000825 (Electricity Supply Board)`

---

### Step 3: Verify Cloud Execution Log in n8n

Open the **Executions** tab in your **n8n** workflow to inspect the live payload received from SAP MDG, the registry lookup response from **GLEIF**, and the structured JSON returned to SAP:

![n8n Execution Log](images/phase3/03-n8n-execution-log.png)

---

## ✅ Testing Checklist

- [ ] Entered abbreviated Name 1 (`ESB`) and Country (`IE`) in SAP MDG
- [ ] Clicked **Check** and verified `Name 1` updated to `Electricity Supply Board`
- [ ] Verified `Search Term 1` (`ESB`) and `Search Term 2` (`DUBLIN`) populated automatically
- [ ] Verified `Street` (`Fitzwilliam Street Lower`), `House Number` (`27`), `Postal Code` (`D02 KT92`), and `City` (`Dublin`) populated into their separate fields in the Address section
- [ ] Verified AI Duplicate Alert matched existing Business Partner `0001000825` in `BUT000`

---
