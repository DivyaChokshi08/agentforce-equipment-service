@IsTest
private class VehicleIntelligenceActionTest {
    @IsTest
    static void evaluatesConfiguredServiceAndWarrantyRules() {
        VehicleIntelligenceAction.Request request = new VehicleIntelligenceAction.Request();
        request.vehicleReference = 'VEH-1001';
        request.serviceHoursRemaining = 20;
        request.warrantyDaysRemaining = 12;

        Test.startTest();
        List<VehicleIntelligenceAction.Response> results =
            VehicleIntelligenceAction.evaluate(new List<VehicleIntelligenceAction.Request>{ request });
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals('VEH-1001', results[0].vehicleReference);
        System.assertEquals(2, results[0].alertCount);
        System.assertEquals(true, results[0].hasCriticalAlert);
        System.assert(results[0].summary.toLowerCase().contains('service'));
        System.assert(results[0].summary.toLowerCase().contains('warranty'));
    }

    @IsTest
    static void doesNotInventAlertsWhenFactsAreMissing() {
        VehicleIntelligenceAction.Request request = new VehicleIntelligenceAction.Request();
        request.vehicleReference = 'VEH-1002';

        List<VehicleIntelligenceAction.Response> results =
            VehicleIntelligenceAction.evaluate(new List<VehicleIntelligenceAction.Request>{ request });

        System.assertEquals(0, results[0].alertCount);
        System.assertEquals(false, results[0].hasCriticalAlert);
        System.assert(results[0].summary.contains('No configured'));
    }

    @IsTest
    static void validatesVehicleReferenceAndHandlesBulkRequests() {
        VehicleIntelligenceAction.Request invalidRequest = new VehicleIntelligenceAction.Request();
        VehicleIntelligenceAction.Request validRequest = new VehicleIntelligenceAction.Request();
        validRequest.vehicleReference = 'VEH-1003';
        validRequest.serviceHoursRemaining = 200;
        validRequest.warrantyDaysRemaining = 200;

        List<VehicleIntelligenceAction.Response> results =
            VehicleIntelligenceAction.evaluate(
                new List<VehicleIntelligenceAction.Request>{ invalidRequest, validRequest }
            );

        System.assertEquals(2, results.size());
        System.assert(results[0].summary.contains('required'));
        System.assertEquals(0, results[1].alertCount);
    }

    @IsTest
    static void formatsThresholdAndPastDueBoundariesAccurately() {
        VehicleIntelligenceAction.Request boundaryRequest = new VehicleIntelligenceAction.Request();
        boundaryRequest.vehicleReference = 'VEH-BOUNDARY';
        boundaryRequest.serviceHoursRemaining = 50;
        boundaryRequest.warrantyDaysRemaining = 30;

        VehicleIntelligenceAction.Request pastDueRequest = new VehicleIntelligenceAction.Request();
        pastDueRequest.vehicleReference = 'VEH-PAST-DUE';
        pastDueRequest.serviceHoursRemaining = -12;
        pastDueRequest.warrantyDaysRemaining = -4;

        List<VehicleIntelligenceAction.Response> results =
            VehicleIntelligenceAction.evaluate(
                new List<VehicleIntelligenceAction.Request>{ boundaryRequest, pastDueRequest }
            );

        System.assertEquals(2, results[0].alertCount, 'Both configured inclusive thresholds should trigger.');
        System.assert(results[0].summary.contains('due in 50 engine hours'));
        System.assert(results[0].summary.contains('expires in 30 days'));

        System.assertEquals(2, results[1].alertCount);
        System.assert(results[1].summary.contains('overdue by 12 engine hours'));
        System.assert(results[1].summary.contains('expired 4 days ago'));
        System.assertEquals(true, results[1].hasCriticalAlert);
    }

}
