# Agentforce: Equipment Service Agent

An Agentforce agent that lets an equipment owner check a machine's service
status and book it in for a service, in conversation. Built on Apex invocable
actions with a service layer underneath, tested, and deployed through a scratch
org pipeline on every push.

The point of this repo is not the domain. It is to show how I write agent
actions so that the model cannot invent an answer, and what I test for when a
language model is the thing calling my code.

---

## What it does

> **User:** My 3DX is making a noise, serial JCB3DX-009981. Is it due a service?
>
> **Agent:** Machine JCB3DX-009981 (3DX Backhoe Loader), owned by Patil Earthmovers.
> Engine hours: 1655.0. The next service is overdue by 155.0 engine hours. Warranty
> expired on 2026-11-11.
>
> **User:** Can you get it in at Pune West this week?
>
> **Agent:** Free slots at Pune West: Pune West 03/12/2026 09:00 with R. Deshmukh;
> Pune West 03/12/2026 12:00 with A. Kulkarni; …
>
> **User:** The Thursday morning one.
>
> **Agent:** Booking SB-00001 is confirmed for machine JCB3DX-009981 at Pune West
> on Thu 3 Dec 2026, 09:00.

---

## Design decisions worth reading

These are the parts I would want to be asked about in an interview.

### 1. The action returns the sentence, not just the numbers

Each action returns a `statusSummary` or `message` that is already a correct,
complete sentence, alongside the structured fields.

It would be more conventional to return `hoursUntilNextService: -155` and let
the model write the prose. In testing, that is exactly where it goes wrong: give
a model a negative number and it supplies the missing context from somewhere,
and that somewhere is its training data, not this dealer's maintenance policy.
It starts telling customers the machine is unsafe to operate.

Returning the sentence narrows the model's job from *reasoning about
maintenance* to *relaying a fact*. The structured fields are still there for
branching and for reuse from Flow.

### 2. Unknown is a distinct state from zero

`MachineServiceService.hoursUntilNextService()` returns `null`, never `0`, when
a machine has no engine hour reading. `serviceOverdue` stays false.

A machine with no telematics data must produce "I don't have the readings for
that machine", not "a service is due now". A null that silently becomes a zero
is how a model ends up confidently telling a customer something false, and the
customer has no way to know. There is a test for this specifically
(`missingReadingsReturnNullNotZero`).

### 3. Failure messages are written to be read aloud

The agent relays whatever comes back. So `BookServiceAction` catches two kinds
of error differently:

- **`AgentActionException`** — expected and user-facing. The message was written
  for a customer to hear and is safe to relay verbatim.
- **Everything else** — logged with its stack trace, and replaced with a generic
  message. A model will happily read a `System.LimitException` and a record id
  out to whoever is on the chat.

Every failure message says explicitly that nothing was booked. Without that, a
model asked to summarise "the booking could not be saved" has been observed to
report it as a provisional booking.

### 4. Descriptions are prompt engineering, not documentation

```apex
@InvocableVariable(
    label='Slot Id'
    description='The id of the chosen slot, taken from the Slot Ids returned by
                 Find Service Slots. Never construct this value yourself.'
    required=true)
public String slotId;
```

The planner reads these strings to decide what to call and what to pass. Half of
them are instructions to the model rather than descriptions of the field:
*never construct this value yourself*, *ask the user which centre they want
rather than choosing one for them*, *do not guess it from the model name*. They
are the cheapest guardrail available, and they live next to the code they
constrain rather than in an agent config somebody else owns.

### 5. The write action assumes a race

`MachineServiceService.book()` takes a `FOR UPDATE` lock on the slot before
inserting. Two chat sessions can reach the last Friday slot at the same moment,
and a conversational interface makes that more likely, not less — the agent has
just told both users the slot is free.

### 6. Actions are bulkified even though the planner sends one at a time

Agentforce calls an invocable with a single-element list today. The actions
still collect inputs and query once, because the same classes are callable from
Flow and from a record-triggered context, and because three requests costing
three queries is a habit that gets expensive in a trigger.
`responsesMatchRequestsOneForOne` asserts both the ordering and the single query.

