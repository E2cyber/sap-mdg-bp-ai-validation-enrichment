# Phase 2: Cloud Workflow Setup in n8n

## Overview

The **n8n workflow** acts as the cloud validation and AI orchestration layer between SAP S/4HANA MDG and the external authoritative registries. When the ABAP BAdI (`ZCL_MDG_BP_BTP_AI_GUARDIAN`) sends a Business Partner payload on the **Check** action, this workflow executes four steps in under 2 seconds:

1. **Dynamic Acronym Resolution & Official Address Lookup:** Resolves short abbreviations against the SAP `BUT000` candidates and queries the official **G20 GLEIF Registry API** (`api.gleif.org`) for the registered legal name, street, house number, postal code, and city.
2. **Official Government VAT Verification:** Queries the official **European Commission VIES API** (`ec.europa.eu`) to verify whether the VAT number is legally active.
3. **Azure OpenAI Standardization & Duplicate Detection:** Standardizes the company name, generates SAP Search Terms (`BU_SORT1` / `BU_SORT2`), splits combined street and house numbers into separate SAP fields, and checks for semantic/acronym duplicates against the `BUT000` candidate list.
4. **Post-AI VIES Verification Guardrail & ABAP Response Formatting:** Ensures no unverified tax number is ever written to SAP and returns the structured JSON response back to the SAP MDG screen.

![n8n Workflow Canvas](images/phase2/n8n-workflow-canvas.png)

---

## 2.1 Option A: One-Click Workflow Import (Fastest Setup)

You can import the entire workflow into **n8n** in 10 seconds:

1. Open your **n8n** instance and click **Add Workflow** (blank canvas).
2. Copy the complete JSON from [`../n8n/mdg-bp-ai-guardian-workflow.json`](../n8n/mdg-bp-ai-guardian-workflow.json) (or from the collapsible block at the bottom of this page).
3. Click anywhere on the blank **n8n** canvas and press **Ctrl+V** (Paste).
4. Add an **Azure OpenAI Chat Model** sub-node, select your Azure OpenAI credentials and deployment (e.g., `gpt-4o` or `gpt-4o-mini`), and connect it to the **`Model*`** port of the **Basic LLM Chain** node.
5. Toggle the workflow **Active** in the top-right corner.

---

## 2.2 Option B: Step-by-Step Node Configuration

If you prefer to build or inspect the workflow node by node, follow the steps below.

---

### Node 1: Webhook

**Purpose:** Receives the incoming `POST` request from the SAP MDG BAdI (`ZCL_MDG_BP_BTP_AI_GUARDIAN`).

1. Click **+** on the canvas and search for **Webhook**
2. Configure the parameters:
   - **HTTP Method:** `POST`
   - **Path:** `api/v1/validate-bp`
   - **Respond:** `Using 'Respond to Webhook' Node`

---

### Node 2: EU VIES & GLEIF Lookup (Code Node)

**Purpose:** Dynamically resolves abbreviations against the incoming `BUT000` candidates, queries the official **G20 GLEIF API** (`api.gleif.org`) for the company's registered address, and queries the official **EU Commission VIES API** (`ec.europa.eu`) if the user entered a VAT number.

1. Click **+** after the Webhook node and select **Code**
2. Rename the node to: `EU VIES & GLEIF Lookup`
3. Set **Mode** to `Run Once for All Items` and **Language** to `JavaScript`
4. Paste this code:

