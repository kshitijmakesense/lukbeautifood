@IsTest
private class ContactSyncToMuleQueueableTest {

    // ==========================================
    // ✅ TestSetup: Seed hierarchy Customer Code setting
    // ==========================================
    @TestSetup
    static void setupCustomerCodeHierarchy() {
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) cs.Next_Number__c = 1;
        if (String.isBlank(cs.Prefix__c)) cs.Prefix__c = 'SF-';
        if (cs.Padding__c == null) cs.Padding__c = 6;
        upsert cs;
    }

    // ==========================================
    // Helpers
    // ==========================================
    private static String uniqueEmail() {
        return 'test+' + System.now().getTime() + '.' +
            String.valueOf(Math.abs(Crypto.getRandomInteger())) + '@example.com';
    }

    // ✅ Picklist-safe helper (FIELD TOKEN)
    private static String anyPicklistValue(Schema.SObjectField f, String preferred) {
        if (f == null) return null;

        Schema.DescribeFieldResult dfr = f.getDescribe();
        if (dfr.getType() != Schema.DisplayType.Picklist) return null;

        List<Schema.PicklistEntry> vals = dfr.getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;

        if (!String.isBlank(preferred)) {
            for (Schema.PicklistEntry pe : vals) {
                if (pe.isActive() && pe.getValue() != null &&
                    pe.getValue().toLowerCase() == preferred.toLowerCase()) {
                    return pe.getValue();
                }
            }
        }
        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    // Case-insensitive header getter
    private static String getHeaderCI(HttpRequest req, String name) {
        String v = req.getHeader(name);
        if (v != null) return v;

        // common casing variants
        v = req.getHeader(name.toLowerCase());
        if (v != null) return v;

        // Try Title-Case variant (e.g., Content-Type)
        String title = '';
        for (String part : name.split('-')) {
            if (part.length() == 0) continue;
            title += part.substring(0,1).toUpperCase() + part.substring(1).toLowerCase() + '-';
        }
        if (title.endsWith('-')) title = title.substring(0, title.length()-1);

        v = req.getHeader(title);
        return v;
    }

    // ==========================================
    // 🔥 MULTI-ENDPOINT MOCK (STRICT ONLY for Contact NC)
    // ==========================================
    private class MultiEndpointMock implements HttpCalloutMock {
        private Boolean expectExistingContact;

        public MultiEndpointMock(Boolean expectExistingContact) {
            this.expectExistingContact = expectExistingContact;
        }

        public HTTPResponse respond(HTTPRequest req) {
            String ep = req.getEndpoint();
            if (ep == null) ep = '';

            // ✅ IMPORTANT: Match your exact Named Credential from earlier code
            // (your previous strict mock used this exact endpoint)
            Boolean isContactsCall = (ep == 'callout:SF_to_Mulesoft_JWT_For_Contacts');

            if (isContactsCall) {
                System.assertEquals('POST', req.getMethod(), 'Expected POST for Contacts callout');

                String ct = getHeaderCI(req, 'Content-Type');
                System.assert(
                    ct != null && ct.toLowerCase().contains('application/json'),
                    'Content-Type must contain application/json. Actual: ' + ct
                );

                String xAction = getHeaderCI(req, 'x-action');
                System.assert(
                    !String.isBlank(xAction),
                    'x-action header must be present'
                );

                // allow update/create (some implementations use create for new)
                String xa = xAction.toLowerCase();
                System.assert(
                    xa == 'update' || xa == 'create',
                    'x-action must be create/update. Actual: ' + xAction
                );

                if (expectExistingContact) {
                    String cg = getHeaderCI(req, 'contact-guid');
                    System.assert(!String.isBlank(cg), 'Existing contact must send contact-guid header');
                }

                String custGuid = getHeaderCI(req, 'customer-guid');
                System.assertEquals(
                    'MOCK-CUST-GUID-123',
                    custGuid,
                    'customer-guid header mismatch'
                );

                String body = req.getBody();
                System.assert(!String.isBlank(body), 'Request body must not be blank');

                // Validate JSON + basic keys (don’t over-assert org-dependent payload differences)
                Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(body);
                System.assert(payload.containsKey('FirstName'), 'Payload must include FirstName');
                System.assert(payload.containsKey('LastName'),  'Payload must include LastName');
                System.assert(payload.containsKey('Email'),     'Payload must include Email');
                System.assert(payload.containsKey('CustomerCode'), 'Payload must include CustomerCode');

                HttpResponse res = new HttpResponse();
                res.setStatusCode(201);
                res.setBody('{"contact-guid":"MOCK-CONTACT-GUID-999"}');
                return res;
            }

            // Any other callout endpoint -> return OK, no assertions
            HttpResponse ok = new HttpResponse();
            ok.setStatusCode(200);
            ok.setBody('{"status":"ok"}');
            return ok;
        }
    }

    // ==========================================
    // TEST DATA
    // ==========================================
    private static Account createAccount() {

        String paymentTerms = anyPicklistValue(Account.Payment_Terms__c, 'Prepaid');

        Account a = new Account(
            Name = 'Luk Test Account',
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'CUST-0001',
            External_ID__c = 'MOCK-CUST-GUID-123',

            GST_VAT_Number__c = 'GST-123',
            Is_Obsoleted__c = false,
            Taxable__c = true,
            Bank_Name__c = 'Test Bank',
            Bank_Account__c = '123456',
            Payment_Terms__c = paymentTerms,

            BillingStreet = '1 Main St',
            BillingCity = 'Manila',
            BillingPostalCode = '1000',
            ShippingStreet = '1 Main St',
            ShippingCity = 'Manila',
            ShippingPostalCode = '1000',

            // ✅ IMPORTANT:
            // Do NOT set BillingCountryCode / BillingStateCode.
            // Your org automation is forcing BillingStateCode=AC; that explodes if you set PH.
            // Let automation populate values safely.
            BillingCountry = null,
            BillingState   = null,
            ShippingCountry = null,
            ShippingState   = null
        );

        insert a;
        return a;
    }

    // ==========================================
    // ✅ NEW CONTACT TEST
    // ==========================================
    @IsTest
    static void testNewContact_RequestBodyAndHeaders() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock(false));

        Account a = createAccount();

        Contact c = new Contact(
            FirstName = 'New',
            LastName = 'Contact',
            Email = uniqueEmail(),
            Phone = '09170000000',
            MobilePhone = '09990000000',
            AccountId = a.Id
        );
        insert c;

        Test.startTest();
        System.enqueueJob(new ContactSyncToMuleQueueable(new List<Id>{ c.Id }));
        Test.stopTest();

        Contact updated = [SELECT External_ID__c FROM Contact WHERE Id = :c.Id];
        System.assertEquals('MOCK-CONTACT-GUID-999', updated.External_ID__c);
    }

    // ==========================================
    // ✅ EXISTING CONTACT TEST
    // ==========================================
    @IsTest
    static void testExistingContact_RequestBodyAndHeaders() {
        Test.setMock(HttpCalloutMock.class, new MultiEndpointMock(true));

        Account a = createAccount();

        Contact c = new Contact(
            FirstName = 'Existing',
            LastName = 'Contact',
            Email = uniqueEmail(),
            Phone = '09171111111',
            AccountId = a.Id,
            External_ID__c = 'OLD-GUID-123'
        );
        insert c;

        Test.startTest();
        System.enqueueJob(new ContactSyncToMuleQueueable(new List<Id>{ c.Id }));
        Test.stopTest();

        Contact updated = [SELECT External_ID__c FROM Contact WHERE Id = :c.Id];
        System.assertEquals('MOCK-CONTACT-GUID-999', updated.External_ID__c);
    }
}