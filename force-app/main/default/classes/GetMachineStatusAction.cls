/**
 * Agentforce action: machine status lookup.
 *
 * Every label and description on this class is part of the prompt. The planner
 * reads them to decide whether to call this action and what to put in the
 * inputs, so they are written for a reader who has never seen the data model.
 */
public with sharing class GetMachineStatusAction {

    public class Request {
        @InvocableVariable(
            label='Machine Serial Number'
            description='The serial number stamped on the machine plate, for example JCB3CX-004512. Ask the user for it if they have not given one. Do not guess it from the model name or the customer name.'
            required=true)
        public String serialNumber;
    }

    public class Response {
        @InvocableVariable(label='Found' description='True when a machine with this serial number exists and the user can see it.')
        public Boolean found;

        @InvocableVariable(label='Status Summary' description='A complete, already correct sentence or two describing the machine. Relay this to the user as written. Do not add maintenance advice of your own.')
        public String statusSummary;

        @InvocableVariable(label='Service Overdue' description='True when the service interval has already been passed.')
        public Boolean serviceOverdue;

        @InvocableVariable(label='Under Warranty' description='True when the warranty end date is today or later.')
        public Boolean underWarranty;

        @InvocableVariable(label='Hours Until Next Service' description='Engine hours remaining before the next service. Negative when overdue. Blank when there is not enough data to calculate it.')
        public Decimal hoursUntilNextService;
    }

    @InvocableMethod(
        label='Get Machine Status'
        description='Looks up one machine by its serial number and returns its engine hours, how long until its next service, and whether it is still under warranty. Use this before offering to book a service, so the recommendation is based on the real record.'
        category='Equipment Service')
    public static List<Response> run(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        // Bulkified even though the planner calls one at a time today: the same
        // class is reusable from Flow and from a bulk LWC, and one query here
        // costs no more than one query per request would.
        Set<String> serials = new Set<String>();
        for (Request r : requests) {
            if (String.isNotBlank(r.serialNumber)) {
                serials.add(r.serialNumber.trim());
            }
        }

        Map<String, MachineServiceService.MachineStatus> statuses =
            MachineServiceService.buildStatuses(serials);

        for (Request r : requests) {
            Response resp = new Response();
            String key = String.isBlank(r.serialNumber) ? null : r.serialNumber.trim();
            MachineServiceService.MachineStatus s = (key == null) ? null : statuses.get(key);

            if (s == null) {
                resp.found = false;
                resp.statusSummary = 'No machine with that serial number was found. '
                    + 'Ask the user to check the number on the machine plate.';
            } else {
                resp.found = true;
                resp.statusSummary = MachineServiceService.describe(s);
                resp.serviceOverdue = s.serviceOverdue;
                resp.underWarranty = s.underWarranty;
                resp.hoursUntilNextService = s.hoursUntilNextService;
            }
            responses.add(resp);
        }
        return responses;
    }
}
