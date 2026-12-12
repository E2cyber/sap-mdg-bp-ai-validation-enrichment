# Phase 2: Cloud Workflow Setup in n8n

## Overview

The **n8n workflow** acts as the cloud orchestration layer between SAP S/4HANA MDG, the external legal entity registry (**GLEIF**), and **Azure OpenAI**. When the ABAP BAdI (`ZCL_MDG_BP_BTP_AI_GUARDIAN`) sends a Business Partner payload on the **Check** action, this workflow executes three functions in under 2 seconds:

1. **Dynamic Acronym Resolution & Registry Lookup:** Resolves short abbreviations against the SAP `BUT000` candidate list and queries the official **G20 GLEIF Registry API** (`api.gleif.org`) for the registered legal name, street, house number, postal code, and city.
2. **Azure OpenAI Standardization, Address Splitting & Duplicate Detection:** Standardizes the company name, generates SAP Search Terms (`BU_SORT1` / `BU_SORT2`), splits combined street, house number, and building supplement strings into separate SAP fields, and checks for acronym/semantic duplicates against the `BUT000` candidate list.
3. **ABAP Response Formatting:** Parses the AI output into the structured JSON response expected by the SAP MDG BAdI.

![n8n Workflow Canvas](images/phase2/n8n-workflow-canvas.png)

---

## 2.1 Option A: One-Click Workflow Import (Fastest Setup)

You can import the entire workflow into **n8n** in 10 seconds:

1. Open your **n8n** instance and click **Add Workflow** (blank canvas).
2. Copy the complete JSON from [`../n8n/mdg-bp-ai-guardian-workflow.json`](../n8n/mdg-bp-ai-guardian-workflow.json).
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

### Node 2: GLEIF Registry Lookup (Code Node)

**Purpose:** Dynamically resolves abbreviations against the incoming `BUT000` candidates and queries the official **G20 GLEIF API** (`api.gleif.org`) for the company's registered legal name and address.

1. Click **+** after the Webhook node and select **Code**
2. Rename the node to: `GLEIF Registry Lookup`
3. Set **Mode** to `Run Once for All Items` and **Language** to `JavaScript`
4. Paste this code:

```javascript
const body = $input.first().json.body || $input.first().json;
const existingBpsFromSap = Array.isArray(body.existing_bps) ? body.existing_bps : [];

// 1. Generic Dynamic Acronym Resolution using SAP BUT000 Candidates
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

// 2. Dynamic Official G20 GLEIF Global Legal Entity Registry Lookup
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

return [{
  json: {
    mdg_input: body,
    resolved_query_name: resolvedSearchName,
    gleif_data: gleifData,
    existing_bps: existingBpsFromSap
  }
}];
```

---

### Node 3: Basic LLM Chain (+ Azure OpenAI Chat Model)

**Purpose:** Evaluates the user's input alongside the GLEIF registry record, standardizes the company name and search terms, splits combined street, house number, and building supplement strings into dedicated SAP fields, and detects semantic or acronym duplicates against the `BUT000` list.

1. Click **+** after `GLEIF Registry Lookup` and add **Basic LLM Chain**
2. Set **Prompt** to `Define below`, switch the **Expression** toggle ON, and paste this prompt:

