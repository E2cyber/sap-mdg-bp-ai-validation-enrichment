// Node 4: Format output for ABAP MDG Derivation
// Paste into n8n Code node.

const data = items[0].json;

const messages = [];

// Carry forward registry warnings
if (data.gleif?.warnings) messages.push(...data.gleif.warnings);
if (data.vies?.warnings) messages.push(...data.vies.warnings);

// Placeholder AI output (in real workflow, replaced by LLM node result)
const ai = data.ai || {
  duplicate: {
    isPotentialDuplicate: false,
    similarityScore: 0.1,
    matchedName: "",
    reason: ""
  },
  enrichment: {
    industry: "",
    legalForm: "",
    registryNumber: "",
    website: ""
  },
  messages: []
};

if (ai.messages) messages.push(...ai.messages);

// Build ABAP-friendly payload
const result = {
  requestId: data.requestId,
  ok: true,
  derived: {
    address: {
      street: data.gleif?.legalAddress?.addressLines?.[0] || data.address?.street || "",
      postalCode: data.gleif?.legalAddress?.postalCode || data.address?.postalCode || "",
      city: data.gleif?.legalAddress?.city || data.address?.city || "",
      country: data.country
    },
    vat: {
      normalized: data.vatNumber || "",
      valid: data.vies?.raw?.valid || false
    },
    enrichment: ai.enrichment,
    duplicate: ai.duplicate
  },
  messages
};

return [{ json: result }];