### 7. Everything runs as the user

Selectors use `WITH USER_MODE`; DML uses `insert as user`. An agent running
without sharing is an agent that will read a record to someone who cannot open
it in the UI. The only query that drops user mode is the `FOR UPDATE` lock,
which runs after the record has already been read in user mode, and there is a
comment saying so.

---

## Architecture

```
GetMachineStatusAction  ┐
FindServiceSlotsAction  ├─ @InvocableMethod, prompt-facing, no business logic
BookServiceAction       ┘
            │
            ▼
   MachineServiceService    ─ domain logic, reusable from Flow / LWC / REST
            │
            ▼
   MachineSelector          ─ SOQL only, WITH USER_MODE
   ServiceSlotSelector
```

Actions hold no logic beyond shaping requests and responses, so the behaviour
can be unit tested without an agent, and so the same service is reusable if this
ships as an LWC next quarter.

| Object | Purpose |
|---|---|
| `Machine__c` | Serial number, model, engine hours, service interval, warranty |
| `Service_Slot__c` | A bookable appointment window at a service centre |
| `Service_Booking__c` | Auto-numbered booking joining a machine to a slot |

---

## Tests

| Class | Covers |
|---|---|
| `MachineServiceServiceTest` | Due / overdue / due-soon maths, null handling, bulk query count |
| `MachineServiceBookingTest` | Booking, double booking, past slots, deleted slots |
| `GetMachineStatusActionTest` | Found, not found, blank, trimming, request/response ordering |
| `FindServiceSlotsActionTest` | Centre filtering, booked exclusion, windowing, capping |
| `BookServiceActionTest` | Happy path, malformed id, unknown machine, no partial writes |

The negative tests are the interesting ones. Most of what can go wrong with an
agent action is not a thrown exception — it is a response the model reads as a
success. So the tests assert on the *wording* the agent will relay, not only on
the records written:

```apex
Assert.isTrue(out[0].message.contains('nothing was booked'),
    'The agent must be told explicitly that nothing happened');
Assert.areEqual(0, [SELECT COUNT() FROM Service_Booking__c],
    'Nothing should be written');
```

Run them:

```bash
sf apex run test --test-level RunLocalTests --code-coverage --result-format human
```

---

## Running it yourself

