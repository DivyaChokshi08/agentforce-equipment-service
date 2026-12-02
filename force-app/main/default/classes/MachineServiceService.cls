/**
 * Domain logic for machine servicing. Deliberately free of @InvocableMethod
 * plumbing so it can be reused by LWC controllers, Flow and REST without
 * change, and unit tested without an agent in the loop.
 */
public with sharing class MachineServiceService {

    /** Grace period: a machine is "due soon" inside this many engine hours. */
    @TestVisible
    private static final Decimal DUE_SOON_HOURS = 50;

    public class MachineStatus {
        public String serialNumber;
        public String model;
        public String customerName;
        public Decimal hoursRun;
        public Decimal hoursUntilNextService;
        public Boolean serviceOverdue;
        public Boolean serviceDueSoon;
        public Boolean underWarranty;
        public Date warrantyEndDate;
        public Date lastServiceDate;
    }

    /**
     * Builds a status view for each serial number found. Serial numbers with no
     * matching machine are simply absent from the map; the caller decides how to
     * report that, because "not found" is a conversational answer, not an error.
     */
    public static Map<String, MachineStatus> buildStatuses(Set<String> serialNumbers) {
        Map<String, MachineStatus> result = new Map<String, MachineStatus>();

        for (Machine__c m : MachineSelector.findBySerialNumbers(serialNumbers)) {
            MachineStatus s = new MachineStatus();
            s.serialNumber = m.Serial_Number__c;
            s.model = m.Model__c;
            s.customerName = (m.Customer__c == null) ? null : m.Customer__r.Name;
            s.hoursRun = m.Hours_Run__c;
            s.lastServiceDate = m.Last_Service_Date__c;
            s.warrantyEndDate = m.Warranty_End_Date__c;
            s.underWarranty = m.Warranty_End_Date__c != null
                && m.Warranty_End_Date__c >= Date.today();

            s.hoursUntilNextService = hoursUntilNextService(m);
            s.serviceOverdue = s.hoursUntilNextService != null && s.hoursUntilNextService <= 0;
            s.serviceDueSoon = s.hoursUntilNextService != null
                && s.hoursUntilNextService > 0
                && s.hoursUntilNextService <= DUE_SOON_HOURS;

            result.put(m.Serial_Number__c, s);
        }
        return result;
    }

    /**
     * Null when the machine has not recorded enough data to say. Returning null
     * rather than 0 matters: the agent must say "I don't have the readings"
     * instead of "a service is due now".
     */
    @TestVisible
    private static Decimal hoursUntilNextService(Machine__c m) {
        if (m.Hours_Run__c == null || m.Service_Interval_Hours__c == null
            || m.Service_Interval_Hours__c <= 0) {
            return null;
        }
        Decimal baseline = (m.Hours_At_Last_Service__c == null) ? 0 : m.Hours_At_Last_Service__c;
        Decimal nextDueAt = baseline + m.Service_Interval_Hours__c;
        return (nextDueAt - m.Hours_Run__c).setScale(1);
    }

    /**
     * Renders a status as one short paragraph for the agent to relay.
     *
     * The action returns this alongside the structured fields on purpose. Left
     * to compose prose from raw numbers, the model invents context ("that's
     * well overdue, you should stop using it"). Giving it a sentence that is
     * already correct means its job is to relay, not to reason about
     * maintenance policy it knows nothing about.
     */
    public static String describe(MachineStatus s) {
        List<String> parts = new List<String>();
        parts.add('Machine ' + s.serialNumber
            + (String.isBlank(s.model) ? '' : ' (' + s.model + ')')
            + (String.isBlank(s.customerName) ? '' : ', owned by ' + s.customerName)
            + '.');

        if (s.hoursRun == null) {
            parts.add('No engine hour reading has been recorded.');
        } else {
            parts.add('Engine hours: ' + s.hoursRun.setScale(1) + '.');
        }

        if (s.hoursUntilNextService == null) {
            parts.add('There is not enough service data on record to work out when the next service is due.');
        } else if (s.serviceOverdue) {
            parts.add('The next service is overdue by '
                + s.hoursUntilNextService.abs().setScale(1) + ' engine hours.');
        } else if (s.serviceDueSoon) {
            parts.add('The next service is due in '
                + s.hoursUntilNextService.setScale(1) + ' engine hours.');
        } else {
            parts.add('The next service is due in '
                + s.hoursUntilNextService.setScale(1) + ' engine hours, so nothing is needed yet.');
        }

        if (s.underWarranty) {
            parts.add('It is under warranty until ' + String.valueOf(s.warrantyEndDate) + '.');
        } else if (s.warrantyEndDate != null) {
            parts.add('Warranty expired on ' + String.valueOf(s.warrantyEndDate) + '.');
        } else {
            parts.add('No warranty end date is recorded.');
        }
        return String.join(parts, ' ');
    }

    /**
     * Books one slot for one machine.
     *
     * Runs as a single transaction with a row lock on the slot, so two agent
     * sessions racing for the last Friday slot cannot both succeed.
     */
    public static Service_Booking__c book(Id machineId, Id slotId, String notes) {
        if (machineId == null || slotId == null) {
            throw new AgentActionException('A machine and a slot are both needed to make a booking.');
        }

        Map<Id, Machine__c> machines = MachineSelector.findByIds(new Set<Id>{ machineId });
        if (!machines.containsKey(machineId)) {
            throw new AgentActionException('That machine could not be found, or you do not have access to it.');
        }

        Map<Id, Service_Slot__c> locked = ServiceSlotSelector.lockByIds(new Set<Id>{ slotId });
        Service_Slot__c slot = locked.get(slotId);
        if (slot == null) {
            throw new AgentActionException('That service slot no longer exists.');
        }
        if (slot.Is_Booked__c) {
            throw new AgentActionException('That slot has just been taken by someone else. Please pick another one.');
        }
        if (slot.Slot_Start__c < Datetime.now()) {
            throw new AgentActionException('That slot is in the past and cannot be booked.');
        }

        Service_Booking__c booking = new Service_Booking__c(
            Machine__c = machineId,
            Service_Slot__c = slotId,
            Status__c = 'Confirmed',
            Notes__c = notes
        );
        insert as user booking;

        slot.Is_Booked__c = true;
        update as user slot;

        return [
            SELECT Id, Name, Status__c, Service_Slot__r.Slot_Start__c,
                   Service_Slot__r.Service_Centre__c, Machine__r.Serial_Number__c
            FROM Service_Booking__c
            WHERE Id = :booking.Id
            WITH USER_MODE
            LIMIT 1
        ];
    }
}
