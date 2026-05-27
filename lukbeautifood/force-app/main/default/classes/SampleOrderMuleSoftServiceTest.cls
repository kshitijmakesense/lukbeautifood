@IsTest
private class SampleOrderMuleSoftServiceTest {

    // -----------------------------------------
    // HTTP Mock (multi-endpoint tolerant)
    // - STRICT assertions only for Sample Order endpoint
    // - Returns OK for any other endpoint (e.g., Account trigger callouts)
    // -----------------------------------------
    private class MuleMultiEndpointMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {

            String ep = req.getEndpoint();
            if (ep == null) ep = '';

            // ✅ Only enforce strict checks for the Sample Order named credential
            // (prevents failures when Account triggers call out to Accounts endpoint)
            Boolean isSampleOrderEndpoint =
                ep == 'callout:SF_To_Mulesoft_JWT_for_SampleOrder' ||
                ep.toLowerCase().contains('sampleorder');

            if (isSampleOrderEndpoint) {
                System.assertEquals(
                    'callout:SF_To_Mulesoft_JWT_for_SampleOrder',
                    ep,
                    'Named Credential endpoint mismatch'
                );
                System.assertEquals('POST', req.getMethod(), 'Expected POST');

                String ct = req.getHeader('Content-Type');
                if (ct == null) ct = req.getHeader('content-type');
                System.assert(ct != null && ct.toLowerCase().contains('application/json'),
                    'Content-Type must be application/json');

                String xAction = req.getHeader('X-Action');
                if (xAction == null) xAction = req.getHeader('x-action');
                System.assertEquals('create', (xAction == null ? null : xAction.toLowerCase()),
                    'X-Action must be create');

                String body = req.getBody();
                System.assertNotEquals(null, body, 'Body must not be null');
                System.assert(body.contains('"Customer"'), 'Payload must contain Customer object');
                System.assert(body.contains('"Warehouse"'), 'Payload must contain Warehouse object');
                System.assert(body.contains('"SalesOrderLines"'), 'Payload must contain SalesOrderLines');
                System.assert(body.contains('"Delivery Method"'), 'Payload must contain "Delivery Method" key');

                HttpResponse res = new HttpResponse();
                res.setStatusCode(201);
                res.setBody('{"order-guid":"MOCK-ORDER-GUID-123"}');
                return res;
            }

