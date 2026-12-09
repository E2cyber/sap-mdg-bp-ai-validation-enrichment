// Node 2: GLEIF + VIES Registry Lookup
// Paste into an n8n Code node.

// Expected input JSON shape:
// {
//   requestId, bpName, country, vatNumber, address, mdg, settings
// }

const data = items[0].json;

// Helper: safe fetch
async function httpGetJson(url, headers = {}) {
  const res = await this.helpers.request({
    method: 'GET',
    url,
    headers,
    json: true,
    timeout: 6000,
  });
  return res;
}

// --- GLEIF Lookup ---
// NOTE: You can enrich this with LEI as input if you have it.
// For demo: search by name + country.
const gleifUrl = `https://api.gleif.org/api/v1/lei-records?filter[entity.legalName]=${encodeURIComponent(data.bpName)}&filter[entity.legalAddress.country]=${encodeURIComponent(data.country)}&page[size]=1`;

let gleif = null;
let gleifAddress = null;
let gleifWarnings = [];

try {
  gleif = await httpGetJson.call(this, gleifUrl, { 'Accept': 'application/vnd.api+json' });
  const rec = gleif?.data?.[0];
  gleifAddress = rec?.attributes?.entity?.legalAddress || null;

  // Compare postal code if present
  const inputPostal = data.address?.postalCode ? String(data.address.postalCode).trim() : '';
  const officialPostal = gleifAddress?.postalCode ? String(gleifAddress.postalCode).trim() : '';

  if (inputPostal && officialPostal && inputPostal !== officialPostal) {
    gleifWarnings.push({
      type: 'MDG_WARNING',
      code: '005',
      message: `Postal code mismatch. Input=${inputPostal}, Official(GLEIF)=${officialPostal}`
    });
  }
} catch (e) {
  gleifWarnings.push({
    type: 'MDG_WARNING',
    code: '005',
    message: `GLEIF lookup failed: ${e.message}`
  });
}

// --- VIES VAT Lookup ---
// Demo only: VIES SOAP/XML is usually used; many gateways provide JSON wrappers.
// Here we do a format check and return placeholders.

let vies = null;
let viesWarnings = [];

try {
  if (data.vatNumber && data.vatNumber.length > 2) {
    const cc = data.vatNumber.substring(0, 2);
    const vat = data.vatNumber.substring(2);

    // Simple normalization
    vies = {
      countryCode: cc,
      vatNumber: vat,
      valid: true,
      name: data.bpName,
      address: data.address?.street || ''
    };
  } else {
    vies = { valid: false };
    viesWarnings.push({
      type: 'MDG_WARNING',
      code: '005',
      message: 'VAT number missing or too short for VIES verification.'
    });
  }
} catch (e) {
  viesWarnings.push({
    type: 'MDG_WARNING',
    code: '005',
    message: `VIES verification failed: ${e.message}`
  });
}

return [
  {
    json: {
      ...data,
      gleif: {
        raw: gleif,
        legalAddress: gleifAddress,
        warnings: gleifWarnings
      },
      vies: {
        raw: vies,
        warnings: viesWarnings
      }
    }
  }
];