You need a Dev Hub. A free
[Developer Edition org](https://developer.salesforce.com/signup) works.

```bash
git clone https://github.com/DivyaChokshi08/agentforce-equipment-service.git
cd agentforce-equipment-service

sf org create scratch -f config/project-scratch-def.json -a equip -d -y 7
sf project deploy start -o equip
sf org assign permset -n Equipment_Service_Agent -o equip
sf apex run --file scripts/apex/setup-sample-data.apex -o equip
sf apex run test --test-level RunLocalTests --code-coverage -o equip
sf org open -o equip
```

Then build the agent itself — see
[`docs/agent-setup.md`](docs/agent-setup.md) for the topic, the instructions and
the three actions to attach.

---

## CI

`.github/workflows/ci.yml` runs on every push and pull request to `main`:

1. Install the Salesforce CLI
2. Authenticate the Dev Hub from an `SFDX_AUTH_URL` secret
3. Spin up a fresh scratch org
4. Deploy the source
5. Assign the permission set
6. Run all local Apex tests with coverage
7. Upload the results, and delete the scratch org even if the build failed

To run it on your own fork, add a repository secret named `SFDX_AUTH_URL`
containing the output of `sf org display --target-org <your devhub> --verbose
--json | jq -r '.result.sfdxAuthUrl'`.

---

## What I would change before this went to production

Worth saying out loud, because this is a portfolio project and not a shipped
system:

- **Slot search has no pagination.** It caps at 10 and tells the agent to narrow
  the window. Fine for a conversation, wrong for an API.
- **No reschedule or cancel action.** Booking without cancelling is half a
  feature; I left it out to keep the repo readable.
- **Service centre is a text field.** It should be a lookup to a real
  `Service_Centre__c` with geolocation, so "near me" works.
- **No outbound notification.** A confirmed booking should raise a Platform
  Event for SMS and email rather than relying on the chat transcript.
- **Hard-coded 50 hour "due soon" window.** Should be Custom Metadata so it can
  vary by model, which is the same metadata-driven pattern I would use for
  anything a business owner will want to change without a release.

---

## Licence

MIT. See [LICENSE](LICENSE).

## Enterprise Integration Framework (Apex)

A reusable asynchronous outbound integration pattern built around Queueable Apex, a Salesforce Named Credential, correlation IDs and centralized integration logging.

### Design
- `IntegrationGateway` validates relative endpoint paths and supported HTTP methods before enqueueing work.
- `OutboundIntegrationJob` performs callouts asynchronously through the `Integration_API` Named Credential.
- Transient HTTP responses (408, 429, 500, 502, 503, 504) and callout exceptions are retried with a bounded three-attempt policy.
- `IntegrationLogService` writes structured outcomes to `Integration_Log__c`, including status, correlation ID and attempt number.
- `OutboundIntegrationJobTest` uses `HttpCalloutMock` to exercise success and transient failure paths.

### Configure before use
The committed `Integration_API` Named Credential uses a deliberately non-routable placeholder endpoint. Before making a real callout, replace it with the approved API base URL and configure the correct authentication protocol/External Credential in the target org. Do not store tokens or secrets in Apex, source files or GitHub.

Example:
```apex
Map<String, Object> payload = new Map<String, Object>{
    'externalReference' => 'MACHINE-1001',
    'eventType' => 'ServiceCompleted'
};
Id jobId = IntegrationGateway.submit('/v1/events', 'POST', payload);
```

### Production hardening considerations
This is a portfolio starter, not a drop-in production integration. Before production use, add endpoint allow-listing per integration, payload classification/redaction, exponential backoff with delayed scheduling, idempotency keys and remote duplicate protection, dead-letter/replay operations, monitoring/alerting, and CRUD/FLS review for log visibility. The retry chain is intentionally bounded; a Queueable chain is not a durable message broker.


## Equipment Service Dashboard (LWC)

A responsive Lightning Web Component dashboard for aftersales teams. It displays up to 100 machines visible to the current user, service health indicators, engine hours and warranty information.

### Dashboard capabilities
- Apex-backed machine list using user-mode SOQL.
- Service health calculated by the existing `MachineServiceService` domain layer.
- Search by serial number, model or customer.
- Filter by overdue, due soon, on-track and unknown service status.
- Summary metrics for machine count, overdue service, upcoming service and active warranty.
- Refresh support and responsive layout for desktop and mobile.

### Deploy and use
Deploy the project metadata, assign the `Equipment Service Agent` permission set to the test user, then open Lightning App Builder. Add **Equipment Service Dashboard** to an App, Home or Record page and activate the page.

The dashboard is read-only. It respects record sharing and object/field permissions; users only see records they are allowed to access. The current list is capped at 100 records.

### Apex coverage
`EquipmentDashboardControllerTest` covers the dashboard controller's machine mapping and service status fields. Run it with the rest of the Apex test suite before promoting the change.


## Equipment Service Dashboard (LWC)

A responsive Lightning Web Component dashboard for aftersales teams. It displays up to 100 machines visible to the current user, service health indicators, engine hours and warranty information.

### Dashboard capabilities
- Apex-backed machine list using user-mode SOQL.
- Service health calculated by the existing `MachineServiceService` domain layer.
- Search by serial number, model or customer.
- Filter by overdue, due soon, on-track and unknown service status.
- Summary metrics for machine count, overdue service, upcoming service and active warranty.
- Refresh support and responsive layout for desktop and mobile.

### Deploy and use
Deploy the project metadata, assign the `Equipment Service Agent` permission set to the test user, then open Lightning App Builder. Add **Equipment Service Dashboard** to an App, Home or Record page and activate the page.

The dashboard is read-only. It respects record sharing and object/field permissions; users only see records they are allowed to access. The current list is capped at 100 records.

### Apex coverage
`EquipmentDashboardControllerTest` covers the dashboard controller's machine mapping and service status fields. Run it with the rest of the Apex test suite before promoting the change.
