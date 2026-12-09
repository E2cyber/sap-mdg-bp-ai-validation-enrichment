# Phase 1: ABAP BAdI & Class Implementation

## Overview

The BAdI Implementing Class is the core component that handles all data operations between the SAP MDG Business Partner screen, the active SAP database (`BUT000`), and our external validation and AI enrichment service (`n8n` or `SAP BTP`).

It implements the interface `IF_EX_USMD_RULE_SERVICE2` (BAdI `USMD_RULE_SERVICE_CROSS_ET`), which provides cross-entity read and write access across General Data (`BP_CENTRL`), Address Data (`AD_POSTAL`, `AD_NAME_O`), and Tax Numbers (`BP_TAXNUM`) during the MDG **Check** action.

**Class Name:** `ZCL_MDG_BP_BTP_AI_GUARDIAN`  
**Enhancement Implementation:** `ZENH_MDG_BP_BTP_AI_GUARDIAN`

---

## 1.1 Create BAdI Implementing Class

### Step 1: Create Class
1. Open transaction **SE24** (or **Eclipse ADT**)
2. Enter class name: `ZCL_MDG_BP_BTP_AI_GUARDIAN`
3. Click **Create**

---

### Step 2: Provide Class Details

**Configuration:**
- **Description:** MDG BP AI Guardian — Cross-Entity Derivation & Validation
- **Instantiation:** Public
- **Class Type:** Usual ABAP Class

4. Click **Save** (assign to package or local object)

---

### Step 3: Add Interfaces

1. Navigate to **Interfaces** tab
2. Add the following interfaces:
   - `IF_BADI_INTERFACE`
   - `IF_EX_USMD_RULE_SERVICE2`
3. Press **Enter** to confirm

---

### Step 4: Add Types, Constants & Method Definitions (Class Definition)

In the class definition (`PUBLIC SECTION` and `PRIVATE SECTION`), define the request/response structures, internal state types, and constants:

```abap
" Paste the CLASS zcl_mdg_bp_btp_ai_guardian DEFINITION ... ENDCLASS block here from your SAP system
" (Remember to replace your live ngrok URL in gc_fallback_url with a placeholder URL)
```

---

### Step 5: Review Methods

1. Navigate to the **Methods** tab (or open the Enhancement Implementation in **SE19**)
2. You should see the interface method and helper methods listed:

![Methods List in SE19](images/phase1/badi-methods-list.png)

**Methods to Implement:**
- `IF_EX_USMD_RULE_SERVICE2~DERIVE` - Main BAdI trigger executed when the user clicks **Check**
- `BUILD_ACRONYM_PATTERN` - Converts short abbreviations (e.g., `ESB`) into SQL initials patterns (`E* S* B*`)
- `GET_CR_TYPE` - Reads the active Change Request type from the MDG application context
- `IS_TARGET_CR_TYPE` - Restricts execution to target Business Partner / Customer / Supplier CR types
- `GET_VALUE` - Dynamically extracts a field value from an MDG entity structure
- `READ_ENTITY` - Reads entity data from the current screen delta buffer with fallback to the MDG model buffer
- `READ_BP_DATA` - Collects General Data, Address, and Tax Number fields across BP entities
- `READ_EXISTING_BPS_FROM_BUT000` - Queries active `BUT000` records for prefix and acronym duplicate candidates
- `BUILD_REQUEST` - Assembles the outbound JSON request structure
- `CALL_BTP_SERVICE` - Sends the HTTP POST payload to `n8n` / `SAP BTP` via `SM59` or URL
- `ADD_CHANGE` - Tracks modified fields that need to be written back to the UI
- `WRITE_ENTITY` - Writes derived fields into an MDG entity buffer (`io_write_data->write_data`)
- `WRITE_DERIVED` - Orchestrates UI write-back across `BP_CENTRL`, `AD_POSTAL`, `AD_NAME_O`, and `BP_TAXNUM`
- `BUILD_POST_STATE` - Builds the post-derivation state hash to prevent duplicate roundtrip calls
- `GET_TEMPLATE` - Provides message text templates for UI notifications
- `ADD_MESSAGE` - Formats message variables (`MSGV1..MSGV4`) and appends to `et_message_info`
- `ADD_MESSAGES` - Evaluates validation statuses and generates user-facing Info/Warning messages

