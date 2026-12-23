# Portfolio walkthrough: Agentforce Equipment Service Platform

This guide is a five-minute tour for a technical interviewer. It is written for the sample repository, not as a claim about a production customer deployment.

## 30-second introduction

"I built a Salesforce equipment-service portfolio project to demonstrate how I structure Agentforce actions around trusted business logic. The conversational layer calls thin Apex actions, the domain service owns service calculations and booking rules, and selectors keep data access separate. I added a Lightning Web Component dashboard, a Queueable integration pattern using a Named Credential, and a metadata-driven Vehicle 360 insight evaluator. I focused on predictable failure handling, record access, bulk behaviour and tests—not just the happy path."

## Five-minute demo plan

| Time | Show | Explain |
|---|---|---|
| 0:00–0:45 | README architecture diagram | The four slices: Agentforce, Apex domain layer, LWC, outbound integration |
| 0:45–1:45 | `MachineServiceService.cls` | Service calculations, null-versus-zero handling, and slot row locking |
| 1:45–2:30 | `GetMachineStatusAction`, `FindServiceSlotsAction`, `BookServiceAction` | Thin invocable actions; the agent relays trusted summaries and only offers returned slots |
| 2:30–3:15 | Equipment Service Dashboard LWC | Apex wire, responsive metrics, search/filter, loading/error/empty states |
| 3:15–4:00 | Integration classes | Queueable callout, Named Credential, correlation ID, bounded retry and logging |
| 4:00–4:40 | Vehicle 360 docs and Custom Metadata | Thresholds are configuration; missing facts stay unknown; Data Cloud mapping is a clearly defined future adapter |
| 4:40–5:00 | Test classes and CI docs | Negative tests, HTTP mocks, credential-free checks, and manual org validation |

Do not spend the demo time reading every file. Open the named files and explain one engineering decision in each.

## Three technical stories to prepare

### 1. Preventing a double booking

**Problem:** Two users can be offered the same available appointment slot.

**Design:** The booking service re-reads and locks the selected slot with `FOR UPDATE`, checks that it is still available and in the future, then creates the booking and marks the slot booked in one transaction.

**Trade-off:** A row lock protects the critical write, but it does not replace clear handling for lock contention, retries at the caller, or a good user-facing response. Discuss how you would test concurrent requests in a real org.

### 2. Keeping missing data different from a real zero

**Problem:** If an engine-hour reading is missing and code silently treats it as zero, the system can report a false service status.

**Design:** The service calculation returns `null` when the required readings are absent. The action returns an explicit message instead of asking the model to interpret an ambiguous number.

**Trade-off:** Every caller must handle the unknown state. That is intentional: uncertainty should remain visible rather than being hidden by a default.

### 3. Designing an outbound integration

**Problem:** External systems can time out or return transient server errors, and support teams need a way to trace a request.

**Design:** A Queueable worker uses a Named Credential, correlation ID and structured log record. Retry attempts are bounded.

**Trade-off:** Queueable chaining is not a durable message broker. Production hardening would include idempotency keys, delayed exponential backoff, payload redaction, dead-letter/replay operations and monitoring.

## Questions an interviewer may ask

**Why use a service layer instead of putting logic in each invocable action?**

The service layer makes business rules reusable from Flow, LWC and Apex. The action classes focus on translating the agent's request into a domain call and shaping the response.

**Why use `WITH USER_MODE` and `with sharing`?**

They help enforce the running user's record and field access model. The exact permission model still needs validation in the target org; class sharing alone is not a substitute for CRUD/FLS review.

**Why use `FOR UPDATE`?**

To serialize competing updates to the same slot while the booking transaction checks and writes availability. It is a targeted concurrency control, not a general-purpose locking strategy.

**Why use Queueable Apex for callouts?**

It moves network latency out of the synchronous transaction and supports callout work. The implementation uses a bounded retry pattern, while a production system would need durable retry scheduling and idempotency.

**What is actually connected to Data Cloud here?**

Nothing in this repository establishes a live Data Cloud connection. The Vehicle 360 evaluator consumes trusted facts through a DTO. A target-org adapter, verified DMO mapping, data space, identity resolution and permissions are still required.

**How do you know the project works?**

Distinguish source-level CI from Salesforce validation. The credential-free workflow checks JSON, XML syntax and required files. Only a successful org-validation run demonstrates Salesforce metadata validation and Apex test execution in that particular org.

## Demo prerequisites

Before a live org demo:

1. Use a non-production Developer Edition or scratch org.
2. Deploy the metadata and assign the permission set.
3. Run the sample-data script and the Apex test suite.
4. Configure the LWC on a Lightning page.
5. Create the Agentforce actions and topic using [Agent setup](agent-setup.md), then test the conversation scenarios.
6. Configure a safe mock or approved test endpoint before demonstrating the outbound Named Credential.

If a prerequisite is not configured, show the source and explain the intended design instead of implying the feature is live.

## What not to overclaim

- Do not describe the sample as a deployed customer implementation.
- Do not claim a live Automotive Cloud or Data Cloud integration.
- Do not claim Apex tests passed until an org-validation run confirms it.
- Do not call the integration framework production-ready.
- Do not claim business impact, performance gains or customer adoption without measured evidence.

Being precise about the boundary between implemented code, org configuration and future hardening makes the technical discussion stronger.
