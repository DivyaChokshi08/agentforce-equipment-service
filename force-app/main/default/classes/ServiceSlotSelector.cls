/**
 * Query layer for Service_Slot__c.
 */
public inherited sharing class ServiceSlotSelector {

    private static final Integer MAX_ROWS = 200;

    public static List<Service_Slot__c> findAvailable(
        String serviceCentre,
        Datetime windowStart,
        Datetime windowEnd,
        Integer rowLimit
    ) {
        Integer effectiveLimit = (rowLimit == null || rowLimit <= 0 || rowLimit > MAX_ROWS)
            ? 10
            : rowLimit;

        return [
            SELECT Id, Name, Service_Centre__c, Slot_Start__c, Slot_End__c, Technician_Name__c
            FROM Service_Slot__c
            WHERE Is_Booked__c = false
              AND Service_Centre__c = :serviceCentre
              AND Slot_Start__c >= :windowStart
              AND Slot_Start__c <= :windowEnd
            WITH USER_MODE
            ORDER BY Slot_Start__c ASC
            LIMIT :effectiveLimit
        ];
    }

    /**
     * Row lock for the booking transaction. FOR UPDATE is deliberately not
     * combined with USER_MODE: the caller has already read the slot in user
     * mode, and this query exists only to serialise concurrent bookings so two
     * agent sessions cannot claim the same slot.
     */
    public static Map<Id, Service_Slot__c> lockByIds(Set<Id> slotIds) {
        return new Map<Id, Service_Slot__c>([
            SELECT Id, Service_Centre__c, Slot_Start__c, Slot_End__c, Is_Booked__c
            FROM Service_Slot__c
            WHERE Id IN :slotIds
            LIMIT :MAX_ROWS
            FOR UPDATE
        ]);
    }
}