---

## 1.2 Implement Methods

### Method 1: IF_EX_USMD_RULE_SERVICE2~DERIVE
**Purpose:** Main entry point triggered when the user clicks **Check** in SAP MDG. It validates the Change Request type, reads cross-entity BP data, checks the SHA-1 roundtrip memory cache, invokes the cloud AI/Registry service, writes derived fields to the UI, and outputs validation messages.

Click on method `IF_EX_USMD_RULE_SERVICE2~DERIVE` and add this code:

```abap
METHOD if_ex_usmd_rule_service2~derive.
  " Paste IF_EX_USMD_RULE_SERVICE2~DERIVE method code here from SAP system
ENDMETHOD.
```

---

### Method 2: BUILD_ACRONYM_PATTERN
**Purpose:** Converts a 2-to-5 character abbreviation (such as `ESB` or `DAA`) into an SQL initials pattern (`E* S* B*` / `E% S% B%`) so that full legal names in `BUT000` (like `Electricity Supply Board`) are found even when the abbreviation is not stored in `BU_SORT1`.

Click on method `BUILD_ACRONYM_PATTERN` and add this code:

```abap
METHOD build_acronym_pattern.
  " Paste BUILD_ACRONYM_PATTERN method code here from SAP system
ENDMETHOD.
```

---

### Method 3: GET_CR_TYPE
**Purpose:** Retrieves the current Change Request type from `CL_USMD_APP_CONTEXT=>GET_CONTEXT( )`.

Click on method `GET_CR_TYPE` and add this code:

```abap
METHOD get_cr_type.
  " Paste GET_CR_TYPE method code here from SAP system
ENDMETHOD.
```

---

### Method 4: IS_TARGET_CR_TYPE
**Purpose:** Guardrail that ensures the AI validation and enrichment logic only runs for configured Business Partner, Customer, and Supplier Change Request types.

Click on method `IS_TARGET_CR_TYPE` and add this code:

```abap
METHOD is_target_cr_type.
  " Paste IS_TARGET_CR_TYPE method code here from SAP system
  " (Note: Replace CR type codes with your system's BP/Customer/Supplier CR types)
ENDMETHOD.
```

---

### Method 5: GET_VALUE
**Purpose:** Helper method that safely reads a component value from a dynamically typed MDG entity row using `ASSIGN COMPONENT` and returns a condensed string.

Click on method `GET_VALUE` and add this code:

```abap
METHOD get_value.
  " Paste GET_VALUE method code here from SAP system
ENDMETHOD.
```

---

### Method 6: READ_ENTITY
**Purpose:** Reads an MDG entity table first from the current roundtrip delta buffer (`io_changed_data->read_data`) and falls back to the active MDG staging buffer (`io_model->read_char_value`) when unchanged in the current roundtrip.

Click on method `READ_ENTITY` and add this code:

```abap
METHOD read_entity.
  " Paste READ_ENTITY method code here from SAP system
ENDMETHOD.
```

---

### Method 7: READ_BP_DATA
**Purpose:** Reads and consolidates fields across `BP_HEADER`, `BP_CENTRL`, `ADDRNO`, `AD_POSTAL`, `AD_NAME_O`, and `BP_TAXNUM` into a single internal state structure (`ty_bp_state`).

Click on method `READ_BP_DATA` and add this code:

```abap
METHOD read_bp_data.
  " Paste READ_BP_DATA method code here from SAP system
ENDMETHOD.
```

---

### Method 8: READ_EXISTING_BPS_FROM_BUT000
**Purpose:** Queries active Organization Business Partners (`TYPE = '2'`) from table `BUT000` using both prefix matching (`MC_NAME1`, `BU_SORT1`) and the dynamic acronym-initials pattern from `BUILD_ACRONYM_PATTERN`.

Click on method `READ_EXISTING_BPS_FROM_BUT000` and add this code:

```abap
METHOD read_existing_bps_from_but000.
  " Paste READ_EXISTING_BPS_FROM_BUT000 method code here from SAP system
ENDMETHOD.
```

