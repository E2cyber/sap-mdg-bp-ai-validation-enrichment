# SAP S/4HANA MDG Business Partner AI Validation & Enrichment (`n8n` & `SAP BTP`)

An enterprise-grade **AI & Authoritative Regulatory Registry Validation, Enrichment, and Semantic/Acronym Duplicate Detection** solution for **SAP S/4HANA Master Data Governance — Business Partner (`BP` / Customer / Supplier)**.

When a requester or Data Steward clicks **Check** on a Business Partner Change Request (`ZBP1P1`, `ZSUF1P1`, `ZCUF1P1`), the cross-entity derivation BAdI **`USMD_RULE_SERVICE_CROSS_ET`** (`IF_EX_USMD_RULE_SERVICE2~DERIVE`) communicates with a cloud orchestration service (**n8n** or **SAP BTP**) to execute **4 automated governance checks** in under 2 seconds and write enriched fields directly onto the MDG UI.

> **Companion Repositories (Prerequisite ABAP & MDG Setup Guides):**
> For step-by-step instructions on creating ABAP classes in `SE24`/Eclipse ADT and configuring MDG custom objects/OData, see:
> * [sap-mdg-custom-site-reuse-mode](https://github.com/E2cyber/sap-mdg-custom-site-reuse-mode)
> * [sap-fiori-mdg-custom-site-app](https://github.com/E2cyber/sap-fiori-mdg-custom-site-app)

---

## 🎯 Core Capabilities (The 4 Governance Pillars)

1. **📍 Official Postal & Address Verification (G20 GLEIF Registry API)**
   * Queries the authoritative **[Global Legal Entity Identifier Foundation (GLEIF) API](https://api.gleif.org/api/v1/lei-records)** (`api.gleif.org`) dynamically in real time.
   * Verifies or auto-derives the official registered **Street (`STREET`)**, **House Number (`HOUSE_NR1`)**, **Street Supplement (`STRSUPPL1`)**, **Postal Code (`POST_COD1`)**, **City (`CITY1`)**, **Country (`REF_POSTA`)**, and **SAP Region (`RFE_POST`)** directly into MDG entity `AD_POSTAL`.
   * Flags an MDG Warning (`005`) if the user-entered Postal Code conflicts with the official registry.

2. **🧾 Live EU VAT Verification & Cross-Validation**
   * Verifies VAT numbers against the official **EU VIES Registry**.
   * Ensures `STCD1` matches `COUNTRY` + VAT format and persists a normalized VAT into BP tax numbers.
   * Flags mismatches across entity `BP_CENTRL` and `BP_TAXNUM`.

3. **🧠 AI-based Semantic Duplicate Detection (Acronym & Name Similarity)**
   * Uses LLM semantic similarity on **BP Names** with acronym expansion.
   * Detects duplicates like: `“BMW” ≈ “Bayerische Motoren Werke AG”`.
   * Flags potential duplicates as an MDG Error (`003`) if similarity exceeds threshold.

4. **🧩 Smart Enrichment (Industry, Legal Form, Registry Number, Website)**
   * Enriches missing governance attributes from authoritative data.
   * Auto-fills enriched fields into MDG entity structures.

---

## ✅ Runtime Flow (MDG ➜ Cloud ➜ MDG)

1. User clicks **Check** in MDG UI.
2. ABAP Derivation BAdI calls **n8n** workflow (or SAP BTP service).
3. Cloud performs 4 checks:
   * GLEIF postal validation
   * VIES VAT validation
   * AI duplicate semantic matching
   * enrichment
4. Results are returned and written into MDG UI fields.

---

## 📦 Repository Structure

```text
.
├─ n8n/
│  ├─ mdg-bp-ai-guardian-workflow.json
│  ├─ node2-gleif-vies-lookup.js
│  ├─ node3-azure-openai-prompt.txt
│  └─ node4-vies-verify-format-abap.js
├─ btp/
│  ├─ manifest.yml
│  └─ requirements.txt
└─ src/
   └─ abap/
      └─ zenh_mdg_bp_btp_ai_guardian.enho.json
```

---

## 🚀 Quick Start

### Option A — n8n (Recommended)
1. Import `n8n/mdg-bp-ai-guardian-workflow.json` into your n8n instance.
2. Configure credentials:
   * SAP MDG endpoint / destination
   * Azure OpenAI (or OpenAI compatible)
   * Optional: corporate proxy
3. Deploy workflow and set the webhook URL in ABAP BAdI configuration.

### Option B — SAP BTP
1. Deploy the `btp/` artifacts to Cloud Foundry.
2. Bind a destination to your MDG system.
3. Point ABAP callout to your BTP endpoint.

---

## 🔐 Security & Compliance

* Data minimization: only required BP fields are shared.
* TLS enforced.
* API responses are audited.

---

## 📄 License

MIT (or your preferred license)
