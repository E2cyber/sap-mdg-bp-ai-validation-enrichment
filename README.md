# AI-Assisted SAP MDG Business Partner Enrichment & Validation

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
* **Messy, combined address strings:** Upstream systems, supplier forms, or external registry lookups often provide the address as a single combined line (for example, `"Building 2, 1 Airside Business Park, Swords"`), whereas SAP MDG requires the **Street Name**, **House Number**, and **Postal Code/City** to be split into separate, dedicated fields.
* **Acronym-based duplicates in SAP (`BUT000`):** Standard SAP duplicate checks compare character spelling and often miss duplicates when an existing Business Partner is stored under its full legal name (`Dublin Airport Authority Public Limited Company`) and the new Change Request uses its acronym (`DAA`).
* **Cross-checking tax and registry consistency:** Verifying that the Tax/VAT number is active, matches the address country, and aligns with the company's registered details.

The goal of this project is to provide a practical blueprint showing how **SAP MDG can be enhanced** by combining **external registry data** (enterprises may use commercial providers like **Dun & Bradstreet (D&B)**, **CDQ**, or open registries like **GLEIF** used in this sandbox demo) with **AI-assisted standardization and duplicate detection** when clicking **Check** on a Change Request.

---

## 🎯 The Four Main Functions

When the Data Steward clicks **Check** on a Business Partner Change Request, the solution performs four main functions:

---

### 1. Company Name Standardization

Resolves abbreviations or informal names into the official registered company name and populates the relevant SAP MDG fields (`Name 1`, `Search Term 1`, and `Search Term 2`).

* **Example:**
  * **Input:** `ESB`
  * **Output:**
    * **Name 1:** `Electricity Supply Board`
    * **Search Term 1:** `ESB`
    * **Search Term 2:** `DUBLIN`

* **How it worked previously:**  
  Data Stewards had to manually look up what an abbreviation stood for, retype the full legal name into `Name 1`, and manually decide what keywords to put into `Search Term 1` and `Search Term 2`.
* **Can this be done using pure ABAP in production?**  
  **No, not reliably.** Pure ABAP can convert text to uppercase or replace fixed suffixes (like `LTD` $\rightarrow$ `Limited`), and it can check if an acronym matches initials in `BUT000` if the partner already exists in SAP. However, for a brand-new company or when a user types informal noise words (like `"ryanair airline dublin"`), ABAP cannot understand which word is the core brand name (`RYANAIR`) versus a generic industry or city word (`airline`, `dublin`).
* **Why AI is used here:**  
  AI understands company context, expands abbreviations alongside registry data, and extracts clean, meaningful tokens for SAP `Search Term 1` (brand/acronym) and `Search Term 2` (city).

---

### 2. Address Enrichment and Formatting

Splits messy or combined address strings into the exact, separate SAP MDG address fields (`Street`, `House Number`, `Street Supplement`, `Postal Code`, `City`), and optionally enriches missing address details from an external registry (this demo uses **GLEIF**, though enterprises can use **D&B** or any preferred provider).

* **Example:**
  * **Input:** `Building 2, 1 Airside Business Park, Swords`
  * **Output:**
    * **Street (`STREET`):** `Airside Business Park`
    * **House Number (`HOUSE_NR1`):** `1`
    * **Street Supplement (`STRSUPPL1`):** `Building 2`
    * **City (`CITY1`):** `Swords`
    * **Postal Code (`POST_COD1`):** `K67 NY94`

* **Important Business Note (Legal HQ vs. Billing / Branch Address):**  
  In real SAP processes, a Business Partner Change Request may be created for a **regional branch, warehouse (Ship-To), or billing office** whose address intentionally differs from the company's **Legal Headquarters** in the external registry. Therefore:
  * If the address fields are left blank, the system enriches them from the registry.
  * If an address is already maintained on the Change Request, AI splits the combined string into SAP's structured fields (`Street`, `House Number`, `Supplement`), and if the postal code/city differs from the registry's Legal HQ, it only raises a **non-blocking Warning (`W`)** for the Data Steward to review rather than blocking the request.
* **Can this field splitting be done using pure ABAP in production?**  
  **No—pure ABAP regular expressions (`REGEX`) cannot produce reliable results across varied address formats.** Numbers and building names appear in different positions depending on the country and writer (e.g., `"Building 2, 1 Airside Business Park"` vs. `"27 Fitzwilliam Street Lower"`).
* **Why AI is used here:**  
  AI accurately separates `Building 2` into **Street Supplement**, `1` into **House Number**, and `Airside Business Park` into **Street**.

---

### 3. Acronym-Based Duplicate Detection

Identifies when a new Change Request using an abbreviation refers to the same company as an existing Business Partner in SAP (`BUT000`) stored under its full legal name, and displays a duplicate warning including the existing BP number and match score.

* **Example:**
  * **Existing BP in SAP (`BUT000`):** `Dublin Airport Authority Public Limited Company` (`BP 0001000826`)
  * **New Change Request Input:** `DAA`
  * **Output Warning on Screen:**  
    `AI Duplicate Alert: 96% match with existing BP 0001000826 (Dublin Airport Authority Public Limited)`

* **How it worked previously:**  
  Standard SAP MDG duplicate checks rely on character/spelling similarity (`D-A-A` vs. `Dublin Airport Authority...`) and miss acronym matches unless `DAA` was manually maintained in the existing record's search term.
