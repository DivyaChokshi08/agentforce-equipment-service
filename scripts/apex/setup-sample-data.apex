// Run with:
//   sf apex run --file scripts/apex/setup-sample-data.apex --target-org <alias>
//
// Creates three customers, six machines in different service states, and two
// weeks of free slots at two service centres, so the agent has something real
// to talk about during a demo.

delete [SELECT Id FROM Service_Booking__c];
delete [SELECT Id FROM Service_Slot__c];
delete [SELECT Id FROM Machine__c];

List<Account> customers = new List<Account>{
    new Account(Name = 'Patil Earthmovers'),
    new Account(Name = 'Konkan Infra Projects'),
    new Account(Name = 'Deccan Quarry Works')
};
insert customers;

List<Machine__c> machines = new List<Machine__c>{
    new Machine__c(Name = 'JCB3CX-004512', Serial_Number__c = 'JCB3CX-004512',
        Model__c = '3CX Backhoe Loader', Hours_Run__c = 1180, Hours_At_Last_Service__c = 1000,
        Service_Interval_Hours__c = 500, Last_Service_Date__c = Date.today().addMonths(-5),
        Warranty_End_Date__c = Date.today().addMonths(14), Customer__c = customers[0].Id),

    new Machine__c(Name = 'JCB3DX-009981', Serial_Number__c = 'JCB3DX-009981',
        Model__c = '3DX Backhoe Loader', Hours_Run__c = 1655, Hours_At_Last_Service__c = 1000,
        Service_Interval_Hours__c = 500, Last_Service_Date__c = Date.today().addMonths(-11),
        Warranty_End_Date__c = Date.today().addDays(-20), Customer__c = customers[0].Id),

    new Machine__c(Name = 'JCBJS205-001277', Serial_Number__c = 'JCBJS205-001277',
        Model__c = 'JS205 Tracked Excavator', Hours_Run__c = 2470, Hours_At_Last_Service__c = 2000,
        Service_Interval_Hours__c = 500, Last_Service_Date__c = Date.today().addMonths(-3),
        Warranty_End_Date__c = Date.today().addMonths(6), Customer__c = customers[1].Id),

    new Machine__c(Name = 'JCB530-70-003040', Serial_Number__c = 'JCB530-70-003040',
        Model__c = '530-70 Telehandler', Hours_Run__c = 820, Hours_At_Last_Service__c = 500,
        Service_Interval_Hours__c = 500, Last_Service_Date__c = Date.today().addMonths(-8),
        Warranty_End_Date__c = Date.today().addMonths(2), Customer__c = customers[1].Id),

    new Machine__c(Name = 'JCBVM115-000455', Serial_Number__c = 'JCBVM115-000455',
        Model__c = 'VM115 Soil Compactor', Hours_Run__c = null, Hours_At_Last_Service__c = null,
        Service_Interval_Hours__c = 500, Warranty_End_Date__c = null,
        Customer__c = customers[2].Id),

    new Machine__c(Name = 'JCB432ZX-006610', Serial_Number__c = 'JCB432ZX-006610',
        Model__c = '432ZX Wheeled Loader', Hours_Run__c = 3010, Hours_At_Last_Service__c = 3000,
        Service_Interval_Hours__c = 500, Last_Service_Date__c = Date.today().addDays(-10),
        Warranty_End_Date__c = Date.today().addYears(2), Customer__c = customers[2].Id)
};
insert machines;

List<String> centres = new List<String>{ 'Pune West', 'Nashik' };
List<String> techs = new List<String>{ 'R. Deshmukh', 'A. Kulkarni', 'S. Jadhav' };
List<Service_Slot__c> slots = new List<Service_Slot__c>();

for (String centre : centres) {
    for (Integer day = 1; day <= 14; day++) {
        Date d = Date.today().addDays(day);
        Datetime dayStart = Datetime.newInstance(d, Time.newInstance(9, 0, 0, 0));
        // Skip Sundays
        if (dayStart.format('EEE') == 'Sun') { continue; }
        for (Integer hour = 0; hour < 3; hour++) {
            Datetime start = dayStart.addHours(hour * 3);
            slots.add(new Service_Slot__c(
                Name = centre + ' ' + d.format() + ' ' + start.format('HH:mm'),
                Service_Centre__c = centre,
                Slot_Start__c = start,
                Slot_End__c = start.addHours(2),
                Is_Booked__c = false,
                Technician_Name__c = techs[Math.mod(hour, techs.size())]
            ));
        }
    }
}
insert slots;

System.debug('Created ' + customers.size() + ' customers, ' + machines.size()
    + ' machines and ' + slots.size() + ' slots.');