---

### Method 9: BUILD_REQUEST
**Purpose:** Maps the consolidated MDG screen values and `BUT000` duplicate candidates into the outbound request structure (`ty_btp_request`) for JSON serialization.

Click on method `BUILD_REQUEST` and add this code:

```abap
METHOD build_request.
  " Paste BUILD_REQUEST method code here from SAP system
ENDMETHOD.
```

---

### Method 10: CALL_BTP_SERVICE
**Purpose:** Sends the serialized JSON payload over HTTPS POST using `CL_HTTP_CLIENT` (checking `SM59` destination `BTP_MDG_BP_AI` first, with fallback to the configured webhook URL) and receives the JSON response.

Click on method `CALL_BTP_SERVICE` and add this code:

```abap
METHOD call_btp_service.
  " Paste CALL_BTP_SERVICE method code here from SAP system
ENDMETHOD.
```

---

### Method 11: ADD_CHANGE
**Purpose:** Compares the current field value on screen with the derived value returned from the cloud service and appends changed fields to the write list.

Click on method `ADD_CHANGE` and add this code:

```abap
METHOD add_change.
  " Paste ADD_CHANGE method code here from SAP system
ENDMETHOD.
```

---

### Method 12: WRITE_ENTITY
**Purpose:** Creates a typed data reference for the target MDG entity via `io_write_data->create_data_reference`, populates the entity keys and changed attributes, and writes the data into the MDG buffer via `io_write_data->write_data`.

Click on method `WRITE_ENTITY` and add this code:

```abap
METHOD write_entity.
  " Paste WRITE_ENTITY method code here from SAP system
ENDMETHOD.
```

---

### Method 13: WRITE_DERIVED
**Purpose:** Orchestrates writing all enriched and standardized fields back to the SAP MDG UI across `BP_CENTRL` (`Name 1`, `Search Terms 1/2`), `AD_POSTAL` (`Street`, `House Number`, `Supplement`, `Postal Code`, `City`, `Country`, `Region`), `AD_NAME_O` (`Name 1`), and `BP_TAXNUM` (`Tax Category`, `VAT Number`).

Click on method `WRITE_DERIVED` and add this code:

```abap
METHOD write_derived.
  " Paste WRITE_DERIVED method code here from SAP system
ENDMETHOD.
```

---

### Method 14: BUILD_POST_STATE
**Purpose:** Computes the post-derivation BP state after `WRITE_DERIVED` completes so its SHA-1 hash can be stored in ABAP Memory (`ZMDG_BP_AI_GUARD_CACHE`), preventing MDG's automatic second derivation pass from making a redundant HTTP call.

Click on method `BUILD_POST_STATE` and add this code:

```abap
METHOD build_post_state.
  " Paste BUILD_POST_STATE method code here from SAP system
ENDMETHOD.
```

---

### Method 15: GET_TEMPLATE
**Purpose:** Provides clean, human-readable message templates for VAT verification, address enrichment, mismatches, AI standardization, and duplicate alerts.

Click on method `GET_TEMPLATE` and add this code:

```abap
METHOD get_template.
  " Paste GET_TEMPLATE method code here from SAP system
ENDMETHOD.
```

---

### Method 16: ADD_MESSAGE
**Purpose:** Replaces placeholders (`&1` to `&4`) in the message template, splits long text cleanly into 50-character SAP message variables (`MSGV1..MSGV4`), and appends the entry to `et_message_info`.

Click on method `ADD_MESSAGE` and add this code:

```abap
METHOD add_message.
  " Paste ADD_MESSAGE method code here from SAP system
ENDMETHOD.
```

---

### Method 17: ADD_MESSAGES
**Purpose:** Evaluates the response statuses (`vat_status`, `addr_status`, `dup_status`, and standardized names/search terms) and triggers the appropriate Info (`I`) and Warning (`W`) messages on the MDG Change Request UI.

Click on method `ADD_MESSAGES` and add this code:

```abap
METHOD add_messages.
  " Paste ADD_MESSAGES method code here from SAP system
ENDMETHOD.
```

---

## 1.3 Activate & Configure BAdI in SE19

