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

Even when data is entered by a Data Steward or received from upstream systems and external registries, several practical data quality challenges still require manual cleanup inside SAP MDG:

* **Abbreviated or unstandardized company names:** A request arrives with an abbreviation (such as `ESB` or `DAA`) instead of the full registered legal name, or lacks standardized SAP Search Terms.
* **Messy, combined address strings:** Upstream systems, supplier forms, or even external registry lookups often provide the address as a single combined line (for example, `"Building 2, 1 Airside Business Park, Swords"`), whereas SAP MDG requires the **Street Name**, **House Number**, and **Street Supplement (Building/Floor)** to be split into separate, dedicated fields.
* **Acronym-based duplicates in SAP (`BUT000`):** Standard SAP duplicate checks compare character spelling and often miss duplicates when an existing Business Partner is stored under its full legal name (`Dublin Airport Authority Public Limited Company`) and the new Change Request uses its acronym (`DAA`).
* **Cross-checking tax and registry consistency:** Verifying that the Tax/VAT number is active, matches the address country, and aligns with the company's registered details.

The goal of this project is to demonstrate how **SAP MDG can be enhanced** by combining **external registry data** (companies may use commercial providers like **Dun & Bradstreet (D&B)**, **CDQ**, or open registries like **GLEIF** used in this sandbox demo) with **AI-assisted standardization and duplicate detection** when clicking **Check** on a Change Request.

---

## 🎯 The Four Main Functions

### 1. Company Name Standardization

Attempts to resolve abbreviations or informal names into the official registered company name and populate the relevant SAP MDG fields (`Name 1`, `Search Term 1`, and `Search Term 2`).

* **Example:**
  * **Input:** `ESB`
  * **Output:**
    * **Name 1:** `Electricity Supply Board`
    * **Search Term 1:** `ESB`
    * **Search Term 2:** `DUBLIN`

---

### 2. Address Enrichment and Formatting

Retrieves registered address information from an external registry (this demo uses **GLEIF** as a free public registry, though enterprises can plug in **D&B** or any preferred provider) and **splits messy or combined address strings into the exact, separate SAP MDG address fields**.

* **Example:**
  * **Input:** `Building 2, 1 Airside Business Park, Swords`
  * **Output:**
    * **Street (`STREET`):** `Airside Business Park`
    * **House Number (`HOUSE_NR1`):** `1`
    * **Street Supplement (`STRSUPPL1`):** `Building 2`
    * **City (`CITY1`):** `Swords`
    * **Postal Code (`POST_COD1`):** `K67 NY94`

---

### 3. Acronym-Based Duplicate Detection

Identifies when a Change Request using an abbreviation refers to the same company as an existing Business Partner in SAP (`BUT000`) stored under its full legal name, and displays a duplicate warning with the existing BP number and match score.

* **Example:**
  * **Existing BP in SAP (`BUT000`):** `Dublin Airport Authority Public Limited Company` (`BP 0001000826`)
  * **New Change Request Input:** `DAA`
  * **Output Warning on Screen:**  
    `AI Duplicate Alert: 96% match with existing BP 0001000826 (Dublin Airport Authority Public Limited)`

---

### 4. Tax Number and Country Validation (European Market — VIES)

For this project, we focused on the **European market** and included the official **European Commission VIES** service. It checks:

* **Whether an EU VAT number is valid through VIES** *(deterministic API lookup—can be done directly in ABAP or n8n without AI)*.
* **Whether the VAT country and address country are consistent** *(deterministic rule check—can be done directly in ABAP or n8n without AI)*.
* **Whether the company information on the Change Request is consistent with the registry response** *(where AI assists by comparing abbreviated or differently formatted company/address text against the official VIES/registry record)*.

---

## 🤔 What Can Be Done in Pure ABAP vs. Where AI Actually Helps

We do **not** use AI to replace standard ABAP checks or to guess registry data. Below is a clear breakdown of what is handled deterministically by **ABAP / API lookups** versus where **AI (Azure OpenAI)** adds value:

| Function | Handled by ABAP / Deterministic API Lookup | Where AI (Azure OpenAI) Adds Value |
| --- | --- | --- |
| **1. Company Name Standardization** | Reads/writes MDG buffers (`BP_CENTRL`) and passes registry lookup parameters. | Resolves abbreviations in context (`ESB` → `Electricity Supply Board`) and extracts clean brand/location tokens for SAP `Search Term 1` and `Search Term 2`. |
| **2. Address Formatting & Field Splitting** | Fetches raw address data from the external registry (GLEIF / D&B) and writes to `AD_POSTAL`. | **Splitting combined address strings into separate SAP fields.** Rigid ABAP regular expressions struggle when house numbers, unit numbers, and building names appear in different orders across countries (e.g., `"Building 2, 1 Airside Business Park"` vs. `"27 Fitzwilliam Street Lower"`). AI reliably separates `Street`, `House Number`, and `Street Supplement`. |
| **3. Acronym Duplicate Detection** | ABAP dynamically converts `'DAA'` into SQL pattern `'D* A* A*'` (`BUILD_ACRONYM_PATTERN`) to query candidate rows from `BUT000`. | When multiple `BUT000` records share the same initials, AI evaluates the company name and location context to confirm whether they represent the same organization. |
| **4. Tax & Country Validation (EU VIES)** | **VIES validity lookup and `VAT Country == Address Country` check require zero AI** (pure deterministic check). | AI is only used to check semantic consistency between the user-entered company details and the official VIES registry name/address. |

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
