/**
 * Agentforce action: available service slots at one centre.
 */
public with sharing class FindServiceSlotsAction {

    private static final Integer DEFAULT_DAYS_AHEAD = 14;
    private static final Integer MAX_DAYS_AHEAD = 90;

    public class Request {
        @InvocableVariable(
            label='Service Centre'
            description='The name of the service centre the user wants to visit, for example Pune West. Ask the user which centre they want rather than choosing one for them.'
            required=true)
        public String serviceCentre;

        @InvocableVariable(
            label='Days Ahead'
            description='How many days from today to search. Leave blank for the default of 14 days. Use a larger number only when the user asks to look further out.')
        public Integer daysAhead;
    }

    public class Response {
        @InvocableVariable(label='Slot Count' description='How many free slots were found.')
        public Integer slotCount;

        @InvocableVariable(label='Slots Summary' description='A ready-to-read list of the free slots with their dates, times and slot references. Relay it as written. Do not invent slots that are not in this list.')
        public String slotsSummary;

        @InvocableVariable(label='Slot Ids' description='Internal record ids of the free slots, in the same order as the summary. Pass the chosen one to Book Service Appointment.')
        public List<String> slotIds;
    }

    @InvocableMethod(
        label='Find Service Slots'
        description='Returns the free service appointment slots at a named service centre within a date window. Call this before booking. Never offer a time to the user that did not come back from this action.'
        category='Equipment Service')
    public static List<Response> run(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        for (Request r : requests) {
            Response resp = new Response();
            resp.slotIds = new List<String>();

            if (String.isBlank(r.serviceCentre)) {
                resp.slotCount = 0;
                resp.slotsSummary = 'No service centre was given, so no slots could be looked up. '
                    + 'Ask the user which service centre they want.';
                responses.add(resp);
                continue;
            }

            Integer days = (r.daysAhead == null || r.daysAhead <= 0)
                ? DEFAULT_DAYS_AHEAD
                : Math.min(r.daysAhead, MAX_DAYS_AHEAD);

            Datetime windowStart = Datetime.now();
            Datetime windowEnd = windowStart.addDays(days);

            List<Service_Slot__c> slots = ServiceSlotSelector.findAvailable(
                r.serviceCentre.trim(), windowStart, windowEnd, 10
            );

            resp.slotCount = slots.size();
            if (slots.isEmpty()) {
                resp.slotsSummary = 'There are no free slots at ' + r.serviceCentre.trim()
                    + ' in the next ' + days + ' days. Offer to look further ahead '
                    + 'or to try a different service centre.';
            } else {
                List<String> lines = new List<String>();
                for (Service_Slot__c s : slots) {
                    lines.add(s.Name + ': '
                        + s.Slot_Start__c.format('EEE d MMM yyyy, HH:mm')
                        + (String.isBlank(s.Technician_Name__c)
                            ? ''
                            : ' with ' + s.Technician_Name__c));
                    resp.slotIds.add(s.Id);
                }
                resp.slotsSummary = 'Free slots at ' + r.serviceCentre.trim() + ': '
                    + String.join(lines, '; ') + '.';
            }
            responses.add(resp);
        }
        return responses;
    }
}
