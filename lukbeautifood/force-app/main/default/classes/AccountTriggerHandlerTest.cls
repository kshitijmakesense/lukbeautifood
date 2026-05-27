@IsTest
public class AccountTriggerHandlerTest {

    // -----------------------
    // HTTP CALLOUT MOCK
    // -----------------------
    private class MuleMockSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(201);
            res.setBody('{"customer-guid":"GUID-12345"}');
            return res;
        }
    }

    // -----------------------
    // Hierarchy Custom Setting seed (prevents CustomerCodeService AuraHandledException)
    // -----------------------
    @TestSetup
    static void setupCustomerCodeHierarchy() {
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) cs.Next_Number__c = 1;
        if (String.isBlank(cs.Prefix__c)) cs.Prefix__c = 'SF-';
        if (cs.Padding__c == null) cs.Padding__c = 6;
        upsert cs;
    }

    // -----------------------
    // Picklist-safe helper
    // -----------------------
    private static String pick(Schema.SObjectField f) {
        List<Schema.PicklistEntry> vals = f.getDescribe().getPicklistValues();
        System.assert(!vals.isEmpty(), 'Picklist has no values: ' + String.valueOf(f));
        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    private static String addrType() {
        return pick(Account.Address_Type__c);
    }

    // ==========================================================
    // ✅ AFTER INSERT - Salesforce origin -> outbound runs -> External_ID__c set
    // ==========================================================
    @IsTest
    static void testAfterInsert_SFOrigin_ShouldCallout_AndSetExternalId() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'SF Account',
            Address_Type__c = addrType(),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000001'
        );

        Test.startTest();
        insert acc;
        Test.stopTest(); // executes @future callout

        Account reloaded = [SELECT External_ID__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }

    // ==========================================================
    // ✅ AFTER INSERT - Unleashed origin -> outbound skipped -> External_ID__c stays null
    // ==========================================================
    @IsTest
    static void testAfterInsert_ULOrigin_ShouldSkipOutbound_NoExternalIdSet() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'UL Account',
            Address_Type__c = addrType(),
            Source_System__c = 'Unleashed',
            Customer_Code_UL__c = 'UL-CUST-ABC123'
        );

        Test.startTest();
        insert acc;
        Test.stopTest();

        Account reloaded = [SELECT External_ID__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals(null, reloaded.External_ID__c);
    }

    // ==========================================================
    // ✅ AFTER UPDATE - Business field changed -> outbound runs -> External_ID__c set
    // ==========================================================
    @IsTest
    static void testAfterUpdate_BusinessFieldChanged_ShouldCallout_AndSetExternalId() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'Original',
            Address_Type__c = addrType(),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000010'
        );
        insert acc;

        Test.startTest();
        acc.Name = 'Updated Name';
        update acc;
        Test.stopTest(); // executes @future callout(s)

        Account reloaded = [SELECT External_ID__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }

    // ==========================================================
    // ✅ AFTER UPDATE - Only UL fields/markers changed -> MUST SKIP OUTBOUND
    //
    // IMPORTANT:
    // - Insert SF record inside start/stop so afterInsert finishes first.
    // - Then update only UL fields OUTSIDE start/stop and assert NO NEW FUTURE call.
    //   (We do NOT assert External_ID__c value because afterInsert may have set it.)
    // ==========================================================
    @IsTest
    static void testAfterUpdate_OnlyULFieldsChanged_ShouldSkipOutbound() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'SF Owned',
            Address_Type__c = addrType(),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000020',
            Customer_Code_UL__c = 'UL-0001'
        );

        // Flush afterInsert async first
        Test.startTest();
        insert acc;
        Test.stopTest();

        Integer beforeFutures = Limits.getFutureCalls();

        // Update ONLY UL-owned + marker fields
        Account upd = [
            SELECT Id, Customer_Code_UL__c, Source_System__c
            FROM Account
            WHERE Id = :acc.Id
        ];
        upd.Customer_Code_UL__c = 'UL-0002';
        upd.Source_System__c = 'Unleashed';
        update upd;

        Integer afterFutures = Limits.getFutureCalls();

        System.assertEquals(
            beforeFutures,
            afterFutures,
            'No additional future call should be invoked when only UL-owned/marker fields change.'
        );
    }

    // ==========================================================
    // ✅ AFTER UPDATE - External_ID__c changed -> MUST SKIP OUTBOUND
    //
    // Same strategy:
    // - Flush afterInsert first (so no pending future overwrites later)
    // - Update External_ID__c
    // - Assert NO NEW FUTURE call is invoked for this update
    // - And assert the field value is what we set
    // ==========================================================
    @IsTest
    static void testAfterUpdate_ExternalIdChanged_ShouldSkipOutbound() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'ACC',
            Address_Type__c = addrType(),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000030'
        );

        // Flush afterInsert async first
        Test.startTest();
        insert acc;
        Test.stopTest();

        Integer beforeFutures = Limits.getFutureCalls();

        Account upd = [SELECT Id, External_ID__c FROM Account WHERE Id = :acc.Id];
        upd.External_ID__c = 'NEW999';
        update upd;

        Integer afterFutures = Limits.getFutureCalls();

        System.assertEquals(
            beforeFutures,
            afterFutures,
            'No additional future call should be invoked when ONLY External_ID__c changes.'
        );

        Account reloaded = [SELECT External_ID__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('NEW999', reloaded.External_ID__c);
    }

    // ==========================================================
    // ✅ AFTER UPDATE - SF-owned field changed (Customer_Code_SF__c) -> outbound runs
    // ==========================================================
    @IsTest
    static void testAfterUpdate_CustomerCodeSFChanged_ShouldCallout_AndSetExternalId() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'SF Code Test',
            Address_Type__c = addrType(),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000040'
        );
        insert acc;

        Test.startTest();
        acc.Customer_Code_SF__c = 'SF-000041';
        update acc;
        Test.stopTest();

        Account reloaded = [SELECT External_ID__c FROM Account WHERE Id = :acc.Id];
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }
}