```javascript
const body = $input.first().json.body || $input.first().json;
const existingBpsFromSap = Array.isArray(body.existing_bps) ? body.existing_bps : [];

// 1. Generic Dynamic Acronym Resolution using SAP BUT000 Candidates
// If user typed a short acronym (2-5 letters), check if any SAP BUT000 candidate's word initials match it dynamically
let rawInputName = (body.name_org1 || '').trim();
const tokens = rawInputName.split(/\s+/);
const firstWord = (tokens[0] || '').replace(/[^A-Za-z0-9]/g, '').toUpperCase();

let resolvedSearchName = rawInputName;
if (firstWord.length >= 2 && firstWord.length <= 5) {
  for (const bp of existingBpsFromSap) {
    const words = (bp.name || '').trim().split(/\s+/);
    const initials = words.map(w => w.replace(/[^A-Za-z0-9]/g, '')[0] || '').join('').toUpperCase();
    if (initials.startsWith(firstWord)) {
      resolvedSearchName = bp.name;
      break;
    }
  }
}

// 2. Dynamic Official G20 GLEIF Global Legal Entity Registry Lookup (LegalName + Fulltext fallback)
let gleifData = { found: false };
if (resolvedSearchName.length >= 2) {
  try {
    const countryFilter = body.country
      ? `&filter[entity.legalAddress.country]=${encodeURIComponent(body.country.trim().toUpperCase())}`
      : '';

    let gleifUrl = `https://api.gleif.org/api/v1/lei-records?filter[entity.legalName]=${encodeURIComponent(resolvedSearchName)}${countryFilter}&page[size]=3`;
    let gleifResp = await this.helpers.httpRequest({ method: 'GET', url: gleifUrl, json: true, timeout: 7000 });

    if (!gleifResp.data || gleifResp.data.length === 0) {
      gleifUrl = `https://api.gleif.org/api/v1/lei-records?filter[fulltext]=${encodeURIComponent(resolvedSearchName)}${countryFilter}&page[size]=3`;
      gleifResp = await this.helpers.httpRequest({ method: 'GET', url: gleifUrl, json: true, timeout: 7000 });
    }

    if (gleifResp.data && gleifResp.data.length > 0) {
      const rec = gleifResp.data[0];
      const entity = rec.attributes.entity;
      const addr = entity.legalAddress || {};
      gleifData = {
        found: true,
        lei: rec.id || '',
        legal_name: entity.legalName ? entity.legalName.name : '',
        street_line: (addr.addressLines && addr.addressLines[0]) ? addr.addressLines[0] : '',
        street_suppl: (addr.addressLines && addr.addressLines[1]) ? addr.addressLines[1] : '',
        city: addr.city || '',
        postal_code: addr.postalCode || '',
        country: addr.country || '',
        iso_region: addr.region || ''
      };
    }
  } catch (e) {
    gleifData = { found: false, error: e.message };
  }
}

// 3. If User Entered a Tax Number in MDG, Verify It Live with EU Commission VIES API
const userTax = (body.tax_number || body.tax_number_long || '').replace(/[^A-Za-z0-9]/g, '').toUpperCase();
let viesData = { checked: false };

if (userTax.length >= 4 && /^[A-Z]{2}/.test(userTax)) {
  const countryCode = userTax.substring(0, 2);
  const vatNumber = userTax.substring(2);
  try {
    const viesResp = await this.helpers.httpRequest({
      method: 'GET',
      url: `https://ec.europa.eu/taxation_customs/vies/rest-api/ms/${countryCode}/vat/${vatNumber}`,
      json: true,
      timeout: 7000
    });
    viesData = {
      checked: true,
      is_valid: Boolean(viesResp.isValid),
      country_code: countryCode,
      vat_number: `${countryCode}${vatNumber}`,
      tax_type: `${countryCode}0`,
      official_name: (viesResp.name && viesResp.name !== '---') ? viesResp.name.trim() : '',
      official_address: (viesResp.address || '').trim()
    };
  } catch (e) {
    viesData = { checked: false, error: e.message };
  }
}

return [{
  json: {
    mdg_input: body,
    resolved_query_name: resolvedSearchName,
    vies_data: viesData,
    gleif_data: gleifData,
    existing_bps: existingBpsFromSap
  }
}];
```

---

### Node 3: Basic LLM Chain (+ Azure OpenAI Chat Model)

**Purpose:** Evaluates the user's input alongside the verified GLEIF and VIES registry records, formats the company name and search terms, splits combined street and house number strings into dedicated SAP fields, and detects semantic or acronym duplicates against the `BUT000` list.

1. Click **+** after `EU VIES & GLEIF Lookup` and add **Basic LLM Chain**
2. Set **Prompt** to `Define below`, switch the **Expression** toggle ON, and paste this prompt:

```text
=You are an SAP S/4HANA MDG Business Partner AI Guardian.
Analyze the incoming SAP MDG Business Partner data against the Official EU VIES Government Tax Registry, Official GLEIF Legal Entity Registry, and Existing BPs in S/4HANA BUT000 (for semantic duplicate detection).
All output values MUST be in clean, standard English.

1. SAP MDG User Input:
{{ JSON.stringify($json.mdg_input) }}

2. Official EU VIES VAT Registry Result:
{{ JSON.stringify($json.vies_data) }}

3. Official GLEIF Legal Entity Registry Result:
{{ JSON.stringify($json.gleif_data) }}

4. Existing Business Partners in S/4HANA BUT000:
{{ JSON.stringify($json.existing_bps) }}

Perform all 4 checks dynamically (nothing hardcoded):

- CHECK 1 (Official Postal & Geo Verification):
  Use GLEIF/VIES and official postal data to verify or enrich the English Street Name (without house number), House Number (in its own field), Street Supplement 1 (building/park/floor if any), Postal Code, City, 2-letter ISO Country Code (e.g. IE, NL, DE, FR), and 2-char SAP T005S Region Code (e.g. for Germany: 08=Baden-Wuerttemberg, 09=Bavaria; for Ireland/Netherlands leave region empty "" if not applicable or use standard 2-char code).
  Set addr_status to:
  * "MISMATCH" if the user entered a postal_code that conflicts with the official postal code.
  * "ENRICHED" if postal_code, street, or city was blank/incomplete and you enriched it.
  * "VERIFIED" if the user's address already matches the official address.

