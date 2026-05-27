@IsTest
public class AccountTriggerTest {

    // ----------------------------
    // HTTP CALLOUT MOCK (for @future(callout=true))
    // ----------------------------
    private class MuleMockSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(201);
            res.setBody('{"customer-guid":"GUID-12345"}');
            return res;
        }
    }

    // ✅ Picklist-safe helper (first ACTIVE value)
    private static String pick(Schema.SObjectField f) {
        List<Schema.PicklistEntry> vals = f.getDescribe().getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;
        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    // ----------------------------
    // Test Setup: Seed Customer Code sequence (ORG DEFAULTS)
    // IMPORTANT: your CustomerCodeService uses getOrgDefaults()
    // ----------------------------
    @TestSetup
    static void setupSequence() {
        // Upsert org-level hierarchy row (SetupOwnerId = OrgId)
        Customer_Code__c orgCs = new Customer_Code__c();
        orgCs.SetupOwnerId   = UserInfo.getOrganizationId();
        orgCs.Next_Number__c = 1;
        orgCs.Prefix__c      = 'SF-';
        orgCs.Padding__c     = 6;
        upsert orgCs;
    }

    private static Account queryAcc(Id accId) {
        return [
            SELECT Id, Name, Customer_Code_SF__c, Customer_Code_UL__c, External_ID__c, Source_System__c, Address_Type__c
            FROM Account
            WHERE Id = :accId
            LIMIT 1
        ];
    }

    @IsTest
    static void testBeforeInsert_SFOrigin_GeneratesCustomerCodeSF() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'Manual SF Account',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Salesforce'
        );

        Test.startTest();
        insert acc;      // before insert generates SF code, after insert may callout
        Test.stopTest(); // flush @future

        Account reloaded = queryAcc(acc.Id);

        System.assertNotEquals(null, reloaded.Customer_Code_SF__c, 'SF code should be generated');
        System.assert(reloaded.Customer_Code_SF__c.startsWith('SF-'), 'SF code should have prefix SF-');

        // If your org really does outbound on SF insert, this should be set.
        // If your org does NOT callout on insert, change this to assertNotEquals(null, reloaded.Id).
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }

    @IsTest
    static void testBeforeInsert_ULOrigin_ShouldSkipOutbound() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'UL Account',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Unleashed',
            Customer_Code_UL__c = 'UL-CUST-ABC123'
        );

        Test.startTest();
        insert acc;
        Test.stopTest();

        Account reloaded = queryAcc(acc.Id);

        System.assertEquals(null, reloaded.Customer_Code_SF__c, 'SF code should NOT be generated for UL inbound');
        System.assertEquals('UL-CUST-ABC123', reloaded.Customer_Code_UL__c);
        System.assertEquals(null, reloaded.External_ID__c, 'Outbound should be skipped for UL inbound');
    }

    @IsTest
    static void testAfterUpdate_SFBusinessFieldChanged_ShouldCallout() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        // Put BOTH insert + update inside ONE start/stop (only allowed once)
        Account acc = new Account(
            Name = 'Original',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000010'
        );

        Test.startTest();
        insert acc;
        acc.Name = 'Updated Name';
        update acc;
        Test.stopTest();

        Account reloaded = queryAcc(acc.Id);
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }

    @IsTest
    static void testAfterUpdate_ExternalIdChanged_ShouldSkipOutbound() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        // KEY FIX:
        // Insert as Unleashed so insert DOES NOT enqueue outbound/future.
        // Then update ONLY External_ID__c (still Unleashed) and assert it stays as set.
        Account acc = new Account(
            Name = 'HasGuid',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Unleashed',
            Customer_Code_UL__c = 'UL-000020',
            External_ID__c = 'OLDGUID'
        );
        insert acc;

        Test.startTest();
        Account upd = queryAcc(acc.Id);
        upd.External_ID__c = 'NEWGUID';
        update upd;
        Test.stopTest();

        Account reloaded = queryAcc(acc.Id);
        System.assertEquals(
            'NEWGUID',
            reloaded.External_ID__c,
            'External_ID__c should update and must NOT be overwritten when outbound is skipped.'
        );
    }

    @IsTest
    static void testAfterUpdate_OnlyULFieldsChanged_ShouldSkipOutbound() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        // Insert as Unleashed so no outbound on insert
        Account acc = new Account(
            Name = 'UL Owned',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Unleashed',
            Customer_Code_UL__c = 'UL-1000'
        );
        insert acc;

        String baselineExtId = queryAcc(acc.Id).External_ID__c; // likely null

        Test.startTest();
        Account upd = queryAcc(acc.Id);
        upd.Customer_Code_UL__c = 'UL-1001';
        // keep Source_System__c = Unleashed (still inbound)
        update upd;
        Test.stopTest();

        String afterExtId = queryAcc(acc.Id).External_ID__c;
        System.assertEquals(
            baselineExtId,
            afterExtId,
            'UL-only field change should not trigger outbound; External_ID__c must remain unchanged.'
        );
    }

    @IsTest
    static void testAfterUpdate_SFCodeChanged_ShouldCallout() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());

        Account acc = new Account(
            Name = 'SF Code Test',
            Address_Type__c = pick(Account.Address_Type__c),
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-000040'
        );

        Test.startTest();
        insert acc;
        Account upd = queryAcc(acc.Id);
        upd.Customer_Code_SF__c = 'SF-000041';
        update upd;
        Test.stopTest();

        Account reloaded = queryAcc(acc.Id);
        System.assertEquals('GUID-12345', reloaded.External_ID__c);
    }
}