# AI-Powered Business Partner Validation & Enrichment in SAP MDG

![SAP MDG](https://img.shields.io/badge/SAP-MDG-0FAAFF?style=flat-square&logo=sap)
![ABAP](https://img.shields.io/badge/ABAP-00599C?style=flat-square)
![Azure OpenAI](https://img.shields.io/badge/Azure_OpenAI-0078D4?style=flat-square&logo=microsoftazure)
![n8n](https://img.shields.io/badge/Workflow-n8n_%7C_SAP_BTP-EA4B71?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

> **A step-by-step guide to automating Business Partner (Customer & Supplier) address verification, tax number validation, data standardization, and duplicate detection in SAP MDG by combining Official Government Registries with AI.**

---

## 📖 Introduction: What Problem Are We Solving?

In every company using SAP, onboarding a new **Customer** or **Supplier (Vendor)** is a daily task. However, the business user requesting the record—such as a buyer, store manager, or sales representative—rarely enters clean, complete legal data:

* **They use everyday abbreviations instead of legal names:** A user in Ireland types **"ESB"** instead of **"Electricity Supply Board"**, or **"DAA"** instead of **"Dublin Airport Authority Public Limited Company"**.
* **They paste messy, combined addresses into a single box:** Instead of separating the street, house number, and building name into SAP's dedicated fields, they type `"Unit 4, 1 Airside Business Park, Swords"` all into the `Street` field and leave `House Number` and `Postal Code` blank.
* **They enter wrong postal codes or mismatched tax numbers:** They type a Dublin postal code for a company located in another city, or enter an Irish VAT number (`IE...`) for a vendor whose address is in the Netherlands (`NL`).
* **They create hidden duplicate vendors:** Because the existing vendor in SAP is saved under its full legal name (`"Electricity Supply Board"`), standard SAP spelling search does not realize that a new request for `"ESB"` is the exact same company.

As a result, a **Master Data Steward** has to spend 15 to 30 minutes on every single request manually searching the internet, checking government tax portals, splitting address fields by hand, and hunting for duplicates before approving the record.

---

## 🤔 How Is This Different from a Traditional Dun & Bradstreet (D&B) Lookup? (And Why Do We Need AI?)

A common question is: *"Can't we just connect a traditional lookup service like Dun & Bradstreet (D&B) or a standard postal API to copy values into SAP MDG? Why is AI needed?"*

Traditional lookup APIs (like D&B) are **strict database searches**. They work well when the user already knows the exact D-U-N-S number or types the exact legal name and clean address. **However, traditional lookup APIs fail in four everyday situations where human intelligence (AI) is required:**

### 1. Users Type Abbreviations & Nicknames, Not Legal Names
* **Familiar Example:** A buyer wants to onboard the national power utility and types **`"ESB"`** (or **`"esb power dublin"`**) in the Name field.
* **What happens in a normal D&B / Registry Lookup:** A standard API searches literally for the letters `"ESB"`, fails to match the full legal name, or returns dozens of unrelated companies.
* **Why AI is needed:** AI understands context and abbreviations. It recognizes that `"ESB"` in Ireland (`IE`) is the acronym for **`Electricity Supply Board`**, resolves the official legal name, and then pulls the verified legal address from the official registry.

### 2. Raw Addresses Don't Fit SAP's Strict Field Structure
* **Familiar Example:** A user (or even an external registry lookup) provides a single combined address line:
  > **`"Building 2, 1 Airside Business Park, Swords"`** or **`"27 Fitzwilliam Street Lower"`**
* **What happens in a normal D&B / API derivation:** It copies that entire raw string straight into SAP's `Street` field and leaves SAP's **`House Number`** and **`Street Supplement`** fields blank! Later, shipping carrier labels (DHL/FedEx) and tax invoices fail because SAP requires the Street Name, House Number, and Building/Floor in three separate fields.
* **Why AI is needed:** AI reads the messy address just like an experienced Data Steward and splits it cleanly into SAP's exact fields:
  * **Street:** `Airside Business Park`
  * **House Number:** `1`
  * **Street Supplement:** `Building 2`

### 3. Catching "Same Meaning, Different Spelling" Duplicates in SAP
* **Familiar Example:** Your SAP system already has a vendor created two years ago named **`"Dublin Airport Authority Public Limited Company"`**. Today, a user creates a new request and types **`"DAA"`** (or **`"Dublin Airport"`**).
* **What happens in standard SAP / Lookup search:** Standard duplicate checks compare characters (`D-A-A` vs. `D-u-b-l-i-n...`). Because the letters don't match, SAP reports *"No duplicate found"* and allows a duplicate vendor to be created.
* **Why AI is needed:** Our solution dynamically extracts acronym patterns from your SAP table (`BUT000`) and uses AI to compare business meaning—immediately warning the user:
  > *"⚠️ AI Duplicate Alert: 96% match with existing BP 0001000826 (Dublin Airport Authority Public Limited)"*

### 4. Smart SAP Search Term Generation & Cross-Field Validation
* **Familiar Example:** When a company name is **`"Ryanair Designated Activity Company"`**, how should buyers search for it in SAP? By **`"RYANAIR"`** and **`"DUBLIN"`**!
* **Why AI is needed:** Instead of blindly copying the first 10 letters of a company name into SAP's Search Term fields, AI extracts the **primary brand/acronym** (`RYANAIR` or `ESB`) into **Search Term 1** and the **standardized city** (`DUBLIN`) into **Search Term 2**, while cross-checking that the **VAT Country**, **Address Country**, and **Postal Code** all agree with each other.

---

### ⚖️ Summary: Traditional D&B Lookup vs. Official Registries + AI

| Everyday Scenario | Traditional D&B / Standard API Lookup | This Solution (Official Registries + AI) |
| --- | --- | --- |
| **Cost & Licensing** | Expensive commercial per-record subscription | **100% Free** official government/regulatory APIs (G20 GLEIF + EU VIES) |
| **User types an acronym (`"ESB"` or `"DAA"`)** | Fails to match or returns noisy results | Resolves acronym $\rightarrow$ official legal name **`Electricity Supply Board`** |
| **Combined address (`"27 Fitzwilliam St Lower, Floor 2"`)** | Dumps whole string into `Street`; leaves `House No` blank | Splits cleanly into `Street`, `House No` (`27`), and `Supplement` (`Floor 2`) |
| **Existing SAP BP has legal name, user types acronym** | Misses duplicate completely (0% character match) | Catches acronym duplicate in `BUT000` (e.g., `"ESB"` = `"Electricity Supply Board"`) |
| **SAP Search Terms (`Search Term 1 / 2`)** | Left blank or truncated mechanically | Auto-generates meaningful brand acronym (`ESB`) + city (`DUBLIN`) |
| **Source of Truth for Postal Code & VAT** | Commercial database | **100% Official Regulatory Truth** (GLEIF & EU Commission VIES — zero AI guessing!) |

> **Important Design Principle — Why AI Never "Makes Up" an Address or Tax Status:**  
> We do **not** ask AI to guess postal codes or VAT numbers from memory. First, the workflow queries **official government/regulatory APIs** (**G20 GLEIF** for registered company addresses and **European Commission VIES** for live VAT validity). Then, **AI** is used only to interpret messy user input, format the verified registry data into SAP's strict field structure, and detect semantic duplicates.

---

## 💼 Business Scenario

**Challenge:** Business users submit Customer and Supplier requests in SAP MDG with incomplete addresses, unverified VAT/tax numbers, non-standard company names, and abbreviations that bypass standard duplicate checks. This leads to shipment failures, rejected tax invoices, duplicate vendors, and slow approval cycles.

**Solution:** Implement an automated validation and enrichment service triggered when the user clicks **Check** in SAP MDG that performs four checks in under 2 seconds:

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

* Expand abbreviated company name (`ESB` → `Electricity Supply Board`) and derive Search Terms (`ESB` / `DUBLIN`)
* Auto-fill registered Street, House Number, Postal Code, and City from the official G20 GLEIF registry
* Validate European VAT number (`IE8Y52604J`) live via the EU Commission VIES API
* Detect acronym-based duplicate against existing Business Partner `0001000825` in `BUT000`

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

* Why combining **Official Regulatory APIs** with **AI** outperforms traditional D&B/keyword lookups
* How to read and write multiple entities simultaneously in SAP MDG Business Partner using `USMD_RULE_SERVICE_CROSS_ET`
* How to automatically derive and populate fields on the SAP MDG UI (`BP_CENTRL`, `AD_POSTAL`, `AD_NAME_O`, `BP_TAXNUM`)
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

---