- CHECK 2 (Tax ID vs Address Cross-Validation & Auto-Derivation):
  Based on vies_data:
  * If vies_data.checked is true and vies_data.is_valid is false -> vat_status = "INVALID"
  * If vies_data.checked is true and vies_data.is_valid is true:
    Check if mdg_input.country (if provided) differs from vies_data.country_code -> if different, set vat_status = "COUNTRY_MISMATCH", else "VALID".
    Set derived_tax_type dynamically to vies_data.country_code + "0" (for example "IE0" for IE, "NL0" for NL, "DE0" for DE, "FR0" for FR).
    Set derived_tax_num to vies_data.vat_number.
  * If vies_data.checked is false -> vat_status = "NOT_CHECKED".

- CHECK 3 (Azure OpenAI English Enrichment & Standardization):
  * derived_name_org1: Official standardized English legal company name (max 40 chars, e.g. "Electricity Supply Board", "Ryanair Designated Activity Company", "Dublin Airport Authority PLC").
  * derived_bu_sort1: Primary brand or acronym in UPPERCASE (max 20 chars, e.g. "ESB", "RYANAIR", "DAA", "KERRY", "UNILEVER").
  * derived_bu_sort2: Official City in English UPPERCASE (max 20 chars, e.g. "DUBLIN", "TRALEE", "ROTTERDAM").
  * Split street and building/house number cleanly into derived_street (max 60 chars), derived_house_num (max 10 chars), and derived_str_suppl1 (max 40 chars).

- CHECK 4 (Semantic & Acronym Duplicate Check):
  Compare the user's company (including acronyms like "ESB" vs "Electricity Supply Board", "DAA" vs "Dublin Airport Authority Public Limited", "RDAC" vs "Ryanair Designated Activity Company") against the Existing Business Partners in S/4HANA BUT000 list.
  If a semantic or acronym match >= 85% exists in existing_bps, set dup_status = "DUPLICATE_FOUND", dup_score (e.g. "96"), dup_bp_id (exact bp_id from existing_bps), and dup_bp_name (exact name from existing_bps). Otherwise set dup_status = "NONE".

Return ONLY raw valid JSON (no markdown backticks) matching this exact schema:
{
  "vat_status": "VALID|INVALID|COUNTRY_MISMATCH|NOT_CHECKED",
  "vat_number": "",
  "vat_country": "",
  "vat_official_name": "",
  "derived_tax_type": "",
  "derived_tax_num": "",
  "addr_status": "VERIFIED|ENRICHED|MISMATCH|NOT_CHECKED",
  "derived_street": "",
  "derived_house_num": "",
  "derived_str_suppl1": "",
  "derived_postal_code": "",
  "derived_city": "",
  "derived_country": "",
  "derived_region": "",
  "derived_name_org1": "",
  "derived_bu_sort1": "",
  "derived_bu_sort2": "",
  "dup_status": "DUPLICATE_FOUND|NONE",
  "dup_score": "",
  "dup_bp_id": "",
  "dup_bp_name": ""
}
```

3. Click **+** on the **`Model*`** port below `Basic LLM Chain`, select **Azure OpenAI Chat Model**, and configure your Azure OpenAI credentials.

---

### Node 4: Format ABAP JSON (Code Node)

**Purpose:** Strips any markdown formatting from the LLM output, verifies any candidate VAT number live against the official EU VIES API so unverified VAT numbers are never sent to SAP, and formats the exact JSON contract expected by `ZCL_MDG_BP_BTP_AI_GUARDIAN`.

1. Click **+** after `Basic LLM Chain` and select **Code**
2. Rename the node to: `Format ABAP JSON`
3. Paste this code:

```javascript
const rawText = $input.first().json.text || $input.first().json.output || JSON.stringify($input.first().json);
const cleaned = rawText.replace(/```json/gi, '').replace(/```/g, '').trim();
let parsed;
try {
  parsed = JSON.parse(cleaned);
} catch (e) {
  parsed = { vat_status: 'NOT_CHECKED', addr_status: 'NOT_CHECKED', dup_status: 'NONE' };
}

const lookupNode = $('EU VIES & GLEIF Lookup').first().json;
let vies = lookupNode.vies_data || { checked: false };
const mdgInput = lookupNode.mdg_input || {};

