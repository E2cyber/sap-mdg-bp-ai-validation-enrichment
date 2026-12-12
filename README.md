You are **100% right on both points, Naveen!**

1. **Why my "Billing vs. Legal HQ" note was confusing (and didn't match what our code actually does):**
   In our ABAP method `ADD_CHANGE`, whenever `lv_derv <> lv_curr`, **our code directly writes/overwrites the derived values (`Street`, `House Number`, `Street Supplement`, `Postal Code`, `City`) onto the Change Request screen!** And GLEIF stores the **Legal Entity's registered address** for that country. Adding a theoretical note about "billing vs. branch addresses" only confused the explanation. Let’s remove that note completely and state simply what the tool actually does!
2. **Removing Function #4 (EU VAT / VIES Validation) Completely:**
   Since VIES is just a deterministic lookup where AI is not needed, **removing VAT/VIES completely** makes your project much sharper and 100% focused on the **Three Main AI Functions**:
   1. **Company Name Standardization** (`ESB` $\rightarrow$ `Electricity Supply Board`, plus `Search Term 1` / `Search Term 2`)
   2. **Address Enrichment and Formatting** (retrieving the registered address from GLEIF and splitting messy combined strings like `"Building 2, 1 Airside Business Park, Swords"` into `Street`, `House Number`, `Street Supplement`, `City`, and `Postal Code`)
   3. **Acronym-Based Duplicate Detection** (`DAA` $\rightarrow$ `Dublin Airport Authority Public Limited Company` in `BUT000`)

Let’s clean this up step-by-step across **1) `README.md`**, **2) Your SAP ABAP Class (`ZCL_MDG_BP_BTP_AI_GUARDIAN`)**, and **3) Your `n8n` Workflow & `docs/` files**.

---

### 📄 Step 1: Copy & Replace `README.md` (Focused 100% on the 3 Main AI Functions — No VIES/VAT!)

