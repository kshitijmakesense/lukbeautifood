@IsTest
private class SampleOrderControllerTest {

    // -------------------------------------------------
    // TEST SETUP (Hierarchy Custom Setting – SAFE)
    // -------------------------------------------------
    @TestSetup
    static void setupHierarchyCustomerCode() {
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) cs.Next_Number__c = 1;
        if (String.isBlank(cs.Prefix__c)) cs.Prefix__c = 'SF-';
        if (cs.Padding__c == null) cs.Padding__c = 6;
        upsert cs;
    }

    // -------------------------------------------------
    // Picklist-safe helper
    // -------------------------------------------------
    private static String pick(Schema.SObjectField f) {
        List<Schema.PicklistEntry> vals = f.getDescribe().getPicklistValues();
        System.assert(vals != null && !vals.isEmpty(), 'Picklist has no values: ' + String.valueOf(f));

        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    private static String uniqueEmail(String prefix) {
        return prefix + '+' + System.now().getTime() + '@example.com';
    }

    // -------------------------------------------------
    // Helpers
    // -------------------------------------------------
    private static Delivery_Address__c createDeliveryAddress() {
        Delivery_Address__c da = new Delivery_Address__c(
            Name = 'Main Address',
            Address_Name__c = 'Main Address',
            City__c = 'Manila',
            Region__c = 'NCR',
            Postal_Code__c = '1000',
            Street_Address_1__c = '1 Main St',
            Street_Address_2__c = 'Unit 2',
            Country__c = 'PH'
        );
        insert da;
        return da;
    }

    private static Lead createLeadWithDefaultDelivery(Id deliveryAddressId) {
        Lead l = new Lead(
            LastName = 'Test Lead',
            Company  = 'Test Company',
            Status   = 'Open - Not Contacted',
            Email    = uniqueEmail('lead'),
            // keep org-safe if you have logic based on source
            Source_System__c = 'Salesforce',

            Default_Delivery_Address__c = deliveryAddressId,
            Customer_Code_UL__c = 'CUST-0001',
            Customer_Code_SF__c = 'SF-TEST-001', // prevent auto-gen trigger
            Tax_Rate__c = pick(Lead.Tax_Rate__c),
            Sales_Group_Name__c = pick(Lead.Sales_Group_Name__c),
            Discount__c = 10
        );
        insert l;
        return l;
    }

    private static Id createTestContentDocumentId() {
        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'test.txt',
            VersionData = Blob.valueOf('hello')
        );
        insert cv;

        return [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ].ContentDocumentId;
    }

    private static Product2 createProduct() {
        Product2 p = new Product2(
            Name = 'Test Product',
            IsActive = true
        );
        insert p;
        return p;
    }

    // -------------------------------------------------
    // ✅ Create a valid record for Sample_Order__c.Customer_Name__c lookup target
    // - Sets VALID Email when needed (Lead/Contact/custom)
    // - Creates Account for Contact if validation requires AccountId
    // -------------------------------------------------
    private static Id createCustomerNameLookupTargetId() {
        Schema.DescribeFieldResult dfr = Sample_Order__c.Customer_Name__c.getDescribe();

        if (dfr.getType() != Schema.DisplayType.REFERENCE) return null;

        List<Schema.SObjectType> refs = dfr.getReferenceTo();
        System.assert(refs != null && !refs.isEmpty(),
            'Customer_Name__c is a lookup but has no referenceTo targets.');

        Schema.SObjectType targetType = refs[0];
        String apiName = targetType.getDescribe().getName();

        if (apiName == 'Account') {
            Account a = new Account(Name = 'Lookup Customer Account');
            insert a;
            return a.Id;
        }

        if (apiName == 'Contact') {
            // Many orgs require AccountId for Contact via validation rules
            Account a = new Account(Name = 'Lookup Contact Parent Account');
            insert a;

            Contact c = new Contact(
                LastName  = 'Lookup Customer Contact',
                AccountId = a.Id,
                Email     = uniqueEmail('contact')
            );
            insert c;
            return c.Id;
        }

        if (apiName == 'Lead') {
            Lead l = new Lead(
                LastName = 'Lookup Customer Lead',
                Company  = 'Lookup Co',
                Status   = 'Open - Not Contacted',
                Email    = uniqueEmail('leadlookup')
            );
            insert l;
            return l.Id;
        }

        // Generic fallback for custom objects:
        SObject sob = targetType.newSObject();
        Map<String, Schema.SObjectField> fm = targetType.getDescribe().fields.getMap();

        if (fm.containsKey('Name')) {
            sob.put('Name', 'Lookup Customer');
        }
        // If target has an email field, populate a valid one to satisfy validations
        if (fm.containsKey('Email')) {
            sob.put('Email', uniqueEmail('generic'));
        }
        if (fm.containsKey('Email__c')) {
            sob.put('Email__c', uniqueEmail('generic'));
        }

        insert sob;
        return (Id) sob.get('Id');
    }

    // -------------------------------------------------
    // TESTS
    // -------------------------------------------------
    @IsTest
    static void testGetLeadDetails() {
        Delivery_Address__c da = createDeliveryAddress();
        Lead l = createLeadWithDefaultDelivery(da.Id);

        Test.startTest();
        Lead result = SampleOrderController.getLeadDetails(l.Id);
        Test.stopTest();

        System.assertEquals(l.Id, result.Id);
        System.assertEquals(da.Id, result.Default_Delivery_Address__c);
        System.assertEquals('Main Address', result.Default_Delivery_Address__r.Name);
    }

    @IsTest
    static void testGetDeliveryAddressDetails() {
        Delivery_Address__c da = createDeliveryAddress();

        Test.startTest();
        Delivery_Address__c result = SampleOrderController.getDeliveryAddressDetails(da.Id);
        Test.stopTest();

        System.assertEquals('Manila', result.City__c);
        System.assertEquals('NCR', result.Region__c);
        System.assertEquals('PH', result.Country__c);
    }

    @IsTest
    static void testCreateSampleOrder_InsertsOrderLinesAndFiles() {

        Delivery_Address__c da = createDeliveryAddress();
        Product2 p = createProduct();
        Id contentDocId = createTestContentDocumentId();

        // ✅ Create correct lookup target for Customer_Name__c (may be Account/Contact/Lead/custom)
        Id customerNameLookupId = createCustomerNameLookupTargetId();
        System.assertNotEquals(null, customerNameLookupId,
            'Could not create Customer_Name__c lookup target record.');

        Map<String, Object> orderData = new Map<String, Object>{
            // Controller casts to String, but the field may be lookup -> pass Id as String
            'Customer_Name__c' => String.valueOf(customerNameLookupId),

            'Customer_Reference__c' => 'REF-001',
            'Discount__c' => 5.5,
            'Order_Warehouse__c' => 'WH-01',
            'Delivery_Method__c' => pick(Sample_Order__c.Delivery_Method__c),
            'Delivery_Instruction__c' => 'Leave at lobby',
            'Delivery_Contact__c' => 'John Doe',

            'Delivery_Address__c' => String.valueOf(da.Id),

            'Address_Line_1__c' => '1 Main St',
            'Address_Line_2__c' => 'Unit 2',
            'City__c' => 'Manila',
            'Delivery_Region__c' => 'NCR',
            'Delivery_PostCode__c' => '1000',
            'Country__c' => 'PH',

            // safer if restricted
            'Order_Status__c' => pick(Sample_Order__c.Order_Status__c),

            // avoid hardcoded restricted picklists
            'Sales_Person__c' => pick(Sample_Order__c.Sales_Person__c),
            'Sales_Group__c'  => pick(Sample_Order__c.Sales_Group__c),

            'Order_Date__c' => Date.today(),
            'Required_Date__c' => Date.today().addDays(7),

            // ✅ Required in your org (based on your earlier errors)
            'WarehouseCode__c' => 'W1'
        };

        List<Map<String, Object>> orderLines = new List<Map<String, Object>>{
            new Map<String, Object>{
                'comments' => 'Line 1',
                'quantity' => 2,
                'unitPrice' => 100,
                'productId' => p.Id
            }
        };

        Test.startTest();
        Id soId = SampleOrderController.createSampleOrder(
            orderData,
            orderLines,
            new List<String>{ String.valueOf(contentDocId) }
        );
        Test.stopTest();

        System.assertNotEquals(null, soId, 'Sample order Id should be returned');

        // Optional sanity checks: record exists + files linked
        Sample_Order__c so = [SELECT Id FROM Sample_Order__c WHERE Id = :soId LIMIT 1];
        System.assertNotEquals(null, so.Id);

        List<ContentDocumentLink> links = [
            SELECT Id, ContentDocumentId, LinkedEntityId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :soId
        ];
        System.assertEquals(1, links.size(), 'Expected 1 file link to the sample order');
    }
}