@IsTest
public class MuleSoftLeadServiceTest {

    // --------------------------
    // MOCK CLASS
    // --------------------------
    private class MuleMock implements HttpCalloutMock {

        Integer statusCode;
        String responseBody;

        MuleMock(Integer code, String body) {
            this.statusCode = code;
            this.responseBody = body;
        }

        public HTTPResponse respond(HTTPRequest req) {

            System.assertNotEquals(null, req.getHeader('x-action'), 'x-action header must be set');

            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(responseBody);
            return res;
        }
    }

    // --------------------------
    // TEST DATA CREATION
    // --------------------------
    private static Lead createTestLead(Boolean withAcct, Boolean withCont) {

        Lead l = new Lead(
            LastName = 'Test Lead',
            Company  = 'Test Company',
            Status   = 'Open - Not Contacted', // safer default in many orgs

            // Make unique in case you have duplicate rules/validations
            Email = 'test+' + String.valueOf(System.now().getTime()) + '@example.com',

            // ✅ Prevent CustomerCodeService from generating (and throwing in UAT)
            Customer_Code_SF__c = 'SF-TEST-' + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(6)
        );

        if (withAcct) l.Account_External_ID__c = 'ACCT-123';
        if (withCont) l.Contact_External_ID__c = 'CONT-456';

        insert l;
        return l;
    }

    // --------------------------
    // 1️⃣ POSITIVE TEST → 200 OK → CREATE SCENARIO
    // --------------------------
    @IsTest
    static void testCreateLead200() {

        Lead l = createTestLead(false, false);

        Test.setMock(HttpCalloutMock.class,
                     new MuleMock(200, '{"customer-guid":"CUST-999", "contact-guid":"CONT-777"}'));

        Test.startTest();
        MuleSoftLeadService.sendLeadsToMuleAsync(new List<Id>{ l.Id });
        Test.stopTest();

        Lead updatedLead = [
            SELECT Account_External_ID__c, Contact_External_ID__c
            FROM Lead
            WHERE Id = :l.Id
        ];
        System.assertEquals('CUST-999', updatedLead.Account_External_ID__c);
        System.assertEquals('CONT-777', updatedLead.Contact_External_ID__c);
    }

    // --------------------------
    // 2️⃣ POSITIVE TEST → 201 CREATED → UPDATE ACCOUNT ONLY
    // --------------------------
    @IsTest
    static void testUpdateAccount201() {

        Lead l = createTestLead(true, false);

        Test.setMock(HttpCalloutMock.class,
                     new MuleMock(201, '{"customer-guid":"ACCT-UPDATED"}'));

        Test.startTest();
        MuleSoftLeadService.sendLeadsToMuleAsync(new List<Id>{ l.Id });
        Test.stopTest();

        Lead updatedLead = [
            SELECT Account_External_ID__c
            FROM Lead
            WHERE Id = :l.Id
        ];
        System.assertEquals('ACCT-UPDATED', updatedLead.Account_External_ID__c);
    }

    // --------------------------
    // 3️⃣ POSITIVE TEST → UPDATE CONTACT (both GUIDs exist)
    // --------------------------
    @IsTest
    static void testUpdateContact() {

        Lead l = createTestLead(true, true);

        Test.setMock(HttpCalloutMock.class,
                     new MuleMock(200, '{"customer-guid":"NEWCUST", "contact-guid":"NEWCONT"}'));

        Test.startTest();
        MuleSoftLeadService.sendLeadsToMuleAsync(new List<Id>{ l.Id });
        Test.stopTest();

        Lead updatedLead = [
            SELECT Account_External_ID__c, Contact_External_ID__c
            FROM Lead
            WHERE Id = :l.Id
        ];

        System.assertEquals('NEWCUST', updatedLead.Account_External_ID__c);
        System.assertEquals('NEWCONT', updatedLead.Contact_External_ID__c);
    }

    // --------------------------
    // 4️⃣ NEGATIVE TEST → 500 SERVER ERROR → NO UPDATE SHOULD HAPPEN
    // --------------------------
    @IsTest
    static void testServerError500() {

        Lead l = createTestLead(false, false);

        Test.setMock(HttpCalloutMock.class,
                     new MuleMock(500, 'Internal Server Error'));

        Test.startTest();
        MuleSoftLeadService.sendLeadsToMuleAsync(new List<Id>{ l.Id });
        Test.stopTest();

        Lead updatedLead = [
            SELECT Account_External_ID__c, Contact_External_ID__c
            FROM Lead
            WHERE Id = :l.Id
        ];

        System.assertEquals(null, updatedLead.Account_External_ID__c);
        System.assertEquals(null, updatedLead.Contact_External_ID__c);
    }

    // --------------------------
    // 5️⃣ TEST → NO LEAD IDS → NO CALL
    // --------------------------
    @IsTest
    static void testEmptyInput() {

        Test.startTest();
        MuleSoftLeadService.sendLeadsToMuleAsync(new List<Id>());
        Test.stopTest();

        System.assert(true, 'Method executed without error for empty list');
    }
}