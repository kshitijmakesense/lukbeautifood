@IsTest
private class salesOrderFormTest {

    // -------------------------------------------------
    // SINGLE TestSetup
    // -------------------------------------------------
    @TestSetup
    static void setupAllData() {

        // ✅ Hierarchy Custom Setting (org-safe)
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) cs.Next_Number__c = 1;
        if (String.isBlank(cs.Prefix__c)) cs.Prefix__c = 'SF-';
        if (cs.Padding__c == null) cs.Padding__c = 6;
        upsert cs;

        // ✅ Lead (keep Customer_Code_SF__c set so CustomerCodeService won’t throw)
        Lead l = new Lead(
            LastName = 'Test Lead',
            Company  = 'Test Company',
            Status   = 'Open - Not Contacted',
            Email    = 'lead+' + System.now().getTime() + '@example.com',
            Customer_Code_SF__c = 'SF-TEST-001'
        );
        insert l;

        // ✅ Picklist-safe values (avoid restricted picklist errors)
        String deliveryMethod = pickFirstActive(Sample_Order__c.Delivery_Method__c);
        String salesPerson    = pickFirstActive(Sample_Order__c.Sales_Person__c);

        // ✅ Sample Order (now includes REQUIRED WarehouseCode__c)
        Sample_Order__c so = new Sample_Order__c(
            Sales_Person__c    = salesPerson,
            Delivery_Method__c = deliveryMethod,
            WarehouseCode__c   = 'W1' // REQUIRED in your org (text field in most orgs)
        );
        insert so;
    }

    // -------------------------------------------------
    @IsTest
    static void testGetLeadDetails() {
        Test.startTest();
        List<Lead> leads = salesOrderForm.getleadDetails();
        Test.stopTest();

        System.assert(!leads.isEmpty(), 'Expected at least one Lead returned');
    }

    // -------------------------------------------------
    @IsTest
    static void testGetSampleOrderDetails() {
        Test.startTest();
        List<Sample_Order__c> orders = salesOrderForm.getSampleOrderDetails();
        Test.stopTest();

        System.assert(!orders.isEmpty(), 'Expected at least one Sample Order returned');
    }

    // -------------------------------------------------
    // Restricted picklist-safe helper: returns first ACTIVE value
    // -------------------------------------------------
    private static String pickFirstActive(Schema.SObjectField fieldToken) {
        List<Schema.PicklistEntry> vals = fieldToken.getDescribe().getPicklistValues();
        System.assert(!vals.isEmpty(), 'Picklist has no values: ' + String.valueOf(fieldToken));

        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }
}