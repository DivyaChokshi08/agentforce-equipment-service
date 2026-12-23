# Vehicle 360 Intelligence Accelerator

## Purpose

This portfolio accelerator demonstrates an Automotive Cloud-style vehicle intelligence pattern: trusted vehicle facts are evaluated by a metadata-driven Apex action, and the resulting grounded summary can be exposed to Agentforce.

It is an illustrative extension in this repository. It does **not** claim to be a live Automotive Cloud implementation or a connected Data Cloud tenant.

## Architecture

```mermaid
flowchart LR
  CRM[Automotive CRM records] --> MAP[Trusted data mapping]
  DC[Data Cloud unified vehicle/customer insights] --> MAP
  MAP --> DTO[Vehicle Intelligence request DTO]
  CMDT[Vehicle Insight Rule Custom Metadata] --> ENGINE[VehicleIntelligenceAction]
  DTO --> ENGINE
  ENGINE --> AF[Agentforce custom action]
  ENGINE --> FLOW[Flow / Apex callers]
```

### Separation of responsibilities

1. **Data retrieval and identity resolution:** a production implementation resolves the vehicle and customer using approved CRM queries and Data Cloud identity/unification outputs. This repository deliberately keeps that connector boundary outside the rule evaluator.
2. **Trusted mapping:** an orchestration layer maps validated facts into `VehicleIntelligenceAction.Request`. Missing facts remain null; they are not converted to zero or inferred by the model.
3. **Rule evaluation:** `VehicleIntelligenceAction` reads active `Vehicle_Insight_Rule__mdt` records and evaluates supported metrics.
4. **Agentforce response:** the invocable action returns a concise, grounded summary plus structured alert count and critical-alert flag.

## Included metadata

| Metadata | Purpose |
|---|---|
| `Vehicle_Insight_Rule__mdt` | Admin/developer-controlled rule configuration |
| `Vehicle_Insight_Rule.Service_Due_Soon` | Warning when service hours remaining are at or below 50 |
| `Vehicle_Insight_Rule.Warranty_Expiring` | Critical alert when warranty days remaining are at or below 30 |

Supported metric keys: `ServiceHoursRemaining`, `WarrantyDaysRemaining`.

Supported operators: `LessThanOrEqual`, `LessThan`, `Equal`, `GreaterThanOrEqual`, `GreaterThan`.

Unknown metrics, unsupported operators, and missing values do not trigger an alert.

## Agentforce setup

After deploying to a Salesforce org:

1. Assign a permission set that grants access to `VehicleIntelligenceAction`.
2. Create or update an Agentforce topic for vehicle health / aftersales support.
3. Add the **Evaluate Vehicle Insights** Apex action.
4. Ensure the upstream flow/action supplies trusted values from authorized CRM and/or Data Cloud processes.
5. In the agent instructions, require the agent to relay the returned summary and never infer missing readings or warranty dates.

## Data Cloud integration boundary

A real implementation would map the relevant Data Cloud unified profile / vehicle-related data model objects and calculated insights into the action DTO using a supported Salesforce integration mechanism. The exact Data Model Objects, data spaces, identity resolution rules, and access model must be confirmed in the target org. No Data Cloud API, DMO schema, or zero-copy connection is fabricated in this sample.

## Tests

`VehicleIntelligenceActionTest` covers:
- Service and warranty thresholds driven by deployed Custom Metadata.
- Missing values remaining unknown rather than producing false alerts.
- Invalid vehicle reference handling.
- Multiple requests in one invocation.\n- Inclusive threshold boundaries and accurate wording for overdue service / expired warranty.

Run all local tests in a scratch or Developer Edition org before using this in an interview demo or promoting it.

## Production hardening

Before production use, add:
- A real vehicle/customer retrieval adapter with sharing and CRUD/FLS enforcement.
- Data Cloud data-space and DMO mapping verified against the target org.
- Explicit freshness timestamps and source lineage for every supplied fact.
- Rule versioning, effective dates, and admin governance.
- Observability, error handling, and negative tests for malformed metadata.
- Agentforce topic instructions and regression testing against hallucinated or stale inputs.
