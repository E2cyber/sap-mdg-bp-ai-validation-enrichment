# Phase 3: SAP BTP Implementation Guide

## ⚠️ Current Status: Pending SAP BTP Trial Availability

> **Note:** At the time of building and documenting this project, the **SAP BTP Trial** environment was experiencing a platform outage.  
> To ensure the end-to-end solution could be built, tested, and verified immediately in SAP S/4HANA MDG, we implemented and validated the cloud orchestration workflow using **n8n** ([Phase 2](02-n8n-workflow-setup.md)).  
> The `btp/` folder and this guide are maintained in the repository, and the full step-by-step SAP BTP Cockpit screenshots and deployment walkthrough will be updated here as soon as the SAP BTP Trial environment is back online.

---

## Overview

In an enterprise SAP landscape, **SAP Business Technology Platform (SAP BTP)** replaces local webhook tools (`n8n` + `ngrok`) as the secure cloud runtime and integration layer between **SAP S/4HANA MDG** and external registries (**G20 GLEIF**, **EU Commission VIES**, and **Azure OpenAI**).

Because our ABAP BAdI class (`ZCL_MDG_BP_BTP_AI_GUARDIAN`) communicates over a standard REST/JSON contract (`POST /api/v1/validate-bp`) and automatically checks for RFC Destination **`BTP_MDG_BP_AI`** first, switching from `n8n` to **SAP BTP** requires **zero changes to the ABAP code**.

---

## 3.1 How SAP BTP Replaces n8n + ngrok

| Capability | Sandbox Setup (Phase 2: n8n + ngrok) | Enterprise Setup (Phase 3: SAP BTP) |
| --- | --- | --- |
| **Endpoint Hosting & URL** | `ngrok` tunnel to local `n8n` webhook | **SAP BTP Cloud Foundry Runtime** (`*.cfapps.<region>.hana.ondemand.com`) or **SAP Integration Suite** |
| **Workflow & Orchestration** | `n8n` visual nodes (JS Code + Basic LLM Chain) | Python FastAPI microservice on BTP Cloud Foundry (`btp/main.py`) or SAP Cloud Integration iFlow |
| **API Security** | Webhook path + headers | **SAP Authorization & Trust Management Service (`XSUAA`)** OAuth 2.0 / API Key authentication |
| **External API Management** | Direct HTTP calls in `n8n` | **SAP BTP Destination Service** (`GLEIF`, `EU_VIES`, `AZURE_OPENAI`) |
| **Error & Execution Logs** | `n8n` Execution History | **SAP BTP Application Logging Service** / SAP Integration Suite Message Monitor |

---

## 3.2 SAP S/4HANA Connection to SAP BTP (`SM59`)

In `ZCL_MDG_BP_BTP_AI_GUARDIAN` (`Method 10: CALL_BTP_SERVICE`), the ABAP class already prioritizes the `SM59` destination **`BTP_MDG_BP_AI`**:

```abap
cl_http_client=>create_by_destination(
  EXPORTING
    destination = 'BTP_MDG_BP_AI'
  IMPORTING
    client      = lo_client
  EXCEPTIONS
    OTHERS      = 4 ).
```

Once the service is deployed to SAP BTP:

1. Open transaction **SM59** in SAP S/4HANA
2. Create an HTTP Connection to External Server (Type **`G`**) named **`BTP_MDG_BP_AI`**
3. Enter the **Target Host** (`mdg-bp-ai-guardian.cfapps.<region>.hana.ondemand.com`) and **Path Prefix** (`/api/v1/validate-bp`)
4. Under **Logon & Security**, enable **SSL (Active)** and configure your SAP BTP authentication credentials

---

## 3.3 Upcoming Steps (To Be Updated Post-Outage)

Once the SAP BTP Trial environment is back online, this guide will be updated with step-by-step screenshots for:

- [ ] **Step 1:** Setting up the SAP BTP Trial Subaccount and Cloud Foundry Space
- [ ] **Step 2:** Configuring BTP Destinations for GLEIF, EU VIES, and Azure OpenAI
- [ ] **Step 3:** Deploying the Python microservice (`btp/main.py`, `btp/requirements.txt`, `btp/manifest.yml`) via `cf push`
- [ ] **Step 4:** Securing the endpoint with `XSUAA` / API tokens and testing from `SM59`

---

## 🔜 Next Step

Proceed to [Phase 4: End-to-End Testing & Demo Scenarios](04-testing.md)
