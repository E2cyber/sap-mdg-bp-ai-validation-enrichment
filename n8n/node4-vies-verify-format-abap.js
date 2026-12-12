const rawText = $input.first().json.text || $input.first().json.output || JSON.stringify($input.first().json);
const cleaned = rawText.replace(/```json/gi, '').replace(/```/g, '').trim();
let parsed;
try {
  parsed = JSON.parse(cleaned);
} catch (e) {
  parsed = { addr_status: 'NOT_CHECKED', dup_status: 'NONE' };
}

return [{ json: parsed }];
