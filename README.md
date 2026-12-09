# SAP S/4HANA MDG Business Partner AI Validation & Enrichment (`n8n` & `SAP BTP`)

An enterprise-grade **AI & Authoritative Regulatory Registry Validation, Enrichment, and Semantic/Acronym Duplicate Detection** solution for **SAP S/4HANA Master Data Governance — Business Partner (`BP` / Customer / Supplier)**.

When a requester or Data Steward clicks **Check** on a Business Partner Change Request (`ZBP1P1`, `ZSUF1P1`, `ZCUF1P1`), the cross-entity derivation BAdI **`USMD_RULE_SERVICE_CROSS_ET`** (`IF_EX_USMD_RULE_SERVICE2~DERIVE`) communicates with a cloud orchestration service (**n8n** or **SAP BTP**) to execute **4 automated governance checks** in under 2 seconds and write enriched fields directly onto the MDG UI.

> **Companion Repositories (If you are new to SAP, in these guides I explained how to create classes and other ABAP objects):**
> * [sap-mdg-custom-site-reuse-mode](https://github.com/E2cyber/sap-mdg-custom-site-reuse-mode)
> * [sap-fiori-mdg-custom-site-app](https://github.com/E2cyber/sap-fiori-mdg-custom-site-app)

---

## 🎯 Core Capabilities (The 4 Governance Pillars)

1. **📍 Official Postal & Address Verification (G20 GLEIF Registry API)**
   * Queries the authoritative **[Global Legal Entity Identifier Foundation (GLEIF) API](https://api.gleif.org/api/v1/lei-records)** (`api.gleif.org`) dynamically in real time.
   * Verifies or auto-derives the official registered **Street (`STREET`)**, **House Number (`HOUSE_NR1`)**, **Street Supplement (`STRSUPPL1`)**, **Postal Code (`POST_COD1`)**, **City (`CITY1`)**, **Country (`REF_POSTA`)**, and **SAP Region (`RFE_POST`)** directly into MDG entity `AD_POSTAL`.
   * Flags an MDG Warning (`005`) if the user-entered Postal Code conflicts with the official registry.

2. **🧾 Live EU VAT Verification & Cross-Validation (Official EU Commission VIES API)**
   * Queries the official **[European Commission VIES REST API](https://ec.europa.eu/taxation_customs/vies/rest-api/)** (`ec.europa.eu`) in real time.
   * Validates whether the EU VAT number (`BP_TAXNUM`) is legally active (`VALID` vs `INVALID`).
   * Cross-validates that the **Tax Country prefix** matches the **BP Address Country** (`COUNTRY_MISMATCH` alert).
   * Supports automatic derivation of verified `BP_TX_TYP` (`<Country>0`, e.g., `IE0`, `DE0`, `NL0`) and `TAXNUM` into entity `BP_TAXNUM`.

3. **🤖 Azure OpenAI Data Standardization & SAP Field Splitting**
   * Standardizes messy input into official English legal organization names in `BP_CENTRL-NAME_ORG1` and synchronizes `AD_NAME_O-NAME1`.
   * Auto-generates **Search Term 1 (`BU_SORT1`)** (primary brand/acronym in uppercase) and **Search Term 2 (`BU_SORT2`)** (standardized city in uppercase).
   * Intelligently splits combined free-text street strings (e.g., `"1 Airside Business Park, Swords"`) into dedicated SAP fields (`STREET`, `HOUSE_NR1`, `STRSUPPL1`).

4. **🔍 Dynamic Acronym & Semantic Duplicate Check Against Live `BUT000`**
   * Standard SAP HANA character-based fuzzy search misses acronyms when the acronym is not maintained in Search Term 1 (e.g., user enters **`"ESB"`** or **`"DAA"`**, while `BUT000` stores **`"Electricity Supply Board"`** or **`"Dublin Airport Authority"`**).
   * Our ABAP class dynamically generates an acronym-initials SQL pattern (`'ESB'` -> `'E* S* B*'`, `'DAA'` -> `'D* A* A*'`) alongside prefix queries on `BUT000`, passing real active `BUT000` candidates to Azure OpenAI for semantic comparison.

---

## 🏗️ End-to-End Architecture

```text
====================================================================================
 🖥️ SAP S/4HANA MDG (Data Model: BP | CR Types: ZBP1P1, ZSUF1P1, ZCUF1P1)
====================================================================================
  BAdI Spot: USMD_RULE_SERVICE -> BAdI: USMD_RULE_SERVICE_CROSS_ET (Filter: MODEL=BP)
  Class: ZCL_MDG_BP_BTP_AI_GUARDIAN (IF_EX_USMD_RULE_SERVICE2~DERIVE)
   ├─ 1. Reads Delta + Model Buffer: BP_HEADER, BP_CENTRL, ADDRNO, AD_POSTAL, AD_NAME_O, BP_TAXNUM
   ├─ 2. Queries real candidate BPs from BUT000 (including dynamic acronym initials E* S* B*)
   ├─ 3. Prevents duplicate roundtrip calls via SHA1 state cache (ZMDG_BP_AI_GUARD_CACHE)
   └─ 4. Sends JSON POST via SM59 Destination 'BTP_MDG_BP_AI' (or Webhook URL)
                                    │
                                    ▼
====================================================================================
 ☁️ CLOUD ORCHESTRATION LAYER (Section 1: n8n   OR   Section 2: SAP BTP)
====================================================================================
   ├─ Step 1: Dynamic Acronym Expansion & Official G20 GLEIF API Lookup (api.gleif.org)
   ├─ Step 2: Official EU Commission VIES VAT API Lookup (ec.europa.eu)
   ├─ Step 3: Azure OpenAI (GPT-4o / GPT-4o-mini) Standardization & Semantic Match
   └─ Step 4: Post-AI Live VIES Verification Guardrail & ABAP JSON Formatting
                                    │
                                    ▼
====================================================================================
 🖥️ BACK IN SAP S/4HANA MDG UI (io_write_data->write_data + et_message_info)
====================================================================================
   ✨ Auto-writes derived fields to BP_CENTRL, AD_POSTAL, AD_NAME_O, and BP_TAXNUM
   ✅ Displays verification, enrichment, mismatch, and duplicate alerts on the CR UI
```

---

## ⚡ Section 1: `n8n` + `ngrok` Setup (Copy-Paste Ready)

![n8n Workflow Overview](docs/images/02-n8n-workflow-canvas.png)

### Option 1A: One-Click Import into `n8n`
1. Open [`n8n/mdg-bp-ai-guardian-workflow.json`](n8n/mdg-bp-ai-guardian-workflow.json) and copy the entire JSON file.
2. Open a blank workflow canvas in **n8n** and press **`Ctrl + V`** (Paste).
3. Connect your **Azure OpenAI Chat Model** node to the `Model*` input of the **Basic LLM Chain** node and toggle the workflow **Active**.

### Option 1B: Node-by-Node Copy-Paste Files
* **Node 1 (`Webhook`):** `POST`, Path: `api/v1/validate-bp`, Respond: `Using 'Respond to Webhook' Node`
* **Node 2 (`EU VIES & GLEIF Lookup`):** Copy code from [`n8n/node2-gleif-vies-lookup.js`](n8n/node2-gleif-vies-lookup.js)
* **Node 3 (`Basic LLM Chain`):** Copy prompt from [`n8n/node3-azure-openai-prompt.txt`](n8n/node3-azure-openai-prompt.txt)
* **Node 4 (`Format ABAP JSON`):** Copy code from [`n8n/node4-vies-verify-format-abap.js`](n8n/node4-vies-verify-format-abap.js)

---

## ☁️ Section 2: `SAP BTP` Cloud Foundry Setup

The [`btp/`](btp/) directory contains the native **SAP BTP Cloud Foundry** Python FastAPI microservice that replaces `n8n` + `ngrok` with zero changes to the ABAP BAdI class.

1. **Deploy to SAP BTP Cloud Foundry:**
   ```bash
   cd btp
   cf login -a https://api.cf.<region>.hana.ondemand.com
   cf set-env mdg-bp-ai-guardian AZURE_OPENAI_ENDPOINT "https://<your-resource>.openai.azure.com/"
   cf set-env mdg-bp-ai-guardian AZURE_OPENAI_KEY "<your-api-key>"
   cf push
   ```
2. **Configure SAP S/4HANA `SM59` Destination:**
   * Create HTTP Destination **`BTP_MDG_BP_AI`** (Type `G`) pointing to `https://mdg-bp-ai-guardian.cfapps.<region>.hana.ondemand.com/api/v1/validate-bp`.
   * `ZCL_MDG_BP_BTP_AI_GUARDIAN` automatically prioritizes `SM59` destination `BTP_MDG_BP_AI`.

---

## 🖥️ SAP S/4HANA MDG ABAP Implementation

All ABAP artifacts are located in [`src/abap/`](src/abap/):
* **Implementing Class:** [`src/abap/zcl_mdg_bp_btp_ai_guardian.clas.abap`](src/abap/zcl_mdg_bp_btp_ai_guardian.clas.abap)
* **ABAP Unit Test Suite (31 Unit Tests):** [`src/abap/zcl_mdg_bp_btp_ai_guardian.clas.testclasses.abap`](src/abap/zcl_mdg_bp_btp_ai_guardian.clas.testclasses.abap)
* **Enhancement Implementation (`SE19`):** [`src/abap/zenh_mdg_bp_btp_ai_guardian.enho.json`](src/abap/zenh_mdg_bp_btp_ai_guardian.enho.json)

---

## 🎬 Live Demo Screenshots & Test Scenarios

![SAP MDG Live Demo Result](docs/images/01-mdg-bp-ai-demo-result.png)

| Scenario | MDG User Input | Expected Automated Result on Click of `Check` |
| :--- | :--- | :--- |
| **1. Acronym + Address Enrichment (`ESB`)** | **Name 1:** `ESB`<br>**Country:** `IE` | • Expands `Name 1` -> **`Electricity Supply Board`**<br>• Populates `Search Terms` -> **`ESB` / `DUBLIN`**<br>• Enriches `AD_POSTAL` from GLEIF -> **`Fitzwilliam Street Lower`, `27`, `D02 KT92`, `Dublin`**<br>• Matches existing BP **`0001000825`** in `BUT000` via dynamic acronym pattern `E* S* B*` |
| **2. Messy Street Split & Live EU VAT (`Ryanair`)** | **Name 1:** `ryanair airline dublin`<br>**Street:** `1 Airside Business Park, Swords`<br>**Country:** `IE`<br>**Tax (`IE0`):** `IE4749148U` | • Standardizes `Name 1` -> **`Ryanair Designated Activity Company`**<br>• Splits `Street` -> **`Airside Business Park`** & `House No` -> **`1`**<br>• Enriches `Postal Code` -> **`K67 NY94`**<br>• Verifies **`IE4749148U`** live via EU Commission VIES API |
| **3. Tax Country vs. Address Country Mismatch** | **Name 1:** `Unilever PLC`<br>**Country:** `NL`<br>**Tax (`IE0`):** `IE4749148U` | • Raises MDG Warning: **`Tax Country (IE) does not match Address Country (NL)`** |
| **4. Invalid EU VAT & Postal Code Mismatch** | **Name 1:** `Kerry Group`<br>**Postal Code:** `D01 R2P3`<br>**City:** `Tralee`, **Country:** `IE`<br>**Tax (`IE0`):** `IE9999999X` | • Live VIES check flags **`EU VAT IE9999999X is INVALID in official VIES registry (IE)`**<br>• GLEIF check flags **`Address mismatch: Entered D01 R2P3, Official registry is V92 EH11 (Tralee)`** and updates Postal Code to **`V92 EH11`** |