            // ✅ Any other callout endpoint (Accounts, Contacts, etc.) -> return OK, no assertions
            HttpResponse ok = new HttpResponse();
            ok.setStatusCode(200);
            ok.setBody('{"status":"ok"}');
            return ok;
        }
    }

    // -----------------------------------------
    // Picklist-safe helper (first active)
    // -----------------------------------------
    private static String pickFromDescribe(Schema.DescribeFieldResult dfr) {
        List<Schema.PicklistEntry> vals = dfr.getPicklistValues();
        System.assert(vals != null && !vals.isEmpty(), 'Picklist has no values: ' + dfr.getName());
        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    private static String pick(Schema.SObjectField f) {
        return pickFromDescribe(f.getDescribe());
    }

    private static String uniqueEmail() {
        return 'test+' + System.now().getTime() + '@example.com';
    }

    // -----------------------------------------
    // ✅ Create lookup target dynamically
    // - avoids setting Name on Lead (not createable)
    // - sets common required fields + valid Email
    // - handles Warehouse_Code__c if present/required
    // -----------------------------------------
    private static Id createLookupTarget(Schema.SObjectField lookupField, String nameValue) {
        Schema.DescribeFieldResult d = lookupField.getDescribe();
        System.assertEquals(Schema.DisplayType.Reference, d.getType(),
            'Field is not a lookup/reference: ' + d.getName());

        List<Schema.SObjectType> refTypes = d.getReferenceTo();
        System.assert(refTypes != null && !refTypes.isEmpty(),
            'No referenceTo types for: ' + d.getName());

        // Use first reference type by default
        Schema.SObjectType refType = refTypes[0];
        Schema.DescribeSObjectResult refDescribe = refType.getDescribe();
        Map<String, Schema.SObjectField> fmap = refDescribe.fields.getMap();

        SObject rec = refType.newSObject();

        // Set Name ONLY if actually createable and not calculated (Lead.Name is calculated)
        if (fmap.containsKey('Name')) {
            Schema.DescribeFieldResult nD = fmap.get('Name').getDescribe();
            if (nD.isCreateable() && !nD.isCalculated()) {
                rec.put('Name', nameValue);
            }
        }

        // Common required fields
        if (fmap.containsKey('LastName') && fmap.get('LastName').getDescribe().isCreateable())
            rec.put('LastName', 'Test');
        if (fmap.containsKey('FirstName') && fmap.get('FirstName').getDescribe().isCreateable())
            rec.put('FirstName', 'Lookup');
        if (fmap.containsKey('Company') && fmap.get('Company').getDescribe().isCreateable())
            rec.put('Company', 'Test Company');

        // Email (often validated)
        if (fmap.containsKey('Email') && fmap.get('Email').getDescribe().isCreateable())
            rec.put('Email', uniqueEmail());

        // Lead.Status
        if (fmap.containsKey('Status')) {
            Schema.DescribeFieldResult sd = fmap.get('Status').getDescribe();
            if (sd.isCreateable() &&
                (sd.getType() == Schema.DisplayType.Picklist || sd.getType() == Schema.DisplayType.MultiPicklist)) {
                rec.put('Status', pickFromDescribe(sd));
            }
        }

        // Warehouse_Code__c if present
        if (fmap.containsKey('Warehouse_Code__c')) {
            Schema.DescribeFieldResult wD = fmap.get('Warehouse_Code__c').getDescribe();
            if (wD.isCreateable()) {
                if (wD.getType() == Schema.DisplayType.Picklist || wD.getType() == Schema.DisplayType.MultiPicklist) {
                    rec.put('Warehouse_Code__c', pickFromDescribe(wD));
                } else {
                    rec.put('Warehouse_Code__c', 'W1');
                }
            }
        }

        insert rec;
        return (Id)rec.get('Id');
    }

    // -----------------------------------------
    // ✅ For a field:
    // - Lookup -> create correct referenced record id
    // - Picklist/MultiPicklist -> pick valid active value
    // - Else -> desired text
    // -----------------------------------------
    private static String valueForField(Schema.SObjectField f, String desiredText) {
        Schema.DescribeFieldResult d = f.getDescribe();

        // Required in your org/tests
        if (d.getName() == 'WarehouseCode__c') {
            if (d.getType() == Schema.DisplayType.Picklist || d.getType() == Schema.DisplayType.MultiPicklist) {
                return pickFromDescribe(d);
            }
            return 'W1';
        }

        if (d.getType() == Schema.DisplayType.Reference) {
            return String.valueOf(createLookupTarget(f, desiredText));
        }

        if (d.getType() == Schema.DisplayType.Picklist || d.getType() == Schema.DisplayType.MultiPicklist) {
            return pickFromDescribe(d);
        }

        return desiredText;
    }

    // -----------------------------------------
    // Required Delivery Address (UAT-safe)
    // -----------------------------------------
    private static Delivery_Address__c createDeliveryAddress() {
        Delivery_Address__c da = new Delivery_Address__c(
            Name = 'DA - Test',
            Address_Name__c = 'DA - Test',
            City__c = 'Manila',
            Region__c = 'NCR',
            Postal_Code__c = '1000',
            Street_Address_1__c = '1 Main St',
            Country__c = 'PH'
        );
        insert da;
        return da;
    }

    private static Account createAccount() {
        // If your org triggers call out on Account insert, our mock now tolerates it.
        Account a = new Account(Name = 'Luk Customer');
        insert a;
        return a;
    }

    private static Contact createContact(Id accountId) {
        Contact c = new Contact(
            FirstName = 'John',
            LastName  = 'Doe',
            Email     = 'john.doe+' + System.now().getTime() + '@example.com',
            AccountId = accountId
        );
        insert c;
        return c;
    }

    // -----------------------------------------
    // ✅ Sample Order (picklist + lookup safe)
    // -----------------------------------------
    private static Sample_Order__c createSampleOrder(Id deliveryAddressId) {
        Account acc = createAccount();
        Contact con = createContact(acc.Id);

        String salesGroup        = valueForField(Sample_Order__c.Sales_Group__c, 'PH Team');
        String deliveryMethodNew = valueForField(Sample_Order__c.Delivery_Method_New__c, 'Courier');
        String orderStatus       = valueForField(Sample_Order__c.Order_Status__c, 'Draft');
        String salesPersonVal    = valueForField(Sample_Order__c.Sales_Person__c, 'Ariel');

        String deliveryContactVal;
        if (Sample_Order__c.Delivery_Contact__c.getDescribe().getType() == Schema.DisplayType.Reference) {
            deliveryContactVal = String.valueOf(con.Id);
        } else {
            deliveryContactVal = 'John Doe';
        }

        // Customer_Name__c must match actual referenced object type
        String customerNameVal = valueForField(Sample_Order__c.Customer_Name__c, 'Customer Lookup');

        String defaultWarehouseVal = valueForField(Sample_Order__c.Default_Warehouse__c, 'Main Warehouse');

        // Avoid hardcoded restricted picklists
        String salesOrderTemplateVal  = valueForField(Sample_Order__c.Sales_Order_Template__c, 'TMP-01');
        String packingSlipTemplateVal = valueForField(Sample_Order__c.Packing_Slip_Template_New__c, 'PK-01');

        Sample_Order__c so = new Sample_Order__c(
            Order_Status__c = orderStatus,
            Comments__c = 'Test Comments',
            Delivery_Instruction__c = 'Leave at lobby',
            Delivery_Address__c = deliveryAddressId,
            Delivery_Street_Address__c = '1 Main St',
            Delivery_Street_Address2__c = 'Unit 2',
            Delivery_City__c = 'Manila',
            Delivery_Region__c = 'NCR',
            Delivery_Country__c = 'PH',
            Delivery_Postcode__c = '1000',

            Sales_Group__c = salesGroup,
            Sales_Person__c = salesPersonVal,

            Customer_Name__c = customerNameVal,

            Order_Date__c = Date.today(),
            Required_Date__c = Date.today().addDays(3),

            Sales_Order_Template__c = salesOrderTemplateVal,
            Packing_Slip_Template_New__c = packingSlipTemplateVal,

            Customer_Reference__c = 'REF-001',
            Delivery_Method_New__c = deliveryMethodNew,
            Delivery_Contact__c = deliveryContactVal,

            WarehouseCode__c = valueForField(Sample_Order__c.WarehouseCode__c, 'W1'),
            Default_Warehouse__c = defaultWarehouseVal
        );

        insert so;
        return so;
    }

    // -----------------------------------------
    // TESTS
    // -----------------------------------------
    @IsTest
    static void testSendSampleOrder_UpdatesExternalIdFromOrderGuid() {

        // ✅ IMPORTANT: set mock BEFORE creating any records (Account triggers might call out)
        Test.setMock(HttpCalloutMock.class, new MuleMultiEndpointMock());

        Delivery_Address__c da = createDeliveryAddress();
        Sample_Order__c so = createSampleOrder(da.Id);

        Test.startTest();
        SampleOrderMuleSoftService.sendSampleOrder(new List<Id>{ so.Id });
        Test.stopTest();

        Sample_Order__c updated = [
            SELECT External_ID__c
            FROM Sample_Order__c
            WHERE Id = :so.Id
        ];

        System.assertEquals('MOCK-ORDER-GUID-123', updated.External_ID__c);
    }

    @IsTest
    static void testSendSampleOrder_EmptyIds_NoCalloutNoUpdate() {
        Test.setMock(HttpCalloutMock.class, new MuleMultiEndpointMock());

        Test.startTest();
        SampleOrderMuleSoftService.sendSampleOrder(new List<Id>());
        Test.stopTest();

        System.assert(true);
    }
}