* **Can this be done using pure ABAP in production?**  
  **Partially.** ABAP dynamically converts `'DAA'` into the SQL pattern `'D* A* A*'` (`BUILD_ACRONYM_PATTERN`) to fetch candidate rows from `BUT000`. However, in a large production `BUT000` table, multiple unrelated companies may share the initials `D-A-A`.
* **Why AI is used here:**  
  ABAP narrows down the `BUT000` candidates, and AI evaluates the company and location context to confirm whether they represent the same organization.

---

### 4. EU VAT Number Validation (European Market — VIES)

In SAP MDG, Tax / VAT numbers are provided by the **Finance / Tax team** (or from the supplier's tax document) and should **never** be guessed or auto-generated. For this project, we focused on the **European market** and integrated the official **European Commission VIES** service to validate the entered VAT number when clicking **Check**:

1. **Checks whether the entered EU VAT number is active and valid in VIES** (and displays the official company name registered to that VAT number so the Data Steward/Finance team can verify it).
2. **Raises a soft warning (`W`) if the VAT country differs from the primary address country.**  
   *(In SAP, a Business Partner headquartered in one country—such as `IE`—may legitimately hold a foreign billing/plant VAT registration in another EU country—such as `NL0` or `DE0`. Therefore, this check is a non-blocking warning to alert the Steward in case of a typo, not a hard error.)*

* **How it worked previously:**  
  Standard SAP only checks the mathematical format/check-digit of the VAT number (`EU_TAX_NUMBER_CHECK`). To verify if the VAT number was actually active in the government registry, the Finance/Data Steward team had to manually open the EU VIES website in a browser or reach out to the relevant supplier/customer.
* **Is AI needed for this function, or can it be done in pure ABAP?**  
  **No AI is needed for VAT validation.** Calling the official VIES REST API to check `isValid = true/false` and comparing the VAT country prefix is **100% deterministic logic** and can be executed directly via ABAP or `n8n` HTTP request without an LLM.

---

## 🏗️ Solution Architecture

```text
┌─────────────────────────────────────────────────────────────────────────┐
│  SAP S/4HANA MDG (Business Partner Change Request UI)                   │
│  • Data Steward clicks "Check" on a Business Partner CR                 │
│  • BAdI: USMD_RULE_SERVICE_CROSS_ET (Class: ZCL_MDG_BP_BTP_AI_GUARDIAN) │
│  • Reads BP_CENTRL, AD_POSTAL, BP_TAXNUM + queries BUT000 candidates    │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    │ HTTP POST (JSON via ngrok)
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  n8n Workflow Orchestration                                             │
│  1. Webhook Node            -> Receives SAP MDG payload                 │
│  2. Registry & VIES Node    -> Queries external registry (GLEIF)        │
│                                and EU VIES VAT API (European market)    │
│  3. Azure OpenAI LLM Chain  -> Standardizes name, splits combined       │
│                                address into SAP fields, checks BUT000   │
│  4. Format ABAP JSON Node   -> Applies validation rules & maps response │
│  5. Respond to Webhook      -> Returns enriched JSON to SAP MDG         │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  SAP S/4HANA MDG UI Update                                              │
│  • Writes standardized Name, Search Terms, and split Address fields     │
│  • Displays VAT verification, address enrichment, and duplicate alerts  │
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
| **Tax Validation (EU Market)** | European Commission VIES API (`ec.europa.eu`) |
| **AI Model** | Azure OpenAI (`GPT-4o` / `GPT-4o-mini`) |

---

## 📋 Implementation Guide

Follow these phases in sequence to implement and test the solution:

### Phase 1: [ABAP BAdI & Class Implementation](docs/01-badi-class-implementation.md)

Build the SAP MDG backend connector:

* Create implementing class `ZCL_MDG_BP_BTP_AI_GUARDIAN`
* Implement method-by-method logic for reading cross-entity BP buffers (`BP_CENTRL`, `AD_POSTAL`, `BP_TAXNUM`)
* Query existing Business Partners from `BUT000` using dynamic acronym pattern matching (`BUILD_ACRONYM_PATTERN`)
* Write derived fields back to the SAP MDG screen and display validation messages
* Activate BAdI Enhancement Implementation `ZENH_MDG_BP_BTP_AI_GUARDIAN` in `SE19`

### Phase 2: [n8n Workflow Setup (Copy-Paste Ready)](docs/02-n8n-workflow-setup.md)

Configure the validation and AI workflow in **n8n**:

* Import the complete workflow JSON with one click (or copy-paste node by node)
* Connect the external registry lookup and EU VIES VAT API
* Configure the Azure OpenAI prompt for name standardization, address field splitting, and duplicate detection
* Expose the webhook endpoint to SAP using `ngrok`

### Phase 3: [End-to-End Testing](docs/04-testing.md)

Validate the complete flow in SAP MDG:

* Standardize an abbreviated company name (`ESB` → `Electricity Supply Board`) and derive Search Terms (`ESB` / `DUBLIN`)
* Enrich and split the registered address (`Fitzwilliam Street Lower`, `27`, `D02 KT92`, `Dublin`) into separate SAP MDG fields
* Validate the EU VAT number through VIES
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
