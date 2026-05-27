@IsTest
private class ContactIntegrationHandlerTest {

    // ----------------------------
    // HTTP CALLOUT MOCK
    // ----------------------------
    private class MuleMockSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"status":"ok"}');
            return res;
        }
    }

    private static void setMock() {
        Test.setMock(HttpCalloutMock.class, new MuleMockSuccess());
    }

    // ----------------------------
    // Test Setup: SAFE hierarchy custom setting seed (no duplicate SetupOwnerId)
    // ----------------------------
    @TestSetup
    static void setupHierarchyCustomerCodeSetting() {
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) {
            cs.Prefix__c      = 'SF-';
            cs.Padding__c     = 6;
            cs.Next_Number__c = 1;
        }
        upsert cs;
    }

    // ----------------------------
    // Helpers
    // ----------------------------
    private static String uniqueEmail() {
        return 'test+' + System.now().getTime() + '+' +
               String.valueOf(Math.abs(Crypto.getRandomInteger())) +
               '@example.com';
    }

    private static String uniquePhone() {
        // 11-digit PH-like number as text: 09XXXXXXXXX
        String nine = String.valueOf(Math.abs(Crypto.getRandomInteger())).leftPad(9, '0').substring(0, 9);
        return '09' + nine;
    }

    private static Account createAccount(String name) {
        Account a = new Account(
            Name = name,
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-' + String.valueOf(Math.abs(Crypto.getRandomInteger())).leftPad(6, '0')
        );
        insert a;
        return a;
    }

    private static Contact createBaseContact(Id accountId) {
        Contact c = new Contact(
            FirstName = 'Juan',
            LastName  = 'Dela Cruz',
            Email     = uniqueEmail(),
            Phone     = uniquePhone(),
            AccountId = accountId
        );
        insert c;
        return c;
    }

    // Build a "new" Contact record safely (no clone) with only compared fields populated.
    private static Contact buildContactForHandler(Contact src) {
        return new Contact(
            Id        = src.Id,
            FirstName = src.FirstName,
            LastName  = src.LastName,
            Email     = src.Email,
            Phone     = src.Phone,
            AccountId = src.AccountId
        );
    }

    // ----------------------------
    // Tests
    // ----------------------------
    @IsTest
    static void testNewContact_AlwaysEnqueues() {
        setMock();

        Account a = createAccount('Acct-New');

        Contact c = new Contact(
            FirstName = 'New',
            LastName  = 'Contact',
            Email     = uniqueEmail(),
            Phone     = uniquePhone(),
            AccountId = a.Id
        );
        insert c;

        List<Contact> newList = [
            SELECT Id, FirstName, LastName, Email, Phone, AccountId
            FROM Contact
            WHERE Id = :c.Id
        ];

        Test.startTest();
        Integer beforeJobs = Limits.getQueueableJobs();
        ContactIntegrationHandler.run(newList, null);
        Integer afterJobs = Limits.getQueueableJobs();
        Test.stopTest();

        System.assertEquals(1, afterJobs - beforeJobs);
    }

    @IsTest
    static void testUpdatedContact_TrackedFieldChanged_Enqueues() {
        setMock();

        Account a = createAccount('Acct-Update');
        Contact base = createBaseContact(a.Id);

        Contact oldCon = [
            SELECT Id, FirstName, LastName, Email, Phone, AccountId
            FROM Contact
            WHERE Id = :base.Id
        ];

        // ✅ build minimal "new" record and change a tracked field
        Contact newCon = buildContactForHandler(oldCon);
        newCon.Email = uniqueEmail();

        Test.startTest();
        Integer beforeJobs = Limits.getQueueableJobs();
        ContactIntegrationHandler.run(
            new List<Contact>{ newCon },
            new Map<Id, Contact>{ oldCon.Id => oldCon }
        );
        Integer afterJobs = Limits.getQueueableJobs();
        Test.stopTest();

        System.assertEquals(1, afterJobs - beforeJobs);
    }

    @IsTest
    static void testUpdatedContact_NoTrackedFieldChanged_DoesNotEnqueue() {
        setMock();

        Account a = createAccount('Acct-NoChange');
        Contact base = createBaseContact(a.Id);

        Contact oldCon = [
            SELECT Id, FirstName, LastName, Email, Phone, AccountId
            FROM Contact
            WHERE Id = :base.Id
        ];

        // ✅ same values
        Contact newCon = buildContactForHandler(oldCon);

        Test.startTest();
        Integer beforeJobs = Limits.getQueueableJobs();
        ContactIntegrationHandler.run(
            new List<Contact>{ newCon },
            new Map<Id, Contact>{ oldCon.Id => oldCon }
        );
        Integer afterJobs = Limits.getQueueableJobs();
        Test.stopTest();

        System.assertEquals(0, afterJobs - beforeJobs);
    }

    @IsTest
    static void testMixedContacts_OnlyChangedOnesCauseEnqueue() {
        setMock();

        Account a1 = createAccount('Acct-Mix-1');

        Contact c1 = createBaseContact(a1.Id);
        Contact c2 = createBaseContact(a1.Id);

        Contact old1 = [
            SELECT Id, FirstName, LastName, Email, Phone, AccountId
            FROM Contact
            WHERE Id = :c1.Id
        ];
        Contact old2 = [
            SELECT Id, FirstName, LastName, Email, Phone, AccountId
            FROM Contact
            WHERE Id = :c2.Id
        ];

        // ✅ Only this one changes
        Contact new1 = buildContactForHandler(old1);
        new1.Phone = uniquePhone();

        // ✅ Unchanged (minimal populated fields, no clone noise)
        Contact new2 = buildContactForHandler(old2);

        Test.startTest();
        Integer beforeJobs = Limits.getQueueableJobs();
        ContactIntegrationHandler.run(
            new List<Contact>{ new1, new2 },
            new Map<Id, Contact>{ old1.Id => old1, old2.Id => old2 }
        );
        Integer afterJobs = Limits.getQueueableJobs();
        Test.stopTest();

        System.assertEquals(
            1,
            afterJobs - beforeJobs,
            'Expected exactly one enqueue because only one contact has tracked changes.'
        );
    }
}