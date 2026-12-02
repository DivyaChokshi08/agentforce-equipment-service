@IsTest
private class MachineServiceServiceTest {

    @TestSetup
    static void setup() {
        Account a = TestDataFactory.customer('Patil Earthmovers');
        // 1200 hours run, serviced at 1000, 500 hour interval -> 300 hours to go
        TestDataFactory.machine('SN-HEALTHY', 1200, 1000, 500, Date.today().addYears(1), a.Id);
        // 1650 run, serviced at 1000, 500 interval -> 150 hours overdue
        TestDataFactory.machine('SN-OVERDUE', 1650, 1000, 500, Date.today().addDays(-30), a.Id);
        // 1480 run, serviced at 1000, 500 interval -> 20 hours to go, due soon
        TestDataFactory.machine('SN-DUESOON', 1480, 1000, 500, Date.today().addYears(1), a.Id);
        // no hour reading at all
        TestDataFactory.machine('SN-NODATA', null, null, 500, null, a.Id);
    }

    @IsTest
    static void healthyMachineIsNotDue() {
        Map<String, MachineServiceService.MachineStatus> result =
            MachineServiceService.buildStatuses(new Set<String>{ 'SN-HEALTHY' });

        MachineServiceService.MachineStatus s = result.get('SN-HEALTHY');
        Assert.isNotNull(s, 'The healthy machine should be returned');
        Assert.areEqual(300, s.hoursUntilNextService.intValue(), 'Should be 300 hours from the next service');
        Assert.isFalse(s.serviceOverdue, 'Should not be overdue');
        Assert.isFalse(s.serviceDueSoon, 'Should not be due soon at 300 hours');
        Assert.isTrue(s.underWarranty, 'Warranty runs for another year');
    }

    @IsTest
    static void overdueMachineIsFlagged() {
        MachineServiceService.MachineStatus s =
            MachineServiceService.buildStatuses(new Set<String>{ 'SN-OVERDUE' }).get('SN-OVERDUE');

        Assert.areEqual(-150, s.hoursUntilNextService.intValue(), 'Should be 150 hours past due');
        Assert.isTrue(s.serviceOverdue, 'Should be flagged overdue');
        Assert.isTrue(
            MachineServiceService.describe(s).contains('overdue by 150.0 engine hours'),
            'The summary should state how far overdue it is'
        );
    }

    @IsTest
    static void dueSoonIsDistinctFromOverdue() {
        MachineServiceService.MachineStatus s =
            MachineServiceService.buildStatuses(new Set<String>{ 'SN-DUESOON' }).get('SN-DUESOON');

        Assert.isFalse(s.serviceOverdue, 'Not yet overdue at 20 hours remaining');
        Assert.isTrue(s.serviceDueSoon, 'Should be flagged due soon inside the 50 hour window');
    }

    @IsTest
    static void missingReadingsReturnNullNotZero() {
        MachineServiceService.MachineStatus s =
            MachineServiceService.buildStatuses(new Set<String>{ 'SN-NODATA' }).get('SN-NODATA');

        Assert.isNull(s.hoursUntilNextService,
            'With no hour reading the answer is unknown, not zero');
        Assert.isFalse(s.serviceOverdue,
            'An unknown reading must never be reported as overdue');
        Assert.isTrue(
            MachineServiceService.describe(s).contains('not enough service data'),
            'The summary must say the data is missing rather than guess'
        );
        Assert.isTrue(
            MachineServiceService.describe(s).contains('No warranty end date'),
            'A missing warranty date must be stated, not assumed'
        );
    }

    @IsTest
    static void unknownSerialIsAbsentFromTheMap() {
        Map<String, MachineServiceService.MachineStatus> result =
            MachineServiceService.buildStatuses(new Set<String>{ 'SN-DOES-NOT-EXIST' });
        Assert.isTrue(result.isEmpty(), 'An unknown serial should return nothing at all');
    }

    @IsTest
    static void emptyInputDoesNotQuery() {
        Test.startTest();
        Map<String, MachineServiceService.MachineStatus> result =
            MachineServiceService.buildStatuses(new Set<String>());
        Integer queries = Limits.getQueries();
        Test.stopTest();

        Assert.isTrue(result.isEmpty(), 'Empty input returns an empty map');
        Assert.areEqual(0, queries, 'An empty input must not burn a SOQL query');
    }

    @IsTest
    static void bulkLookupUsesOneQuery() {
        List<Machine__c> extra = new List<Machine__c>();
        Account a = [SELECT Id FROM Account LIMIT 1];
        for (Integer i = 0; i < 150; i++) {
            extra.add(new Machine__c(
                Name = 'BULK-' + i,
                Serial_Number__c = 'BULK-' + i,
                Hours_Run__c = 1200,
                Hours_At_Last_Service__c = 1000,
                Service_Interval_Hours__c = 500,
                Customer__c = a.Id
            ));
        }
        insert extra;

        Set<String> serials = new Set<String>();
        for (Machine__c m : extra) {
            serials.add(m.Serial_Number__c);
        }

        Test.startTest();
        Integer before = Limits.getQueries();
        Map<String, MachineServiceService.MachineStatus> result =
            MachineServiceService.buildStatuses(serials);
        Integer used = Limits.getQueries() - before;
        Test.stopTest();

        Assert.areEqual(150, result.size(), 'All 150 machines should come back');
        Assert.areEqual(1, used, 'A bulk lookup must stay at a single SOQL query');
    }
}
