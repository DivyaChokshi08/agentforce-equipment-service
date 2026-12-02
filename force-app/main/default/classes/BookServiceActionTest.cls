@IsTest
private class BookServiceActionTest {

    @TestSetup
    static void setup() {
        TestDataFactory.healthyMachine('SN-BK-1');
        TestDataFactory.slots('Pune West', 2, 5);
    }

    private static BookServiceAction.Request req(String serial, String slotId) {
        BookServiceAction.Request r = new BookServiceAction.Request();
        r.serialNumber = serial;
        r.slotId = slotId;
        r.notes = 'Noise from the boom';
        return r;
    }

    private static Id firstSlotId() {
        return [SELECT Id FROM Service_Slot__c ORDER BY Slot_Start__c ASC LIMIT 1].Id;
    }

    @IsTest
    static void happyPathConfirmsWithReference() {
        List<BookServiceAction.Response> out =
            BookServiceAction.run(new List<BookServiceAction.Request>{ req('SN-BK-1', firstSlotId()) });

        Assert.isTrue(out[0].success, 'The booking should succeed');
        Assert.isTrue(out[0].bookingReference.startsWith('SB-'), 'A reference should be returned');
        Assert.isTrue(out[0].message.contains('confirmed'), 'The message should confirm it');
        Assert.isTrue(out[0].message.contains('Pune West'), 'The message should name the centre');
    }

    @IsTest
    static void malformedSlotIdFailsCleanly() {
        List<BookServiceAction.Response> out =
            BookServiceAction.run(new List<BookServiceAction.Request>{ req('SN-BK-1', 'not-an-id') });

        Assert.isFalse(out[0].success, 'A bad id must not book anything');
        Assert.isTrue(out[0].message.contains('not valid'), 'The agent should be told to look the slots up again');
        Assert.isNull(out[0].bookingReference, 'No reference on failure');
        Assert.areEqual(0, [SELECT COUNT() FROM Service_Booking__c], 'Nothing should be written');
    }

    @IsTest
    static void unknownMachineFailsCleanly() {
        List<BookServiceAction.Response> out =
            BookServiceAction.run(new List<BookServiceAction.Request>{ req('SN-NOPE', firstSlotId()) });

        Assert.isFalse(out[0].success, 'An unknown machine must not book');
        Assert.isTrue(out[0].message.contains('nothing was booked'),
            'The agent must be told explicitly that nothing happened');
        Assert.areEqual(0, [SELECT COUNT() FROM Service_Booking__c], 'Nothing should be written');
    }

    @IsTest
    static void missingFieldsFailCleanly() {
        List<BookServiceAction.Response> out =
            BookServiceAction.run(new List<BookServiceAction.Request>{ req(null, null) });

        Assert.isFalse(out[0].success, 'Missing inputs must not book');
        Assert.isTrue(out[0].message.contains('needed'), 'The message should say what is missing');
    }

    @IsTest
    static void secondBookingOfSameSlotIsRefused() {
        Id slotId = firstSlotId();
        BookServiceAction.run(new List<BookServiceAction.Request>{ req('SN-BK-1', slotId) });

        List<BookServiceAction.Response> out =
            BookServiceAction.run(new List<BookServiceAction.Request>{ req('SN-BK-1', slotId) });

        Assert.isFalse(out[0].success, 'The slot is gone');
        Assert.isTrue(out[0].message.contains('pick another'), 'The agent should offer another slot');
        Assert.areEqual(1, [SELECT COUNT() FROM Service_Booking__c], 'Only the first booking exists');
    }

    @IsTest
    static void nullInputReturnsEmptyList() {
        Assert.areEqual(0, BookServiceAction.run(null).size(), 'Null input returns no responses');
    }
}
