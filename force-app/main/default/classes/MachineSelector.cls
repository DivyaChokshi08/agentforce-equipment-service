/**
 * Query layer for Machine__c.
 *
 * `inherited sharing` so the caller decides the sharing context, and USER_MODE
 * so object and field permissions are enforced by the platform rather than by
 * hand-written checks. An agent runs as a real user; it must not see more than
 * that user can.
 */
public inherited sharing class MachineSelector {

    private static final Integer MAX_ROWS = 200;

    public static List<Machine__c> findBySerialNumbers(Set<String> serialNumbers) {
        if (serialNumbers == null || serialNumbers.isEmpty()) {
            return new List<Machine__c>();
        }
        return [
            SELECT Id, Name, Serial_Number__c, Model__c, Hours_Run__c,
                   Service_Interval_Hours__c, Hours_At_Last_Service__c,
                   Last_Service_Date__c, Warranty_End_Date__c,
                   Customer__c, Customer__r.Name
            FROM Machine__c
            WHERE Serial_Number__c IN :serialNumbers
            WITH USER_MODE
            LIMIT :MAX_ROWS
        ];
    }

    public static Map<Id, Machine__c> findByIds(Set<Id> machineIds) {
        if (machineIds == null || machineIds.isEmpty()) {
            return new Map<Id, Machine__c>();
        }
        return new Map<Id, Machine__c>([
            SELECT Id, Serial_Number__c, Model__c
            FROM Machine__c
            WHERE Id IN :machineIds
            WITH USER_MODE
            LIMIT :MAX_ROWS
        ]);
    }
}
