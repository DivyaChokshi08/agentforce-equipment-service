@IsTest
private class EquipmentDashboardControllerTest {
    @IsTest
    static void returnsMachineRowsWithServiceStatus() {
        Machine__c machine = TestDataFactory.healthyMachine('DASH-TEST-001');

        Test.startTest();
        List<EquipmentDashboardController.MachineRow> rows =
            EquipmentDashboardController.getMachines();
        Test.stopTest();

        System.assertEquals(1, rows.size(), 'The dashboard should return the visible test machine.');
        System.assertEquals(machine.Id, rows[0].id);
        System.assertEquals('DASH-TEST-001', rows[0].serialNumber);
        System.assertEquals('3CX Backhoe Loader', rows[0].model);
        System.assertEquals(Decimal.valueOf('300.0'), rows[0].hoursUntilNextService);
        System.assertEquals(false, rows[0].serviceOverdue);
        System.assertEquals(false, rows[0].serviceDueSoon);
        System.assertEquals(true, rows[0].underWarranty);
    }
}
