@IsTest
private class MachineServiceBookingTest {

    @TestSetup
    static void setup() {
        TestDataFactory.healthyMachine('SN-BOOK-1');
        TestDataFactory.slots('Pune West', 3, 2);
    }

    private static Machine__c machine() {
        return [SELECT Id FROM Machine__c WHERE Serial_Number__c = 'SN-BOOK-1' LIMIT 1];
    }

    private static Service_Slot__c firstSlot() {
        return [SELECT Id, Is_Booked__c FROM Service_Slot__c ORDER BY Slot_Start__c ASC LIMIT 1];
    }

    @IsTest
    static void bookingCreatesRecordAndMarksSlotTaken() {
        Service_Slot__c slot = firstSlot();

        Test.startTest();
        Service_Booking__c booking = MachineServiceService.book(machine().Id, slot.Id, 'Hydraulic leak');
        Test.stopTest();

        Assert.isNotNull(booking.Id, 'A booking record should be created');
        Assert.areEqual('Confirmed', booking.Status__c, 'A saved booking is confirmed');
        Assert.isTrue(booking.Name.startsWith('SB-'), 'The booking should carry an auto number reference');

        Service_Slot__c after = [SELECT Is_Booked__c FROM Service_Slot__c WHERE Id = :slot.Id];
        Assert.isTrue(after.Is_Booked__c, 'The slot must be marked booked so nobody else takes it');
    }

    @IsTest
    static void doubleBookingIsRefused() {
        Service_Slot__c slot = firstSlot();
        MachineServiceService.book(machine().Id, slot.Id, null);

        Test.startTest();
        try {
            MachineServiceService.book(machine().Id, slot.Id, null);
            Assert.fail('Booking an already booked slot should throw');
        } catch (AgentActionException e) {
            Assert.isTrue(e.getMessage().contains('just been taken'),
                'The message should tell the user to pick another slot');
        }
        Test.stopTest();
    }

    @IsTest
    static void pastSlotIsRefused() {
        Service_Slot__c past = new Service_Slot__c(
            Name = 'Old slot',
            Service_Centre__c = 'Pune West',
            Slot_Start__c = Datetime.now().addDays(-1),
            Slot_End__c = Datetime.now().addDays(-1).addHours(1)
        );
        insert past;

        try {
            MachineServiceService.book(machine().Id, past.Id, null);
            Assert.fail('A slot in the past should not be bookable');
        } catch (AgentActionException e) {
            Assert.isTrue(e.getMessage().contains('in the past'), 'The reason should be stated plainly');
        }
    }

    @IsTest
    static void missingArgumentsAreRefused() {
        try {
            MachineServiceService.book(null, firstSlot().Id, null);
            Assert.fail('A null machine should be refused');
        } catch (AgentActionException e) {
            Assert.isTrue(e.getMessage().contains('both needed'), 'Should say what is missing');
        }
    }

    @IsTest
    static void deletedSlotIsRefused() {
        Service_Slot__c slot = firstSlot();
        Id slotId = slot.Id;
        delete slot;

        try {
            MachineServiceService.book(machine().Id, slotId, null);
            Assert.fail('A deleted slot should be refused');
        } catch (AgentActionException e) {
            Assert.isTrue(e.getMessage().contains('no longer exists'), 'Should say the slot is gone');
        }
    }
}
