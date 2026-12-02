@IsTest
private class FindServiceSlotsActionTest {

    @TestSetup
    static void setup() {
        TestDataFactory.slots('Pune West', 4, 3);
        TestDataFactory.slots('Nashik', 2, 3);
    }

    private static FindServiceSlotsAction.Request req(String centre, Integer days) {
        FindServiceSlotsAction.Request r = new FindServiceSlotsAction.Request();
        r.serviceCentre = centre;
        r.daysAhead = days;
        return r;
    }

    @IsTest
    static void returnsOnlyTheRequestedCentre() {
        List<FindServiceSlotsAction.Response> out =
            FindServiceSlotsAction.run(new List<FindServiceSlotsAction.Request>{ req('Pune West', null) });

        Assert.areEqual(4, out[0].slotCount, 'Only the four Pune West slots should come back');
        Assert.areEqual(4, out[0].slotIds.size(), 'Every listed slot needs an id to book with');
        Assert.isFalse(out[0].slotsSummary.contains('Nashik'),
            'Another centre must never leak into the answer');
    }

    @IsTest
    static void bookedSlotsAreExcluded() {
        List<Service_Slot__c> pune = [
            SELECT Id, Is_Booked__c FROM Service_Slot__c WHERE Service_Centre__c = 'Pune West'
        ];
        pune[0].Is_Booked__c = true;
        update pune[0];

        List<FindServiceSlotsAction.Response> out =
            FindServiceSlotsAction.run(new List<FindServiceSlotsAction.Request>{ req('Pune West', null) });

        Assert.areEqual(3, out[0].slotCount, 'A booked slot must not be offered again');
    }

    @IsTest
    static void slotsOutsideTheWindowAreExcluded() {
        // The setup slots are 3 days out, so a 1 day window should find none.
        List<FindServiceSlotsAction.Response> out =
            FindServiceSlotsAction.run(new List<FindServiceSlotsAction.Request>{ req('Pune West', 1) });

        Assert.areEqual(0, out[0].slotCount, 'Nothing falls inside a one day window');
        Assert.isTrue(out[0].slotsSummary.contains('no free slots'),
            'The agent should be told there is nothing, in words');
        Assert.isTrue(out[0].slotsSummary.contains('different service centre'),
            'The agent should be given a next move');
    }

    @IsTest
    static void blankCentreAsksTheUserInsteadOfGuessing() {
        List<FindServiceSlotsAction.Response> out =
            FindServiceSlotsAction.run(new List<FindServiceSlotsAction.Request>{ req('   ', null) });

        Assert.areEqual(0, out[0].slotCount, 'No centre means no slots');
        Assert.isTrue(out[0].slotsSummary.contains('Ask the user which service centre'),
            'The agent must ask rather than pick a centre on the user behalf');
    }

    @IsTest
    static void daysAheadIsCapped() {
        List<FindServiceSlotsAction.Response> out =
            FindServiceSlotsAction.run(new List<FindServiceSlotsAction.Request>{ req('Pune West', 9999) });
        Assert.areEqual(4, out[0].slotCount,
            'An absurd window is capped rather than refused, and still returns real slots');
    }

    @IsTest
    static void nullInputReturnsEmptyList() {
        Assert.areEqual(0, FindServiceSlotsAction.run(null).size(), 'Null input returns no responses');
    }
}
