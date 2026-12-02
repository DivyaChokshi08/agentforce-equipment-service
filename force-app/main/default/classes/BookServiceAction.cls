/**
 * Agentforce action: book one service slot.
 *
 * This is the only write action in the set. It is written to fail loudly and
 * in plain language, because the agent will relay whatever comes back, and a
 * half-confirmed booking is worse than a refused one.
 */
public with sharing class BookServiceAction {

    public class Request {
        @InvocableVariable(
            label='Machine Serial Number'
            description='The serial number of the machine being booked in. Confirm it with the user before calling this action.'
            required=true)
        public String serialNumber;

        @InvocableVariable(
            label='Slot Id'
            description='The id of the chosen slot, taken from the Slot Ids returned by Find Service Slots. Never construct this value yourself.'
            required=true)
        public String slotId;

        @InvocableVariable(
            label='Notes'
            description='Anything the user said about the fault or the work needed. Optional.')
        public String notes;
    }

    public class Response {
        @InvocableVariable(label='Success' description='True only when the booking was actually saved.')
        public Boolean success;

        @InvocableVariable(label='Message' description='A complete sentence confirming the booking, or explaining why it could not be made. Relay it as written. If Success is false, do not tell the user the booking was made.')
        public String message;

        @InvocableVariable(label='Booking Reference' description='The booking reference, for example SB-00042. Blank when the booking failed.')
        public String bookingReference;
    }

    @InvocableMethod(
        label='Book Service Appointment'
        description='Books one free service slot for one machine and returns the booking reference. Only call this after the user has confirmed both the machine and the specific slot. The slot id must come from Find Service Slots.'
        category='Equipment Service')
    public static List<Response> run(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        for (Request r : requests) {
            Response resp = new Response();
            resp.success = false;
            try {
                if (String.isBlank(r.serialNumber) || String.isBlank(r.slotId)) {
                    throw new AgentActionException(
                        'Both the machine serial number and the chosen slot are needed before a booking can be made.');
                }

                Id slotRecordId;
                try {
                    slotRecordId = Id.valueOf(r.slotId.trim());
                } catch (Exception e) {
                    throw new AgentActionException(
                        'That slot reference is not valid. Look the slots up again and use one from that list.');
                }

                List<Machine__c> machines = MachineSelector.findBySerialNumbers(
                    new Set<String>{ r.serialNumber.trim() });
                if (machines.isEmpty()) {
                    throw new AgentActionException(
                        'No machine with that serial number was found, so nothing was booked.');
                }

                Service_Booking__c booking = MachineServiceService.book(
                    machines[0].Id, slotRecordId, r.notes);

                resp.success = true;
                resp.bookingReference = booking.Name;
                resp.message = 'Booking ' + booking.Name + ' is confirmed for machine '
                    + booking.Machine__r.Serial_Number__c + ' at '
                    + booking.Service_Slot__r.Service_Centre__c + ' on '
                    + booking.Service_Slot__r.Slot_Start__c.format('EEE d MMM yyyy, HH:mm') + '.';

            } catch (AgentActionException e) {
                // Expected, user-facing: the message is already safe to relay.
                resp.message = e.getMessage();
            } catch (Exception e) {
                // Unexpected: log the detail, tell the user nothing about it.
                System.debug(LoggingLevel.ERROR, 'BookServiceAction failed: ' + e.getMessage()
                    + ' / ' + e.getStackTraceString());
                resp.message = 'The booking could not be saved because of a system error. '
                    + 'Nothing has been changed. Ask the user to try again shortly.';
            }
            responses.add(resp);
        }
        return responses;
    }
}
