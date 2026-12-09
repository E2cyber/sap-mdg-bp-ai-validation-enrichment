# AI-Powered Business Partner Validation & Enrichment in SAP MDG

![SAP MDG](https://img.shields.io/badge/SAP-MDG-0FAAFF?style=flat-square&logo=sap)
![ABAP](https://img.shields.io/badge/ABAP-00599C?style=flat-square)
![Azure OpenAI](https://img.shields.io/badge/Azure_OpenAI-0078D4?style=flat-square&logo=microsoftazure)
![n8n](https://img.shields.io/badge/Workflow-n8n_%7C_SAP_BTP-EA4B71?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

> **A step-by-step guide to automating Business Partner (Customer & Supplier) address verification, tax number validation, data standardization, and duplicate detection in SAP MDG using Official Government Registries and AI.**

---

## 📖 Introduction

In every company using SAP, onboarding a new **Customer** or **Supplier (Vendor)** is a daily activity. However, the person requesting a new Business Partner—such as a buyer or sales representative—often enters incomplete, messy, or inaccurate information into the system:

* They type short abbreviations or lowercase nicknames instead of the official legal company name (for example, typing **"ESB"** instead of **"Electricity Supply Board"**).
* They leave out the postal code, put the house number and building name inside the street field, or type the wrong city/postal code combination.
* They enter a Tax / VAT number that is expired, invalid, or belongs to a completely different country than the company's address.
* They accidentally create a duplicate Customer or Vendor that already exists in SAP under its full legal name because standard SAP search cannot tell that **"ESB"** and **"Electricity Supply Board"** are the same organization.

Normally, a **Master Data Steward** has to spend 15 to 30 minutes per request manually looking up company addresses on the internet, checking government tax portals, fixing typos, and searching for duplicates before approving the record.

In this project, we automate that entire review directly inside **SAP Master Data Governance (SAP MDG)**. The moment a user enters basic information and clicks **Check**, the system connects to **official government/regulatory registries** and **AI** to verify the tax number, auto-fill the official registered street address and postal code, standardize the company name and search terms, and alert the user if a duplicate already exists in SAP.

### 🎯 Why This Approach?

This approach allows organizations to:

* ✅ **Eliminate Manual Data Lookups:** Automatically fill missing street names, house numbers, postal codes, and cities from official registries instead of manual internet searches.
* ✅ **Prevent Bad Data at the Front Door:** Catch invalid VAT/tax numbers and mismatched postal codes *before* the Change Request is even submitted for approval.
* ✅ **Combine Official Truth with AI Intelligence:** Use official regulatory registries for 100% factual address and tax data (zero AI guessing), while using AI to format fields to SAP standards and detect acronym duplicates.
* ✅ **Stop Hidden Acronym Duplicates:** Catch duplicates that standard character-based search misses (such as matching **"ESB"** to **"Electricity Supply Board"** or **"DAA"** to **"Dublin Airport Authority"**).
* ✅ **Keep Standard SAP MDG Screens:** Works directly inside the standard SAP MDG Business Partner screen when clicking **Check**—no separate portal or extra screens required for users.

---

## 💼 Business Scenario

**Challenge:** Business users submit Customer and Supplier requests in SAP MDG with incomplete addresses, unverified VAT/tax numbers, non-standard company names, and abbreviations that bypass standard duplicate checks. This leads to shipment failures, rejected tax invoices, duplicate vendors, and slow approval cycles.

**Solution:** Implement an automated validation and enrichment service triggered on the SAP MDG **Check** action that performs four checks in under 2 seconds:

1. **Official Address Verification & Auto-Fill:** Fetches and verifies the company's registered street, house number, postal code, and city from the official **G20 Global Legal Entity Identifier (GLEIF)** registry.
2. **Official Government VAT Validation:** Checks whether the European VAT number is active in the **European Commission VIES** government database and confirms that the tax country matches the address country.
3. **AI Data Standardization:** Uses **Azure OpenAI** to format the legal company name, generate clean SAP Search Terms, and split combined street/building strings into proper SAP address fields.
4. **Smart Acronym & Semantic Duplicate Check:** Compares the incoming request against existing Business Partners in SAP (`BUT000`) to catch both name variations and acronym matches.

**Outcome:** Clean, verified, and standardized Customer and Supplier master data on the very first click, reducing Data Steward review time from 20 minutes to seconds.

---

## 🏗️ Solution Architecture

| Component | Description |
| --- | --- |
| **SAP Module** | SAP S/4HANA Master Data Governance (SAP MDG) |
| **Master Data Object** | Business Partner (`BP` — Customer & Supplier) |
| **MDG Extension Point** | Cross-Entity Rule Service BAdI (`USMD_RULE_SERVICE_CROSS_ET`) |
| **ABAP Implementing Class** | `ZCL_MDG_BP_BTP_AI_GUARDIAN` (`IF_EX_USMD_RULE_SERVICE2`) |
| **Active SAP Table Checked** | `BUT000` (Business Partner General Data for duplicate detection) |
| **Cloud Orchestration Layer** | **n8n** (Ready to use) / **SAP BTP** (Cloud Foundry microservice) |
| **Official Address Authority** | G20 GLEIF Regulatory Registry API (`api.gleif.org`) |
| **Official Tax Authority** | European Commission VIES VAT API (`ec.europa.eu`) |
| **AI Model** | Azure OpenAI (`GPT-4o` / `GPT-4o-mini`) |

---

## 📋 Implementation Guide

Follow these phases in sequence to implement and test the solution in your own system:

### Phase 1: [ABAP BAdI & Class Implementation](docs/01-badi-class-implementation.md)

Build the SAP MDG backend connector:

* Create implementing class `ZCL_MDG_BP_BTP_AI_GUARDIAN`
* Implement interface `IF_EX_USMD_RULE_SERVICE2~DERIVE`
* Read cross-entity Business Partner data (General Data, Address, Tax Numbers)
* Query existing Business Partners from `BUT000` (including dynamic acronym pattern matching)
* Write enriched fields back to the SAP MDG screen and display validation messages
* Configure BAdI Enhancement Implementation `ZENH_MDG_BP_BTP_AI_GUARDIAN` in `SE19`

### Phase 2: [Cloud Workflow Setup in n8n (Copy-Paste Ready)](docs/02-n8n-workflow-setup.md)

Configure the validation and AI orchestration workflow in **n8n**:

* Import the complete workflow JSON with one click (or copy-paste node by node)
* Connect the Official GLEIF Address Registry and EU VIES VAT APIs (100% free, no API keys required)
* Configure the Azure OpenAI prompt for SAP field standardization and duplicate detection
* Expose the webhook endpoint to SAP using `ngrok`

### Phase 3: [SAP BTP Implementation Guide](docs/03-sap-btp-setup.md)

Deploy the orchestration service on **SAP Business Technology Platform (SAP BTP)**:

* > **Note on SAP BTP:** At the time of building this project, the **SAP BTP Trial** environment was experiencing a platform outage. The SAP BTP folder (`btp/`) is maintained in this repository, and the full step-by-step SAP BTP deployment guide with screenshots will be updated in this section as soon as the trial service is back online.

### Phase 4: [End-to-End Testing & Demo Scenarios](docs/04-testing.md)

Validate all 4 governance capabilities in SAP MDG:

* **Scenario 1:** Acronym expansion, address auto-fill, and duplicate detection (`ESB` → `Electricity Supply Board`)
* **Scenario 2:** Messy street/house number splitting and live EU VAT verification (`Ryanair`)
* **Scenario 3:** Tax country vs. address country mismatch warning
* **Scenario 4:** Invalid VAT number and wrong postal code mismatch detection (`Kerry Group`)

---

## 📂 What's Inside

```text
sap-mdg-bp-ai-validation-enrichment/
│
├── docs/
│   ├── images/                                (Screenshots: MDG UI before/after, n8n workflow, test cases)
│   ├── 01-badi-class-implementation.md        (Phase 1: Complete ABAP Class & BAdI code guide)
│   ├── 02-n8n-workflow-setup.md               (Phase 2: Copy-paste n8n nodes, prompts, and workflow JSON)
│   ├── 03-sap-btp-setup.md                    (Phase 3: SAP BTP setup status & architecture)
│   └── 04-testing.md                          (Phase 4: Step-by-step test scenarios with screenshots)
│
├── n8n/
│   ├── mdg-bp-ai-guardian-workflow.json       (Full n8n workflow for 1-click import)
│   ├── node2-gleif-vies-lookup.js             (Node 2 JavaScript code)
│   ├── node3-azure-openai-prompt.txt          (Node 3 Azure OpenAI prompt)
│   └── node4-vies-verify-format-abap.js       (Node 4 JavaScript code)
│
├── btp/
│   └── README.md                              (SAP BTP microservice files - pending trial outage resolution)
│
└── README.md
```

---

## 🎓 What You'll Learn

By following this guide, you'll understand:

* How to read and write multiple entities simultaneously in SAP MDG Business Partner using `USMD_RULE_SERVICE_CROSS_ET`
* How to automatically derive and populate fields on the SAP MDG UI (`BP_CENTRL`, `AD_POSTAL`, `AD_NAME_O`, `BP_TAXNUM`)
* How to prevent Grounding/AI hallucinations in Master Data by combining **Official Government APIs** with **LLMs**
* How to catch acronym-based duplicates in `BUT000` that standard SAP duplicate checks miss
* How to connect SAP S/4HANA MDG to external cloud workflows (`n8n` / `SAP BTP`) via REST/JSON

---

## 🛠️ Prerequisites

**System Requirements:**

* SAP S/4HANA with SAP MDG for Business Partner configured
* ABAP development authorization (`SE24`, `SE19`, or Eclipse ADT)
* `n8n` instance (local or cloud) with `ngrok` for webhook connectivity (or SAP BTP account)
* Azure OpenAI API key (or compatible LLM endpoint)

**Companion Guides (If you are new to creating ABAP classes or MDG objects):**

* [How to Create a Custom Object with Reuse Mode in SAP MDG](https://github.com/E2cyber/sap-mdg-custom-site-reuse-mode)
* [Custom Fiori App for SAP MDG Custom Object](https://github.com/E2cyber/sap-fiori-mdg-custom-site-app)

---

## 💡 When to Use This Pattern

This implementation pattern is ideal when:

* Your Data Stewards spend too much time manually verifying Customer/Vendor addresses and tax numbers
* Business users frequently enter abbreviations, acronyms, or incomplete address data in MDG requests
* You want real-time validation against external government registries (GLEIF, EU VIES) inside standard MDG screens
* You want to enrich master data using AI while guaranteeing 100% factual accuracy from authoritative sources

---

## 👤 Author

**Naveen Neelakandan**  
SAP MDG Consultant

---

## 🤝 How to Use This Repository

1. **Read the overview** (this README)
2. **Follow the phases** in sequence (`docs/` folder)
3. **Copy and paste** the ABAP class code and `n8n` workflow into your sandbox
4. **Run the test scenarios** in `docs/04-testing.md`
5. **Share your feedback** via issues or pull requests

---

## ⭐ Found This Helpful?

If this guide helped you understand how to integrate AI and official registries with SAP MDG, please:

* ⭐ **Star this repository**
* 🔄 **Share with your network**
* 💬 **Leave feedback or questions in Issues**

---

**Happy Implementing! 🚀**
```
