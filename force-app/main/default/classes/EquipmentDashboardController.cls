/**
 * Read-only dashboard facade for the equipment service LWC.
 * Uses user-mode SOQL and the existing domain service for service calculations.
 */
public with sharing class EquipmentDashboardController {
    public class MachineRow {
        @AuraEnabled public Id id { get; set; }
        @AuraEnabled public String serialNumber { get; set; }
        @AuraEnabled public String model { get; set; }
        @AuraEnabled public String customerName { get; set; }
        @AuraEnabled public Decimal hoursRun { get; set; }
        @AuraEnabled public Decimal hoursUntilNextService { get; set; }
        @AuraEnabled public Boolean serviceOverdue { get; set; }
        @AuraEnabled public Boolean serviceDueSoon { get; set; }
        @AuraEnabled public Boolean underWarranty { get; set; }
        @AuraEnabled public Date warrantyEndDate { get; set; }
        @AuraEnabled public Date lastServiceDate { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<MachineRow> getMachines() {
        List<Machine__c> machines = [
            SELECT Id, Serial_Number__c, Model__c, Customer__r.Name,
                   Hours_Run__c, Last_Service_Date__c, Warranty_End_Date__c
            FROM Machine__c
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT 100
        ];

        Set<String> serials = new Set<String>();
        for (Machine__c machine : machines) {
            if (!String.isBlank(machine.Serial_Number__c)) {
                serials.add(machine.Serial_Number__c);
            }
        }
        Map<String, MachineServiceService.MachineStatus> statuses =
            MachineServiceService.buildStatuses(serials);

        List<MachineRow> rows = new List<MachineRow>();
        for (Machine__c machine : machines) {
            MachineRow row = new MachineRow();
            row.id = machine.Id;
            row.serialNumber = machine.Serial_Number__c;
            row.model = machine.Model__c;
            row.customerName = machine.Customer__r == null ? null : machine.Customer__r.Name;
            row.hoursRun = machine.Hours_Run__c;
            row.lastServiceDate = machine.Last_Service_Date__c;
            row.warrantyEndDate = machine.Warranty_End_Date__c;\n            row.underWarranty = machine.Warranty_End_Date__c != null\n                && machine.Warranty_End_Date__c >= Date.today();

            MachineServiceService.MachineStatus status = statuses.get(machine.Serial_Number__c);
            if (status != null) {
                row.hoursUntilNextService = status.hoursUntilNextService;
                row.serviceOverdue = status.serviceOverdue;
                row.serviceDueSoon = status.serviceDueSoon;
                row.underWarranty = status.underWarranty;
            }
            rows.add(row);
        }
        return rows;
    }
}