```text
=You are an SAP S/4HANA MDG Business Partner AI Assistant.
Analyze the incoming SAP MDG Business Partner data against the External Legal Entity Registry (GLEIF) and Existing BPs in S/4HANA BUT000.
All output values MUST be in clean, standard English.

1. SAP MDG User Input:
{{ JSON.stringify($json.mdg_input) }}

2. External Registry (GLEIF) Result:
{{ JSON.stringify($json.gleif_data) }}

3. Existing Business Partners in S/4HANA BUT000:
{{ JSON.stringify($json.existing_bps) }}

Perform these 3 functions dynamically:

- FUNCTION 1 (Company Name & Search Term Standardization):
  * derived_name_org1: Official standardized English legal company name (max 40 chars, e.g. "Electricity Supply Board", "Ryanair Designated Activity Company", "Dublin Airport Authority PLC").
  * derived_bu_sort1: Primary brand or acronym in UPPERCASE (max 20 chars, e.g. "ESB", "RYANAIR", "DAA").
  * derived_bu_sort2: Official City in English UPPERCASE (max 20 chars, e.g. "DUBLIN", "SWORDS").

- FUNCTION 2 (Address Enrichment & Field Splitting):
  Use GLEIF registry data and/or the user's input to populate and cleanly split the address into separate SAP fields:
  * derived_street: Street name ONLY without house number or building supplement (max 60 chars, e.g. "Fitzwilliam Street Lower" or "Airside Business Park").
  * derived_house_num: House/building number ONLY (max 10 chars, e.g. "27" or "1").
  * derived_str_suppl1: Building/unit/floor supplement if present (max 40 chars, e.g. "Building 2", else "").
  * derived_postal_code: Postal code (e.g. "D02 KT92" or "K67 NY94").
  * derived_city: City name (e.g. "Dublin" or "Swords").
  * derived_country: 2-letter ISO Country Code (e.g. "IE").
  * derived_region: 2-char SAP region code if applicable, else "".
  * addr_status: Set to "ENRICHED" if fields were added/formatted, or "VERIFIED" if already complete.

- FUNCTION 3 (Acronym & Semantic Duplicate Check):
  Compare the company (including acronyms like "ESB" vs "Electricity Supply Board", "DAA" vs "Dublin Airport Authority Public Limited") against the Existing Business Partners in S/4HANA BUT000 list.
  If a match >= 85% exists in existing_bps, set dup_status = "DUPLICATE_FOUND", dup_score (e.g. "96"), dup_bp_id (exact bp_id from existing_bps), and dup_bp_name (exact name from existing_bps). Otherwise set dup_status = "NONE".

Return ONLY raw valid JSON (no markdown backticks) matching this exact schema:
{
  "addr_status": "VERIFIED|ENRICHED|NOT_CHECKED",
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

**Purpose:** Strips any markdown formatting from the LLM output and returns the structured JSON object expected by `ZCL_MDG_BP_BTP_AI_GUARDIAN`.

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
  parsed = { addr_status: 'NOT_CHECKED', dup_status: 'NONE' };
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
4. Update constant `gc_fallback_url` in class `ZCL_MDG_BP_BTP_AI_GUARDIAN` with:
   ```text
   https://<your-ngrok-domain>.ngrok-free.dev/webhook/api/v1/validate-bp
   ```

---

## ✅ Phase 2 Checklist

- [ ] Workflow created or imported into **n8n**
- [ ] Node 1 (`Webhook`) configured for `POST api/v1/validate-bp`
- [ ] Node 2 (`GLEIF Registry Lookup`) JavaScript added
- [ ] Node 3 (`Basic LLM Chain`) prompt and **Azure OpenAI Chat Model** credentials connected
- [ ] Node 4 (`Format ABAP JSON`) JavaScript added
- [ ] Node 5 (`Respond to Webhook`) connected
- [ ] Workflow toggled **Active** and reachable from SAP

---

## 📊 Workflow Nodes Summary

| Node | Type | Purpose |
| --- | --- | --- |
| **1. Webhook** | `n8n-nodes-base.webhook` | Receives `POST` JSON payload from SAP MDG BAdI |
| **2. GLEIF Registry Lookup** | `n8n-nodes-base.code` | Resolves acronyms & queries G20 GLEIF (`api.gleif.org`) |
| **3. Basic LLM Chain** | `chainLlm` + `lmChatAzureOpenAi` | Standardizes SAP fields, splits addresses, checks `BUT000` duplicates |
| **4. Format ABAP JSON** | `n8n-nodes-base.code` | Parses LLM output into the ABAP JSON response schema |
| **5. Respond to Webhook** | `n8n-nodes-base.respondToWebhook` | Returns HTTP 200 JSON response to SAP MDG |

---

## 🔜 Next Step

Proceed to [Phase 3: End-to-End Testing](04-testing.md)
