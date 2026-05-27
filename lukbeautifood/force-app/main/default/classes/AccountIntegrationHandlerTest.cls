@IsTest
private class AccountIntegrationHandlerTest {

    private class GenericHttpMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"ok":true}');
            return res;
        }
    }

    // ✅ Correct Describe usage for BillingCountryCode picklist
    private static String getValidBillingCountryCode() {
        Schema.DescribeFieldResult d = Account.BillingCountryCode.getDescribe();
        List<Schema.PicklistEntry> entries = d.getPicklistValues();

        for (Schema.PicklistEntry e : entries) {
            if (e != null && e.isActive()) {
                return e.getValue(); // guaranteed valid for restricted picklist
            }
        }
        return null; // if none exist, don't set the field
    }

    private static Account buildAccount(String name) {
        Account a = new Account();
        a.Name = name;

        // Keep these only if your org requires address fields via validation rules
        a.BillingStreet = '123 Test St';
        a.BillingCity   = 'Makati';

        String code = getValidBillingCountryCode();
        if (!String.isBlank(code)) {
            a.BillingCountryCode = code;
        }

        return a;
    }

    @IsTest
    static void testNewAccount_EnqueuesQueueable() {
        Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

        Test.startTest();

        Account acc = buildAccount('New Acc');
        // External_ID__c is null => new account branch
        insert acc;

        AccountIntegrationHandler.run(new List<Account>{ acc }, null);

        System.assert(
            Limits.getQueueableJobs() >= 1,
            'Expected at least 1 Queueable job enqueued for new account'
        );

        Test.stopTest();
    }

    @IsTest
    static void testUpdatedAccount_RelevantChange_EnqueuesQueueable() {
        Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

        Account acc = buildAccount('Existing Acc');
        acc.External_ID__c = 'UL-123';
        acc.Customer_Code_SF__c = 'SF-000001';
        insert acc;

        Account oldAcc = [
            SELECT Id, Name, External_ID__c, GST_VAT_Number__c, Is_Obsoleted__c, Taxable__c,
                   Bank_Name__c, Bank_Account__c, Payment_Terms__c, Customer_Code_SF__c
            FROM Account WHERE Id = :acc.Id
        ];

        // change monitored field
        acc.Customer_Code_SF__c = 'SF-000002';
        update acc;

        Account newAcc = [
            SELECT Id, Name, External_ID__c, GST_VAT_Number__c, Is_Obsoleted__c, Taxable__c,
                   Bank_Name__c, Bank_Account__c, Payment_Terms__c, Customer_Code_SF__c
            FROM Account WHERE Id = :acc.Id
        ];

        Test.startTest();
        AccountIntegrationHandler.run(
            new List<Account>{ newAcc },
            new Map<Id, Account>{ oldAcc.Id => oldAcc }
        );

        System.assert(
            Limits.getQueueableJobs() >= 1,
            'Expected Queueable enqueue for monitored field change'
        );
        Test.stopTest();
    }

    @IsTest
    static void testUpdatedAccount_NoRelevantChange_NoEnqueue() {
        Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

        Account acc = buildAccount('No Change Acc');
        acc.External_ID__c = 'UL-999';
        acc.Customer_Code_SF__c = 'SF-000010';
        insert acc;

        Account oldAcc = [
            SELECT Id, Name, External_ID__c, GST_VAT_Number__c, Is_Obsoleted__c, Taxable__c,
                   Bank_Name__c, Bank_Account__c, Payment_Terms__c, Customer_Code_SF__c
            FROM Account WHERE Id = :acc.Id
        ];

        Account newAcc = oldAcc.clone(false, true, true, true);

        Test.startTest();
        AccountIntegrationHandler.run(
            new List<Account>{ newAcc },
            new Map<Id, Account>{ oldAcc.Id => oldAcc }
        );

        System.assertEquals(
            0,
            Limits.getQueueableJobs(),
            'Expected NO Queueable job when no monitored fields changed'
        );
        Test.stopTest();
    }
}