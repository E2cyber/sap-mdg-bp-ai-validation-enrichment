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
