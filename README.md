# Agentforce Equipment Service Platform

[![Salesforce source validation](https://github.com/DivyaChokshi08/agentforce-equipment-service/actions/workflows/ci.yml/badge.svg)](https://github.com/DivyaChokshi08/agentforce-equipment-service/actions/workflows/ci.yml)

A Salesforce portfolio project that demonstrates how to build **grounded Agentforce actions, reusable Apex services, a Lightning Web Component operations dashboard, and secure asynchronous integrations**.

This is an illustrative engineering project with sample data. It is not a live customer implementation, and the Vehicle 360 section is not a connected Automotive Cloud or Data Cloud deployment.

**Repository:** [DivyaChokshi08/agentforce-equipment-service](https://github.com/DivyaChokshi08/agentforce-equipment-service)

---

## Project at a glance

| Area | What is demonstrated |
|---|---|
| Agentforce + Apex | Invocable actions for machine status, service-slot discovery, booking, and metadata-driven vehicle insights |
| Apex architecture | Thin action layer, reusable domain service, selector classes, bulk-safe request/response handling |
| Lightning Web Components | Responsive equipment dashboard with search, status filtering, metrics, refresh, and loading/error/empty states |
| Data model | Machines, service slots, bookings, integration logs, and vehicle insight rules |
| Integrations | Queueable callouts through a Named Credential, correlation IDs, structured logging, bounded retries |
| Configuration | Custom Metadata Types for configurable vehicle insight thresholds |
| Security | Sharing-aware classes, user-mode SOQL/DML in core flows, permission-set metadata, no committed credentials |
| Quality | Apex unit tests, HTTP callout mocks, credential-free GitHub Actions source checks, optional Salesforce org validation |

## Architecture

```mermaid
flowchart TB
    subgraph UX["Experience layer"]
        AF["Agentforce actions"]
        LWC["Equipment Service Dashboard<br/>LWC"]
        FLOW["Flow / other Apex callers"]
    end

    subgraph APP["Apex application layer"]
        ACTIONS["Invocable action classes"]
        CTRL["EquipmentDashboardController"]
        SERVICE["MachineServiceService"]
        VEHICLE["VehicleIntelligenceAction"]
        GATEWAY["IntegrationGateway"]
        JOB["OutboundIntegrationJob"]
    end

    subgraph DATA["Salesforce data and configuration"]
        SELECTORS["MachineSelector<br/>ServiceSlotSelector"]
        RECORDS[("Machine / Slot / Booking")]
        RULES[("Vehicle Insight Rule<br/>Custom Metadata")]
        LOGS[("Integration_Log__c")]
        NC["Integration_API<br/>Named Credential"]
    end

    EXT["Approved external API"]
    LWC --> CTRL --> SERVICE
    AF --> ACTIONS --> SERVICE
    FLOW --> SERVICE
    AF --> VEHICLE
    RULES --> VEHICLE
    SERVICE --> SELECTORS --> RECORDS
    GATEWAY --> JOB --> NC --> EXT
    JOB --> LOGS
```

The Data Cloud / Automotive Cloud retrieval adapter is intentionally not represented as a completed connection. The Vehicle 360 evaluator accepts trusted facts from an upstream mapping layer; the actual DMO mapping, identity resolution and data-space configuration must be implemented and verified in the target org.

## Key engineering decisions

### 1. Ground the agent in trusted facts

The invocable actions return structured values and user-safe summaries. The agent is instructed to relay those summaries rather than infer maintenance policy from raw numbers.

- Missing engine-hour data stays `null`; it is never silently converted to zero.
- Appointment times must come from the slot-search action.
- The booking action locks the selected slot before writing, preventing two sessions from booking the same slot.
- Expected business errors are separated from unexpected failures; failure responses explicitly state that no booking was made.

### 2. Keep business logic out of the conversation layer

The invocable actions shape requests and responses. `MachineServiceService` owns service calculations and booking rules, while selector classes own SOQL. The same domain service can be reused by Flow, LWC, or another Apex entry point.

### 3. Treat integration failures as a first-class design concern

The integration framework uses Queueable Apex, a Named Credential, correlation IDs and centralized logs. Transient responses use a bounded retry policy. The README and integration code identify the additional controls required before production use, including idempotency, payload redaction, endpoint allow-listing, delayed backoff and dead-letter handling.

### 4. Make business thresholds configurable

`Vehicle_Insight_Rule__mdt` stores active vehicle insight rules. The evaluator supports known metrics and operators, keeps missing facts unknown, and returns a concise summary plus structured alert flags.

---

## Repository structure

| Path | Purpose |
|---|---|
| `force-app/main/default/classes/` | Apex actions, services, selectors, controllers and tests |
| `force-app/main/default/lwc/equipmentServiceDashboard/` | Dashboard component |
| `force-app/main/default/objects/` | Custom object and Custom Metadata Type definitions |
| `force-app/main/default/customMetadata/` | Example vehicle insight rules |
| `force-app/main/default/permissionsets/` | Agent and dashboard access configuration |
| `force-app/main/default/namedCredentials/` | Named Credential metadata with a safe placeholder endpoint |
| `scripts/apex/` | Sample-data setup script |
| `.github/workflows/ci.yml` | Credential-free source validation |
| `.github/workflows/salesforce-validate.yml` | Manual, protected Salesforce org validation |
| `docs/` | Agent setup, Vehicle 360 architecture, and CI setup guides |

## Run locally

### Prerequisites

- Salesforce CLI (current `sf` CLI)
- A non-production Salesforce Developer Edition org or a scratch org with Dev Hub access
- Git

### Scratch-org path

```bash
git clone https://github.com/DivyaChokshi08/agentforce-equipment-service.git
cd agentforce-equipment-service

sf org create scratch --definition-file config/project-scratch-def.json --alias equip --duration-days 7 --set-default
sf project deploy start --target-org equip
sf org assign permset --name Equipment_Service_Agent --target-org equip
sf apex run --file scripts/apex/setup-sample-data.apex --target-org equip
sf apex run test --target-org equip --test-level RunLocalTests --code-coverage
sf org open --target-org equip
```

If the org does not have the required platform features or permissions, resolve those prerequisites rather than bypassing deployment or test failures.

For the Agentforce topic, action setup and conversation test cases, see [Building the agent](docs/agent-setup.md).

## Quality and CI

### Credential-free checks

[View the source-validation workflow](.github/workflows/ci.yml). It checks that:

1. `sfdx-project.json` is valid and package directories are configured.
2. Salesforce metadata XML files are well formed.
3. Core project files exist.

A green source-validation badge does **not** mean Apex compiled or the metadata deployed successfully.

### Salesforce org validation

A second workflow is available for maintainers who configure a protected GitHub environment. It authenticates with JWT bearer flow, runs a Salesforce **validation-only** deployment and executes local Apex tests. It is manual by design; pull-request code does not receive Salesforce credentials.

Setup instructions: [Secure Salesforce CI setup](docs/salesforce-ci-setup.md).

No auth URL, access token, private key or other credential belongs in this repository. Use a dedicated least-privilege CI user and non-production org.

## Test coverage map

| Test class | Main scenarios |
|---|---|
| `MachineServiceServiceTest` | Service due / overdue calculations, missing readings, bulk query behaviour |
| `MachineServiceBookingTest` | Booking, contention, past or unavailable slots |
| `GetMachineStatusActionTest` | Found / missing machine, blank input, response ordering |
| `FindServiceSlotsActionTest` | Centre filtering, booked-slot exclusion, date window and result cap |
| `BookServiceActionTest` | Successful booking, invalid input, safe failure response, no partial writes |
| `EquipmentDashboardControllerTest` | Dashboard row mapping and service status |
| `OutboundIntegrationJobTest` | Callout success and transient failure handling with HTTP mocks |
| `VehicleIntelligenceActionTest` | Metadata thresholds, missing facts, bulk inputs, boundary and overdue wording |

Run the suite with:

```bash
sf apex run test --target-org equip --test-level RunLocalTests --code-coverage
```

A test class in source control is not evidence that it has passed in a Salesforce org. Record the org validation result before presenting a build as tested.

## Portfolio walkthrough

For a short, interview-friendly tour, see [Portfolio walkthrough](docs/portfolio-walkthrough.md). It covers the problem, architecture, demo sequence, engineering trade-offs and honest boundaries.

## Known production-hardening work

This is a portfolio accelerator, not a production-ready managed solution. Before production use:

- Add pagination and a service-centre lookup model with location support.
- Add booking reschedule/cancellation with explicit user confirmation and audit history.
- Add idempotency, payload classification/redaction, delayed retry scheduling, dead-letter/replay and monitoring to outbound integrations.
- Add a verified vehicle/customer retrieval adapter and Data Cloud mapping for the target org.
- Add Agentforce topic metadata and regression tests against the deployed agent configuration.
- Validate CRUD/FLS, sharing, permission sets and operational monitoring against the target org's security model.

## Licence

MIT. See [LICENSE](LICENSE).