// If user did NOT type a VAT number in MDG, but AI proposed a candidate EU VAT number,
// verify the candidate VAT number LIVE against the Official EU Commission VIES API!
const aiCandidateTax = (parsed.derived_tax_num || parsed.vat_number || '').replace(/[^A-Za-z0-9]/g, '').toUpperCase();
if (!vies.checked && aiCandidateTax.length >= 4 && /^[A-Z]{2}/.test(aiCandidateTax)) {
  const countryCode = aiCandidateTax.substring(0, 2);
  const vatNumber = aiCandidateTax.substring(2);
  try {
    const viesResp = await this.helpers.httpRequest({
      method: 'GET',
      url: `https://ec.europa.eu/taxation_customs/vies/rest-api/ms/${countryCode}/vat/${vatNumber}`,
      json: true,
      timeout: 7000
    });
    vies = {
      checked: true,
      is_valid: Boolean(viesResp.isValid),
      country_code: countryCode,
      vat_number: `${countryCode}${vatNumber}`,
      tax_type: `${countryCode}0`,
      official_name: (viesResp.name && viesResp.name !== '---') ? viesResp.name.trim() : (parsed.derived_name_org1 || '')
    };
  } catch (e) {
    vies = { checked: false };
  }
}

// Guarantee 100% VIES-verified truth before sending to SAP MDG
if (vies.checked) {
  parsed.vat_number = vies.vat_number;
  parsed.vat_country = vies.country_code;
  parsed.vat_official_name = vies.official_name || parsed.derived_name_org1 || '';
  if (!vies.is_valid) {
    parsed.vat_status = 'INVALID';
    parsed.derived_tax_type = '';
    parsed.derived_tax_num = '';
  } else if (mdgInput.country && mdgInput.country.trim().toUpperCase() !== vies.country_code) {
    parsed.vat_status = 'COUNTRY_MISMATCH';
    parsed.derived_tax_type = '';
    parsed.derived_tax_num = '';
  } else {
    parsed.vat_status = 'VALID';
    parsed.derived_tax_type = vies.tax_type || `${vies.country_code}0`;
    parsed.derived_tax_num = vies.vat_number;
  }
} else {
  // Never write an unverified VAT number to SAP MDG
  parsed.vat_status = 'NOT_CHECKED';
  parsed.derived_tax_type = '';
  parsed.derived_tax_num = '';
}

return [{ json: parsed }];
```

---

### Node 5: Respond to Webhook

**Purpose:** Sends the final JSON object back to the SAP S/4HANA HTTP client (`CL_HTTP_CLIENT`).

1. Click **+** after `Format ABAP JSON` and select **Respond to Webhook**
2. Set **Respond With** to `First Incoming Item`

---

## 2.3 Expose Local n8n via ngrok (If Running n8n Locally)

If your **n8n** instance is running on your local machine (default port `5678`) and your SAP sandbox needs to reach it over HTTPS:

1. Start `ngrok` in your terminal:
   ```bash
   ngrok http 5678
   ```
2. Copy the `https://....ngrok-free.dev` forwarding URL.
3. Toggle your **n8n** workflow to **Active** (top-right switch) so the production webhook path `/webhook/api/v1/validate-bp` is live.
4. Update constant `gc_fallback_url` in class `ZCL_MDG_BP_BTP_AI_GUARDIAN` (or configure `SM59` destination `BTP_MDG_BP_AI`) with:
   ```text
   https://<your-ngrok-domain>.ngrok-free.dev/webhook/api/v1/validate-bp
   ```

---

## ✅ Phase 2 Checklist

- [ ] Workflow created or imported into **n8n**
- [ ] Node 1 (`Webhook`) configured for `POST api/v1/validate-bp`
- [ ] Node 2 (`EU VIES & GLEIF Lookup`) JavaScript added
- [ ] Node 3 (`Basic LLM Chain`) prompt and **Azure OpenAI Chat Model** credentials connected
- [ ] Node 4 (`Format ABAP JSON`) JavaScript added
- [ ] Node 5 (`Respond to Webhook`) connected
- [ ] Workflow toggled **Active** and reachable from SAP

---

## 📊 Workflow Nodes Summary

| Node | Type | Purpose |
| --- | --- | --- |
| **1. Webhook** | `n8n-nodes-base.webhook` | Receives `POST` JSON payload from SAP MDG BAdI |
| **2. EU VIES & GLEIF Lookup** | `n8n-nodes-base.code` | Queries G20 GLEIF (`api.gleif.org`) & EU VIES (`ec.europa.eu`) |
| **3. Basic LLM Chain** | `chainLlm` + `lmChatAzureOpenAi` | Standardizes SAP fields, splits addresses, checks `BUT000` duplicates |
| **4. Format ABAP JSON** | `n8n-nodes-base.code` | Post-AI VIES verification guardrail & ABAP JSON schema mapping |
| **5. Respond to Webhook** | `n8n-nodes-base.respondToWebhook` | Returns HTTP 200 JSON response to SAP MDG |

---

## 🔜 Next Step

Proceed to [Phase 3: SAP BTP Implementation Guide](03-sap-btp-setup.md) or jump directly to [Phase 4: End-to-End Testing & Demo Scenarios](04-testing.md).