1. Save and activate class `ZCL_MDG_BP_BTP_AI_GUARDIAN` (`Ctrl+F3`).
2. Open transaction **SE19** and create Enhancement Implementation **`ZENH_MDG_BP_BTP_AI_GUARDIAN`** for Enhancement Spot **`USMD_RULE_SERVICE`**.
3. Create BAdI Implementation **`ZBI_MDG_BP_BTP_AI_GUARDIAN`** for BAdI Definition **`USMD_RULE_SERVICE_CROSS_ET`** and assign Implementing Class **`ZCL_MDG_BP_BTP_AI_GUARDIAN`**.
4. Under **Filter Values**, add filter **`MODEL = 'BP'`**.
5. Click **Activate** (`Ctrl+F3`) and verify the Enhancement Implementation status is **Active**.

![SE19 BAdI Enhancement Implementation](images/phase1/badi-implementation-se19.png)

---

## ✅ Phase 1 Checklist

- [ ] Class `ZCL_MDG_BP_BTP_AI_GUARDIAN` created
- [ ] Interface `IF_EX_USMD_RULE_SERVICE2` added
- [ ] All 17 methods implemented
- [ ] Class saved and activated without syntax errors
- [ ] Enhancement Implementation `ZENH_MDG_BP_BTP_AI_GUARDIAN` created and activated in `SE19` with filter `MODEL = 'BP'`

---

## 📊 Methods Summary

| Method | Visibility | Purpose |
| --- | --- | --- |
| `IF_EX_USMD_RULE_SERVICE2~DERIVE` | Public | Main entry point triggered on MDG **Check** |
| `BUILD_ACRONYM_PATTERN` | Public | Builds SQL initials pattern (e.g., `ESB` $\rightarrow$ `E* S* B*`) |
| `GET_CR_TYPE` | Private | Reads active Change Request type |
| `IS_TARGET_CR_TYPE` | Private | Filters execution by target CR types |
| `GET_VALUE` | Private | Extracts component value from dynamic structure |
| `READ_ENTITY` | Private | Reads entity from delta buffer or model buffer |
| `READ_BP_DATA` | Private | Consolidates `BP_HEADER`, `BP_CENTRL`, `AD_POSTAL`, `BP_TAXNUM` |
| `READ_EXISTING_BPS_FROM_BUT000` | Private | Queries candidate BPs from `BUT000` |
| `BUILD_REQUEST` | Private | Builds JSON request structure |
| `CALL_BTP_SERVICE` | Private | Executes HTTP POST to `n8n` / `SAP BTP` |
| `ADD_CHANGE` | Private | Collects modified attributes for write-back |
| `WRITE_ENTITY` | Private | Writes changed attributes to `io_write_data` |
| `WRITE_DERIVED` | Private | Writes derived Name, Search Terms, Address, and Tax Number |
| `BUILD_POST_STATE` | Private | Computes post-derivation hash for memory cache |
| `GET_TEMPLATE` | Private | Returns message text templates |
| `ADD_MESSAGE` | Private | Splits text into `MSGV1..MSGV4` and appends to `et_message_info` |
| `ADD_MESSAGES` | Private | Generates UI Info and Warning messages |

---

## 💡 Key Points

- **Cross-Entity Buffer Access:** `USMD_RULE_SERVICE_CROSS_ET` allows reading and writing across `BP_CENTRL`, `AD_POSTAL`, `AD_NAME_O`, and `BP_TAXNUM` in a single roundtrip.
- **Acronym Initials Matching:** `BUILD_ACRONYM_PATTERN` turns short acronyms (`ESB`, `DAA`) into wildcard patterns (`E% S% B%`) so `SELECT ... FROM but000` finds full legal names automatically.
- **Memory Cache Guard:** Storing both pre-derivation and post-derivation SHA-1 hashes in ABAP Memory (`ZMDG_BP_AI_GUARD_CACHE`) prevents duplicate webhook calls when MDG re-triggers `DERIVE` after writing fields.

---

## 🔜 Next Step

Proceed to [Phase 2: Cloud Workflow Setup in n8n (Copy-Paste Ready)](02-n8n-workflow-setup.md)
