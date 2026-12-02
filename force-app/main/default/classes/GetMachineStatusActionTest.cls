@IsTest
private class GetMachineStatusActionTest {

    @TestSetup
    static void setup() {
        TestDataFactory.healthyMachine('SN-ACTION-1');
    }

    private static GetMachineStatusAction.Request req(String serial) {
        GetMachineStatusAction.Request r = new GetMachineStatusAction.Request();
        r.serialNumber = serial;
        return r;
    }

    @IsTest
    static void knownSerialReturnsSummary() {
        List<GetMachineStatusAction.Response> out =
            GetMachineStatusAction.run(new List<GetMachineStatusAction.Request>{ req('SN-ACTION-1') });

        Assert.areEqual(1, out.size(), 'One request, one response');
        Assert.isTrue(out[0].found, 'The machine exists');
        Assert.isTrue(out[0].statusSummary.contains('SN-ACTION-1'),
            'The summary should name the machine');
        Assert.areEqual(300, out[0].hoursUntilNextService.intValue(), 'Structured value should match');
    }

    @IsTest
    static void serialIsTrimmedBeforeLookup() {
        List<GetMachineStatusAction.Response> out =
            GetMachineStatusAction.run(new List<GetMachineStatusAction.Request>{ req('  SN-ACTION-1  ') });
        Assert.isTrue(out[0].found, 'Whitespace from the transcript must not break the lookup');
    }

    @IsTest
    static void unknownSerialTellsTheAgentWhatToDo() {
        List<GetMachineStatusAction.Response> out =
            GetMachineStatusAction.run(new List<GetMachineStatusAction.Request>{ req('SN-NOPE') });

        Assert.isFalse(out[0].found, 'Nothing should be found');
        Assert.isTrue(out[0].statusSummary.contains('check the number'),
            'The response should steer the agent to ask again rather than guess');
        Assert.isNull(out[0].serviceOverdue,
            'No machine means no service verdict, not a false one');
    }

    @IsTest
    static void blankSerialIsHandled() {
        List<GetMachineStatusAction.Response> out =
            GetMachineStatusAction.run(new List<GetMachineStatusAction.Request>{ req('   ') });
        Assert.isFalse(out[0].found, 'A blank serial finds nothing');
    }

    @IsTest
    static void nullAndEmptyInputReturnEmptyList() {
        Assert.areEqual(0, GetMachineStatusAction.run(null).size(), 'Null input returns no responses');
        Assert.areEqual(0,
            GetMachineStatusAction.run(new List<GetMachineStatusAction.Request>()).size(),
            'Empty input returns no responses');
    }

    @IsTest
    static void responsesMatchRequestsOneForOne() {
        List<GetMachineStatusAction.Request> requests = new List<GetMachineStatusAction.Request>{
            req('SN-ACTION-1'), req('SN-NOPE'), req('SN-ACTION-1')
        };

        Test.startTest();
        Integer before = Limits.getQueries();
        List<GetMachineStatusAction.Response> out = GetMachineStatusAction.run(requests);
        Integer used = Limits.getQueries() - before;
        Test.stopTest();

        Assert.areEqual(3, out.size(), 'Order and count must line up with the requests');
        Assert.isTrue(out[0].found, 'First is known');
        Assert.isFalse(out[1].found, 'Second is unknown');
        Assert.isTrue(out[2].found, 'Third is known');
        Assert.areEqual(1, used, 'Three requests should still be one query');
    }
}
