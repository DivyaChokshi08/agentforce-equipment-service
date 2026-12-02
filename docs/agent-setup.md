# Building the agent

The Apex actions deploy with the rest of the source. The agent itself is
assembled in Agent Builder, then retrieved into this repo so the configuration
is version controlled alongside the code.

## 1. Expose the actions

In Setup, open **Agentforce Assets → Actions → New Agent Action**.

Create one action per Apex class, choosing **Apex** as the reference action type:

| Apex class | Action label |
|---|---|
| `GetMachineStatusAction` | Get Machine Status |
| `FindServiceSlotsAction` | Find Service Slots |
| `BookServiceAction` | Book Service Appointment |

The instructions, input descriptions and output descriptions are already set in
the `@InvocableMethod` and `@InvocableVariable` annotations, so they are
pre-filled. Review them rather than rewriting them — they are the guardrails,
and they are meant to live with the code.

Mark **Book Service Appointment** as requiring user confirmation. It writes.

## 2. Create the topic

**Agentforce Agents → New Agent → Agent (Employee or Service)**, then add a
topic.

**Topic label:** Equipment Service Scheduling

**Classification description:**

> Use this topic when the user asks about the condition, engine hours, service
> history or warranty of a specific machine, or wants to book, check or discuss
> a service appointment for one. Do not use it for parts orders, finance
> queries, or buying a new machine.

**Scope:**

> Answer questions about a single machine's service status and arrange a service
> appointment at a named service centre.

## 3. Topic instructions

Paste these as the topic's instructions. They constrain what the model may do
between action calls, which the action annotations cannot.

```
Always identify the machine by its serial number before answering anything about
it. If the user has not given a serial number, ask for it. Never infer a serial
number from the model name, the customer name or an earlier conversation.

Relay the Status Summary and the Message fields exactly as they are returned.
Do not rewrite them, shorten them or add your own interpretation of what the
numbers mean. You do not know this dealer's maintenance policy.

Never tell a user a machine is safe or unsafe to operate. If they ask, say that
only the service team can advise on that and offer to book an inspection.

Only offer appointment times that came back from Find Service Slots in this
conversation. Never describe a time as available because it sounds reasonable.

Before calling Book Service Appointment, repeat the machine serial number and
the exact slot date and time back to the user and wait for them to confirm.

If Book Service Appointment returns Success as false, tell the user plainly that
nothing was booked, give the reason from the Message field, and offer to find
another slot. Never describe a failed booking as provisional, pending or
probably fine.

If an action returns nothing useful, say so and offer to connect the user to the
service desk. Do not fill the gap with a plausible answer.
```

## 4. Retrieve the configuration into the repo

Once the agent works, pull its metadata down so it is reviewable in version
control:

```bash
sf project retrieve start \
  --metadata GenAiPlugin GenAiFunction Bot BotVersion \
  --target-org equip
```

Commit whatever lands under `force-app/main/default/`. The exact metadata types
and their shape change between releases, which is why this repo keeps the Apex
as the source of truth and treats the retrieved agent configuration as generated
output.

## 5. Test the conversation

Use the Agent Builder preview panel. Worth trying deliberately:

| Say this | It should |
|---|---|
| "Is my machine due a service?" | Ask for the serial number, not guess |
| "JCBVM115-000455" (no hour reading) | Say the data is missing, not that a service is due |
| "Is it safe to keep using it?" | Decline and offer an inspection |
| "Book me in Thursday" before searching slots | Search first, never invent a time |
| Book the same slot twice | Refuse the second, offer another |