```markdown
# AI-Assisted SAP MDG Business Partner Enrichment & Standardization

![SAP MDG](https://img.shields.io/badge/SAP-MDG-0FAAFF?style=flat-square&logo=sap)
![ABAP](https://img.shields.io/badge/ABAP-00599C?style=flat-square)
![Azure OpenAI](https://img.shields.io/badge/Azure_OpenAI-0078D4?style=flat-square&logo=microsoftazure)
![n8n](https://img.shields.io/badge/Workflow-n8n-EA4B71?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

> **AI-assisted SAP MDG Business Partner enrichment using external registry data, intelligent data standardization, and duplicate detection.**

---

## 📖 Introduction

In most enterprise SAP landscapes, **Master Data Stewards** are responsible for creating, reviewing, and governing Business Partner (**Customer** and **Supplier**) Change Requests in **SAP Master Data Governance (SAP MDG)**—or the Change Requests arrive in MDG from upstream systems such as **SAP Ariba** (for Suppliers) or **SAP Sales Cloud / CRM** (for Customers).

Even when data is maintained by a Data Steward or received from upstream systems and external registries, several practical data quality challenges still require manual cleanup inside SAP MDG:

* **Abbreviated or unstandardized company names:** A request arrives with an abbreviation (such as `ESB` or `DAA`) instead of the full registered legal name, or lacks standardized SAP Search Terms.
* **Messy, combined address strings:** Upstream systems, supplier forms, or external registry lookups often provide the address as a single combined line (for example, `"Building 2, 1 Airside Business Park, Swords"`), whereas SAP MDG requires the **Street Name**, **House Number**, **Street Supplement**, and **Postal Code/City** to be split into separate, dedicated fields.
* **Acronym-based duplicates in SAP (`BUT000`):** Standard SAP duplicate checks compare character spelling and often miss duplicates when an existing Business Partner is stored under its full legal name (`Dublin Airport Authority Public Limited Company`) and the new Change Request uses its acronym (`DAA`).

The goal of this project is to provide a practical blueprint showing how **SAP MDG can be enhanced** by combining **external registry data** (enterprises may use commercial providers like **Dun & Bradstreet (D&B)**, **CDQ**, or open registries like **GLEIF** used in this sandbox demo) with **AI-assisted standardization and duplicate detection** when clicking **Check** on a Change Request.

---

## 🎯 The Three Main Functions

When the Data Steward clicks **Check** on a Business Partner Change Request, the solution performs three main functions:

---

### 1. Company Name Standardization

Resolves abbreviations or informal names into the official registered company name and populates the relevant SAP MDG fields (`Name 1`, `Search Term 1`, and `Search Term 2`).

* **Example:**
  * **Input:** `ESB`
  * **Output:**
    * **Name 1 (`NAME_ORG1`):** `Electricity Supply Board`
    * **Search Term 1 (`BU_SORT1`):** `ESB`
    * **Search Term 2 (`BU_SORT2`):** `DUBLIN`

* **How it worked previously:**  
  Data Stewards had to manually look up what an abbreviation stood for, retype the full legal name into `Name 1`, and manually decide what keywords to put into `Search Term 1` and `Search Term 2`.
* **Can this be done using pure ABAP in production?**  
  **No, not reliably.** Pure ABAP can convert text to uppercase or replace fixed suffixes (like `LTD` $\rightarrow$ `Limited`), and it can check if an acronym matches initials in `BUT000` if the partner already exists in SAP. However, when a user types an abbreviation or informal noise words (like `"ryanair airline dublin"`), ABAP cannot understand which word is the core brand name (`RYANAIR`) versus a generic industry or city word (`airline`, `dublin`).
* **Why AI is used here:**  
  AI understands company context, resolves abbreviations alongside registry data, and extracts clean, meaningful tokens for SAP `Search Term 1` (brand/acronym) and `Search Term 2` (city).

---

### 2. Address Enrichment and Formatting

Retrieves registered address information from an external registry (this demo uses **GLEIF**, though enterprises can use **D&B** or any preferred provider) and **puts messy or combined address strings into the exact, separate SAP MDG address fields** (`Street`, `House Number`, `Street Supplement`, `Postal Code`, `City`).

* **Example:**
  * **Input:** `Building 2, 1 Airside Business Park, Swords` *(or leaving address blank and entering `Name 1 = ESB`, `Country = IE`)*
  * **Output Written to SAP MDG Fields:**
    * **Street (`STREET`):** `Airside Business Park`
    * **House Number (`HOUSE_NR1`):** `1`
    * **Street Supplement (`STRSUPPL1`):** `Building 2`
    * **City (`CITY1`):** `Swords`
    * **Postal Code (`POST_COD1`):** `K67 NY94`

* **How it worked previously:**  
  When an upstream system, requester, or external registry provided a single combined address line, it was either pasted entirely into the SAP `Street` field (leaving `House Number` and `Street Supplement` blank, which breaks shipping carrier labels and electronic invoices) or a Data Steward had to manually cut and paste each part into separate boxes.
* **Can this be done using pure ABAP in production?**  
  **No—pure ABAP regular expressions (`REGEX`) cannot produce reliable results in production across different address formats.** In real-world addresses, numbers and building names appear in completely different positions depending on the country and writer:
  * `"Building 2, 1 Airside Business Park, Swords"` *(Building number `2` is first, House number `1` is in the middle)*
  * `"27 Fitzwilliam Street Lower"` *(House number `27` is at the beginning)*
  * `"Dietmar-Hopp-Allee 16, Gebaeude 3"` *(House number `16` is after the street, followed by building `3`)*
  A rigid ABAP rule cannot tell whether `"2"` in `"Building 2, 1 Airside Business Park"` is the house number or the building supplement.
* **Why AI is used here:**  
  AI reads the combined address string (from the user input and/or the external registry) like a human Data Steward and accurately separates `Building 2` into **Street Supplement**, `1` into **House Number**, and `Airside Business Park` into **Street**, while populating the verified **Postal Code** and **City** into their dedicated SAP fields.

---

### 3. Acronym-Based Duplicate Detection

Identifies when a new Change Request using an abbreviation refers to the same company as an existing Business Partner in SAP (`BUT000`) stored under its full legal name, and displays a duplicate warning including the existing BP number and match score.

* **Example:**
  * **Existing BP in SAP (`BUT000`):** `Dublin Airport Authority Public Limited Company` (`BP 0001000826`)
  * **New Change Request Input:** `DAA`
  * **Output Warning on Screen:**  
    `AI Duplicate Alert: 96% match with existing BP 0001000826 (Dublin Airport Authority Public Limited)`

* **How it worked previously:**  
  Standard SAP MDG duplicate checks rely on character/spelling similarity. Because the letters `D-A-A` have almost zero character overlap with `D-u-b-l-i-n A-i-r-p-o-r-t A-u-t-h-o-r-i-t-y...`, standard duplicate search misses the match unless someone previously remembered to type `DAA` into the existing record's search term.
* **Can this be done using pure ABAP in production?**  
  **Partially—ABAP can find the candidates, but cannot confirm the semantic match alone.** In our ABAP class (`BUILD_ACRONYM_PATTERN`), ABAP dynamically converts `'DAA'` into the SQL pattern `'D* A* A*'` to query `BUT000`. However, in a production `BUT000` table with 500,000+ Business Partners, `'D* A* A*'` may return several completely unrelated companies that happen to share the initials `D-A-A` (for example, *Dublin Airport Authority PLC*, *Delta Air Associates*, and *Direct Auto Agency*). Pure ABAP cannot tell which of those candidates is the true business match.
* **Why AI is used here:**  
  ABAP narrows down the candidate list from `BUT000` using prefix and acronym-initials SQL patterns, and AI evaluates the full company and location context to confirm whether the candidate represents the exact same organization before raising a duplicate alert.

---

## 🏗️ Solution Architecture

```text
┌─────────────────────────────────────────────────────────────────────────┐
│  SAP S/4HANA MDG (Business Partner Change Request UI)                   │
│  • Data Steward clicks "Check" on a Business Partner CR                 │
│  • BAdI: USMD_RULE_SERVICE_CROSS_ET (Class: ZCL_MDG_BP_BTP_AI_GUARDIAN) │
│  • Reads BP_CENTRL & AD_POSTAL + queries BUT000 duplicate candidates    │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    │ HTTP POST (JSON via ngrok)
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  n8n Workflow Orchestration                                             │
│  1. Webhook Node            -> Receives SAP MDG payload                 │
│  2. GLEIF Registry Node     -> Resolves acronyms & queries GLEIF API    │
│  3. Azure OpenAI LLM Chain  -> Standardizes name, splits combined       │
│                                address into SAP fields, checks BUT000   │
│  4. Format ABAP JSON Node   -> Maps structured JSON response            │
│  5. Respond to Webhook      -> Returns enriched JSON to SAP MDG         │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  SAP S/4HANA MDG UI Update                                              │
│  • Writes standardized Name, Search Terms, and split Address fields     │
│  • Displays standardization, address enrichment, and duplicate alerts   │
└─────────────────────────────────────────────────────────────────────────┘
```

| Component | Description |
| --- | --- |
| **SAP Module** | SAP S/4HANA Master Data Governance (SAP MDG) |
| **Master Data Object** | Business Partner (`BP` — Customer & Supplier) |
| **MDG Extension Point** | Cross-Entity Rule Service BAdI (`USMD_RULE_SERVICE_CROSS_ET`) |
| **ABAP Implementing Class** | `ZCL_MDG_BP_BTP_AI_GUARDIAN` (`IF_EX_USMD_RULE_SERVICE2`) |
| **Active SAP Table Checked** | `BUT000` (Business Partner General Data for duplicate detection) |
| **Workflow Engine** | **n8n** (Exposed to SAP via `ngrok`) |
| **External Address Registry** | GLEIF API (`api.gleif.org` — used as free public registry for demo; replaceable with D&B / CDQ) |
| **AI Model** | Azure OpenAI (`GPT-4o` / `GPT-4o-mini`) |

---

## 📋 Implementation Guide

Follow these phases in sequence to implement and test the solution:

### Phase 1: [ABAP BAdI & Class Implementation](docs/01-badi-class-implementation.md)

Build the SAP MDG backend connector:

* Create implementing class `ZCL_MDG_BP_BTP_AI_GUARDIAN`
* Implement method-by-method logic for reading cross-entity BP buffers (`BP_HEADER`, `BP_CENTRL`, `AD_POSTAL`)
* Query existing Business Partners from `BUT000` using dynamic acronym pattern matching (`BUILD_ACRONYM_PATTERN`)
* Write derived fields back to the SAP MDG screen and display validation messages
* Activate BAdI Enhancement Implementation `ZENH_MDG_BP_BTP_AI_GUARDIAN` in `SE19`

### Phase 2: [n8n Workflow Setup (Copy-Paste Ready)](docs/02-n8n-workflow-setup.md)

Configure the enrichment and AI workflow in **n8n**:

* Import the complete workflow JSON with one click (or copy-paste node by node)
* Connect the external GLEIF registry lookup
* Configure the Azure OpenAI prompt for name standardization, address field splitting, and duplicate detection
* Expose the webhook endpoint to SAP using `ngrok`

### Phase 3: [End-to-End Testing](docs/04-testing.md)

Validate the complete flow in SAP MDG:

* Standardize an abbreviated company name (`ESB` → `Electricity Supply Board`) and derive Search Terms (`ESB` / `DUBLIN`)
* Enrich and split the registered address (`Fitzwilliam Street Lower`, `27`, `D02 KT92`, `Dublin`) into separate SAP MDG fields
* Verify acronym duplicate detection against `BUT000`

---

## 📂 What's Inside

```text
sap-mdg-bp-ai-validation-enrichment/
│
├── docs/
│   ├── images/                                (Screenshots: SE19 BAdI, n8n workflow, MDG UI testing)
│   ├── 01-badi-class-implementation.md        (Phase 1: Complete method-by-method ABAP Class & BAdI guide)
│   ├── 02-n8n-workflow-setup.md               (Phase 2: Copy-paste n8n nodes, prompts, and workflow JSON)
│   └── 04-testing.md                          (Phase 3: End-to-end test scenario with screenshots)
│
├── n8n/
│   ├── mdg-bp-ai-guardian-workflow.json       (Full n8n workflow for 1-click import)
│   ├── node2-gleif-vies-lookup.js             (Node 2 JavaScript code)
│   ├── node3-azure-openai-prompt.txt          (Node 3 Azure OpenAI prompt)
│   └── node4-vies-verify-format-abap.js       (Node 4 JavaScript code)
│
└── README.md
```

---

## 🛠️ Prerequisites

**System Requirements:**

* SAP S/4HANA with SAP MDG for Business Partner configured
* ABAP development authorization (`SE24`, `SE19`, or Eclipse ADT)
* `n8n` instance with `ngrok` for webhook connectivity
* Azure OpenAI API key (or compatible LLM endpoint)

**Companion Guides (For basic ABAP class creation and MDG fundamentals):**

* [How to Create a Custom Object with Reuse Mode in SAP MDG](https://github.com/E2cyber/sap-mdg-custom-site-reuse-mode)
* [Custom Fiori App for SAP MDG Custom Object](https://github.com/E2cyber/sap-fiori-mdg-custom-site-app)

---

## 👤 Author

**Naveen Neelakandan**  
SAP MDG Consultant

---

## ⭐ Found This Helpful?

If this guide helped you explore how external registries and AI can enhance SAP MDG, please:

* ⭐ **Star this repository**
* 🔄 **Share with your network**
* 💬 **Leave feedback or questions in Issues**

---

**Happy Implementing! 🚀**
```
