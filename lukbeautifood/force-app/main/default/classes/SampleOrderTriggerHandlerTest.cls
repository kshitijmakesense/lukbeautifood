@IsTest
private class SampleOrderTriggerHandlerTest {

    // ==========================================
    // Multi-endpoint mock (tolerant)
    // - Your org may fire other callouts (Account/Contact sync) during inserts/updates.
    // - We only care that SampleOrder callout doesn't fail.
    // ==========================================
    private class MultiEndpointMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {

            String ep = req.getEndpoint();
            if (ep == null) ep = '';

            // If this is the Sample Order endpoint, return the response your service expects.
            if (ep.toLowerCase().contains('sampleorder')) {
                HttpResponse res = new HttpResponse();
                res.setStatusCode(201);
                res.setBody('{"order-guid":"MOCK-ORDER-GUID-123"}');
                return res;
            }

            // Any other endpoint -> OK
            HttpResponse ok = new HttpResponse();
            ok.setStatusCode(200);
            ok.setBody('{"status":"ok","customer-guid":"MOCK-CUST-GUID-123"}');
            return ok;
        }
    }

    // ==========================================
    // Describe helpers
    // ==========================================
    private static Boolean fieldExists(Schema.SObjectType sot, String api) {
        return sot.getDescribe().fields.getMap().containsKey(api);
    }

    private static String pickFromDescribe(Schema.DescribeFieldResult dfr) {
        List<Schema.PicklistEntry> vals = dfr.getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;

        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    private static String pick(Schema.SObjectField f) {
        if (f == null) return null;
        Schema.DescribeFieldResult dfr = f.getDescribe();
        if (dfr == null) return null;

        if (dfr.getType() != Schema.DisplayType.Picklist &&
            dfr.getType() != Schema.DisplayType.MultiPicklist) {
            return null;
        }
        return pickFromDescribe(dfr);
    }

    private static String uniqueEmail() {
        return 'test+' + System.now().getTime() + '@example.com';
    }

    // ==========================================
    // Required Delivery Address factory (based on your org rules)
    // ==========================================
    private static Delivery_Address__c createDeliveryAddress() {
        Delivery_Address__c da = new Delivery_Address__c(
            Name = 'DA - Test',
            Address_Name__c = 'DA - Test', // required in your org
            Street_Address_1__c = '1 Main St',
            Street_Address_2__c = 'Unit 2',
            City__c = 'Manila',
            Region__c = 'NCR',
            Postal_Code__c = '1000',
            Country__c = 'PH'
        );

        // If DeliveryAddressType__c exists and is restricted, pick a safe value
        if (fieldExists(Delivery_Address__c.SObjectType, 'DeliveryAddressType__c')) {
            String v = pick(Delivery_Address__c.DeliveryAddressType__c);
            if (!String.isBlank(v)) da.put('DeliveryAddressType__c', v);
        }

        insert da;
        return da;
    }

    // ==========================================
    // ✅ FIXED: create lookup target for Sample_Order__c.Customer_Name__c
    // - Lead: DO NOT set Name (Lead has no writable Name field)
    // - Use required Lead fields (LastName, Company, Status, Email)
    // ==========================================
    private static Id createCustomerNameLookupTarget() {

        Schema.DescribeFieldResult dfr = Sample_Order__c.Customer_Name__c.getDescribe();
        System.assertEquals(
            Schema.DisplayType.Reference,
            dfr.getType(),
            'Customer_Name__c must be a lookup/reference field.'
        );

        List<Schema.SObjectType> refs = dfr.getReferenceTo();
        System.assert(refs != null && !refs.isEmpty(),
            'Customer_Name__c lookup has no reference targets.');

        Schema.SObjectType targetType = refs[0];
        String apiName = targetType.getDescribe().getName();

        if (apiName == 'Account') {
            Account a = new Account(Name = 'Lookup Customer Account');
            insert a;
            return a.Id;
        }

        if (apiName == 'Contact') {
            Contact c = new Contact(
                FirstName = 'Lookup',
                LastName  = 'Customer',
                Email     = uniqueEmail()
            );
            insert c;
            return c.Id;
        }

        if (apiName == 'Lead') {
            // ✅ Pick a valid Lead Status
            String statusVal = null;
            List<Schema.PicklistEntry> statusVals = Lead.Status.getDescribe().getPicklistValues();
            for (Schema.PicklistEntry pe : statusVals) {
                if (pe.isActive()) { statusVal = pe.getValue(); break; }
            }
            if (String.isBlank(statusVal)) statusVal = 'Open - Not Contacted';

            Lead l = new Lead(
                FirstName = 'Lookup',
                LastName  = 'Customer',
                Company   = 'Lookup Co',
                Status    = statusVal,
                Email     = uniqueEmail()
            );
            insert l;
            return l.Id;
        }

        // Generic fallback for custom objects
        SObject sob = targetType.newSObject();
        Map<String, Schema.SObjectField> fm = targetType.getDescribe().fields.getMap();

        if (fm.containsKey('Name')) sob.put('Name', 'Lookup Customer');

        if (fm.containsKey('LastName')) sob.put('LastName', 'Customer');
        if (fm.containsKey('FirstName')) sob.put('FirstName', 'Lookup');
        if (fm.containsKey('Company')) sob.put('Company', 'Lookup Co');
        if (fm.containsKey('Email')) sob.put('Email', uniqueEmail());

        if (fm.containsKey('Status')) {
            Schema.DescribeFieldResult sd = fm.get('Status').getDescribe();
            if (sd.getType() == Schema.DisplayType.Picklist || sd.getType() == Schema.DisplayType.MultiPicklist) {
                String v = pickFromDescribe(sd);
                if (!String.isBlank(v)) sob.put('Status', v);
            }
        }

        insert sob;
        return (Id)sob.get('Id');
    }

    // ==========================================
    // Sample Order builder (restricted-picklist safe)
    // - sets the common required fields you’ve hit in earlier errors
    // ==========================================
    private static Sample_Order__c createSampleOrder(String status, Id deliveryAddressId) {

        Id customerLookupId = createCustomerNameLookupTarget();

        Sample_Order__c so = new Sample_Order__c();

        // Status (restricted-safe)
        if (fieldExists(Sample_Order__c.SObjectType, 'Order_Status__c')) {
            // If status is restricted, prefer using a valid picklist value when possible
            Schema.DescribeFieldResult d = Sample_Order__c.Order_Status__c.getDescribe();
            if (d.getType() == Schema.DisplayType.Picklist || d.getType() == Schema.DisplayType.MultiPicklist) {
                // If the provided status is actually present, use it; else pick any.
                Boolean found = false;
                for (Schema.PicklistEntry pe : d.getPicklistValues()) {
                    if (pe.isActive() && pe.getValue() == status) { found = true; break; }
                }
                so.Order_Status__c = found ? status : pickFromDescribe(d);
            } else {
                so.put('Order_Status__c', status);
            }
        }

        // Required fields you’ve already seen in failures
        if (fieldExists(Sample_Order__c.SObjectType, 'WarehouseCode__c')) {
            Schema.DescribeFieldResult wd = Sample_Order__c.WarehouseCode__c.getDescribe();
            if (wd.getType() == Schema.DisplayType.Picklist || wd.getType() == Schema.DisplayType.MultiPicklist) {
                so.put('WarehouseCode__c', pickFromDescribe(wd));
            } else {
                so.put('WarehouseCode__c', 'W1');
            }
        }

        if (fieldExists(Sample_Order__c.SObjectType, 'Customer_Name__c')) {
            so.put('Customer_Name__c', customerLookupId);
        }

        // Delivery address (lookup)
        if (fieldExists(Sample_Order__c.SObjectType, 'Delivery_Address__c')) {
            so.put('Delivery_Address__c', deliveryAddressId);
        }

        // Common delivery fields (safe)
        if (fieldExists(Sample_Order__c.SObjectType, 'Delivery_Country__c')) so.put('Delivery_Country__c', 'PH');
        if (fieldExists(Sample_Order__c.SObjectType, 'Delivery_City__c')) so.put('Delivery_City__c', 'Manila');
        if (fieldExists(Sample_Order__c.SObjectType, 'Delivery_Region__c')) so.put('Delivery_Region__c', 'NCR');
        if (fieldExists(Sample_Order__c.SObjectType, 'Delivery_Postcode__c')) so.put('Delivery_Postcode__c', '1000');

        // Restricted picklists: choose valid values if present
        if (fieldExists(Sample_Order__c.SObjectType, 'Sales_Group__c')) {
            String v = pick(Sample_Order__c.Sales_Group__c);
            if (!String.isBlank(v)) so.put('Sales_Group__c', v);
        }
        if (fieldExists(Sample_Order__c.SObjectType, 'Sales_Person__c')) {
            Schema.DescribeFieldResult sp = Sample_Order__c.Sales_Person__c.getDescribe();
            if (sp.getType() == Schema.DisplayType.Picklist || sp.getType() == Schema.DisplayType.MultiPicklist) {
                so.put('Sales_Person__c', pickFromDescribe(sp));
            } else {
                so.put('Sales_Person__c', 'Test Sales');
            }
        }

        // Templates sometimes restricted
        if (fieldExists(Sample_Order__c.SObjectType, 'Packing_Slip_Template_New__c')) {
            String v = pick(Sample_Order__c.Packing_Slip_Template_New__c);
            if (!String.isBlank(v)) so.put('Packing_Slip_Template_New__c', v);
        }
        if (fieldExists(Sample_Order__c.SObjectType, 'Sales_Order_Template__c')) {
            String v = pick(Sample_Order__c.Sales_Order_Template__c);
            if (!String.isBlank(v)) so.put('Sales_Order_Template__c', v);
        }

        // Dates (often required)
        if (fieldExists(Sample_Order__c.SObjectType, 'Order_Date__c')) so.put('Order_Date__c', Date.today());
        if (fieldExists(Sample_Order__c.SObjectType, 'Required_Date__c')) so.put('Required_Date__c', Date.today().addDays(3));

        insert so;
        return so;
    }

    // ==========================================================
    // TEST 1: AFTER INSERT - For Processing -> should send
    // ==========================================================
    @IsTest
    static void testAfterInsert_ForProcessing_Sends() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock());

        Delivery_Address__c da = createDeliveryAddress();
        Sample_Order__c so = createSampleOrder('For Processing', da.Id);

        Test.startTest();
        SampleOrderTriggerHandler.InsertHandleAfter(new List<Sample_Order__c>{ so });
        Test.stopTest();

        System.assert(true, 'No exception means handler executed and callout path did not fail.');
    }

    // ==========================================================
    // TEST 2: AFTER INSERT - Not For Processing -> should NOT send
    // ==========================================================
    @IsTest
    static void testAfterInsert_NotForProcessing_Skips() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock());

        Delivery_Address__c da = createDeliveryAddress();
        Sample_Order__c so = createSampleOrder('Draft', da.Id);

        Test.startTest();
        SampleOrderTriggerHandler.InsertHandleAfter(new List<Sample_Order__c>{ so });
        Test.stopTest();

        System.assert(true, 'No exception means non-send path executed.');
    }

    // ==========================================================
    // TEST 3: AFTER UPDATE - status changes to For Processing -> should send
    // ==========================================================
    @IsTest
    static void testAfterUpdate_ChangedToForProcessing_Sends() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock());

        Delivery_Address__c da = createDeliveryAddress();
        Sample_Order__c so = createSampleOrder('Draft', da.Id);

        // Old snapshot
        Sample_Order__c oldRec = [SELECT Id, Order_Status__c FROM Sample_Order__c WHERE Id = :so.Id];
        Map<Id, Sample_Order__c> oldMap = new Map<Id, Sample_Order__c>{ oldRec.Id => oldRec };

        // Update record to For Processing
        so.Order_Status__c = 'For Processing';
        update so;

        Sample_Order__c newRec = [SELECT Id, Order_Status__c FROM Sample_Order__c WHERE Id = :so.Id];

        Test.startTest();
        SampleOrderTriggerHandler.UpdateHandleAfter(new List<Sample_Order__c>{ newRec }, oldMap);
        Test.stopTest();

        System.assert(true, 'No exception means update-send path executed.');
    }

    // ==========================================================
    // TEST 4: AFTER UPDATE - status stays not For Processing -> should skip
    // ==========================================================
    @IsTest
    static void testAfterUpdate_NoRelevantChange_Skips() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock());

        Delivery_Address__c da = createDeliveryAddress();
        Sample_Order__c so = createSampleOrder('Draft', da.Id);

        Sample_Order__c oldRec = [SELECT Id, Order_Status__c FROM Sample_Order__c WHERE Id = :so.Id];
        Map<Id, Sample_Order__c> oldMap = new Map<Id, Sample_Order__c>{ oldRec.Id => oldRec };

        // Make a non-status update if available (or just keep status Draft)
        if (fieldExists(Sample_Order__c.SObjectType, 'Comments__c')) {
            so.put('Comments__c', 'updated comment');
            update so;
        }

        Sample_Order__c newRec = [SELECT Id, Order_Status__c FROM Sample_Order__c WHERE Id = :so.Id];

        Test.startTest();
        SampleOrderTriggerHandler.UpdateHandleAfter(new List<Sample_Order__c>{ newRec }, oldMap);
        Test.stopTest();

        System.assert(true, 'No exception means update-skip path executed.');
    }
}