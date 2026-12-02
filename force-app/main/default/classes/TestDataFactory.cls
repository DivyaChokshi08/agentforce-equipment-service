@IsTest
public class TestDataFactory {

    public static Account customer(String name) {
        Account a = new Account(Name = name);
        insert a;
        return a;
    }

    public static Machine__c machine(
        String serial,
        Decimal hoursRun,
        Decimal hoursAtLastService,
        Decimal interval,
        Date warrantyEnd,
        Id customerId
    ) {
        Machine__c m = new Machine__c(
            Name = serial,
            Serial_Number__c = serial,
            Model__c = '3CX Backhoe Loader',
            Hours_Run__c = hoursRun,
            Hours_At_Last_Service__c = hoursAtLastService,
            Service_Interval_Hours__c = interval,
            Last_Service_Date__c = Date.today().addMonths(-6),
            Warranty_End_Date__c = warrantyEnd,
            Customer__c = customerId
        );
        insert m;
        return m;
    }

    /** A healthy machine 300 hours away from its next service, in warranty. */
    public static Machine__c healthyMachine(String serial) {
        Account a = customer('Test Customer ' + serial);
        return machine(serial, 1200, 1000, 500, Date.today().addYears(1), a.Id);
    }

    public static List<Service_Slot__c> slots(String centre, Integer count, Integer daysOut) {
        List<Service_Slot__c> result = new List<Service_Slot__c>();
        Datetime base = Datetime.now().addDays(daysOut);
        for (Integer i = 0; i < count; i++) {
            Datetime start = base.addHours(i);
            result.add(new Service_Slot__c(
                Name = centre + ' Slot ' + i,
                Service_Centre__c = centre,
                Slot_Start__c = start,
                Slot_End__c = start.addHours(1),
                Is_Booked__c = false,
                Technician_Name__c = 'Tech ' + i
            ));
        }
        insert result;
        return result;
    }
}
