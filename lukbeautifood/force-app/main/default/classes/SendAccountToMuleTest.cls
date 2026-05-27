@IsTest
private class SendAccountToMuleTest {

    // =========================================================
    // Utilities
    // =========================================================
    private static String uniqueToken() {
        return String.valueOf(System.now().getTime()) + '-' +
               String.valueOf(Math.abs(Crypto.getRandomInteger()));
    }

    private static String uniqueEmail() {
        return 'test+' + uniqueToken() + '@example.com';
    }

    // =========================================================
    // Picklist helpers
    // =========================================================
    private static String pickFromDescribe(Schema.DescribeFieldResult dfr) {
        if (dfr == null) return null;
        Schema.DisplayType t = dfr.getType();
        if (t != Schema.DisplayType.Picklist && t != Schema.DisplayType.MultiPicklist) return null;

        List<Schema.PicklistEntry> vals = dfr.getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;

        for (Schema.PicklistEntry pe : vals) {
            if (pe.isActive()) return pe.getValue();
        }
        return vals[0].getValue();
    }

    private static String pick(Schema.SObjectField f) {
        return (f == null) ? null : pickFromDescribe(f.getDescribe());
    }

    // Prefer a specific value (e.g., AU) else first active
    private static String pickPicklistPrefer(Map<String, Schema.SObjectField> fmap, String fieldApi, String preferred) {
        if (fmap == null || !fmap.containsKey(fieldApi)) return null;

        Schema.DescribeFieldResult dfr = fmap.get(fieldApi).getDescribe();
        if (dfr == null) return null;

        Schema.DisplayType t = dfr.getType();
        if (t != Schema.DisplayType.Picklist && t != Schema.DisplayType.MultiPicklist) return null;

        List<Schema.PicklistEntry> vals = dfr.getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;

        String firstActive = null;
        for (Schema.PicklistEntry pe : vals) {
            if (!pe.isActive()) continue;
            if (firstActive == null) firstActive = pe.getValue();
            if (!String.isBlank(preferred) && pe.getValue() == preferred) return pe.getValue();
        }
        return firstActive;
    }

    // =========================================================
    // SAFE PUT
    // =========================================================
    private static void safePut(SObject sob, Map<String, Schema.SObjectField> fmap, String fieldApi, Object value) {
        if (sob == null || fmap == null || String.isBlank(fieldApi)) return;
        if (!fmap.containsKey(fieldApi)) return;

        Schema.DescribeFieldResult dfr = fmap.get(fieldApi).getDescribe();
        if (dfr == null) return;
        if (!dfr.isCreateable() || dfr.isCalculated()) return;

        try { sob.put(fieldApi, value); } catch (Exception ignore) {}
    }

    // =========================================================
    // ✅ Insert helper that bypasses Duplicate Rules (Accounts commonly)
    // =========================================================
    private static void insertAllowDuplicates(SObject sob) {
        Database.DMLOptions dmo = new Database.DMLOptions();
        dmo.DuplicateRuleHeader.allowSave = true;
        dmo.DuplicateRuleHeader.runAsCurrentUser = true;
        Database.insert(sob, dmo);
    }

    // =========================================================
    // ✅ REQUIRED FIELD POPULATOR (Schema.SObjectType)
    // - Skips Billing/Shipping State fields to avoid invalid StateCode
    // - Skips External_ID__c so CREATE-path stays CREATE
    // =========================================================
    private static void populateRequiredFieldsStrict(SObject sob, Schema.SObjectType sobjectType) {
        if (sob == null || sobjectType == null) return;

        Set<String> SKIP = new Set<String>{
            'BillingStateCode','ShippingStateCode','BillingState','ShippingState',
            'External_ID__c'
        };

        Schema.DescribeSObjectResult dor = sobjectType.getDescribe();
        Map<String, Schema.SObjectField> fields = dor.fields.getMap();

        for (String api : fields.keySet()) {
            if (SKIP.contains(api)) continue;
            if (sob.get(api) != null) continue;

            Schema.DescribeFieldResult f = fields.get(api).getDescribe();
            if (!f.isCreateable() || f.isCalculated()) continue;
            if (f.isNillable() || f.isDefaultedOnCreate()) continue;

            try {
                switch on f.getType() {
                    when String, TextArea, Phone, Url, EncryptedString {
                        sob.put(api, 'TEST');
                    }
                    when Email {
                        sob.put(api, uniqueEmail());
                    }
                    when Boolean {
                        sob.put(api, true);
                    }
                    when Integer {
                        sob.put(api, 1);
                    }
                    when Double, Currency, Percent {
                        sob.put(api, 1.0);
                    }
                    when Date {
                        sob.put(api, Date.today());
                    }
                    when DateTime {
                        sob.put(api, System.now());
                    }
                    when Picklist, MultiPicklist {
                        String v = pickFromDescribe(f);
                        if (v != null) sob.put(api, v);
                    }
                    when Reference {
                        List<Schema.SObjectType> refs = f.getReferenceTo();
                        if (refs != null && !refs.isEmpty()) {
                            sob.put(api, createMinimalReference(refs[0]));
                        }
                    }
                    when else { }
                }
            } catch (Exception ignore) {}
        }
    }

    // =========================================================
    // ✅ OVERLOAD: allows DescribeSObjectResult to avoid compile errors
    // (Fixes your exact error if your code passes .getDescribe())
    // =========================================================
    private static void populateRequiredFieldsStrict(SObject sob, Schema.DescribeSObjectResult dor) {
        if (sob == null || dor == null) return;
        Schema.SObjectType sot = Schema.getGlobalDescribe().get(dor.getName());
        populateRequiredFieldsStrict(sob, sot);
    }

    // =========================================================
    // Minimal lookup record for required references
    // =========================================================
    private static Id createMinimalReference(Schema.SObjectType refType) {
        Schema.DescribeSObjectResult d = refType.getDescribe();
        Map<String, Schema.SObjectField> fm = d.fields.getMap();
        SObject rec = refType.newSObject();

        if (d.getName() == 'Account') {
            safePut(rec, fm, 'Name', 'Ref Acc ' + uniqueToken());
        } else if (d.getName() == 'Contact') {
            safePut(rec, fm, 'LastName', 'Ref');
            safePut(rec, fm, 'Email', uniqueEmail());
        } else if (d.getName() == 'Lead') {
            safePut(rec, fm, 'LastName', 'Ref');
            safePut(rec, fm, 'Company', 'Ref Co');
            safePut(rec, fm, 'Email', uniqueEmail());
            if (fm.containsKey('Status')) {
                safePut(rec, fm, 'Status', pick(fm.get('Status')));
            }
        } else {
            safePut(rec, fm, 'Name', 'Ref ' + uniqueToken());
        }

        populateRequiredFieldsStrict(rec, refType);

        if (d.getName() == 'Account') insertAllowDuplicates(rec);
        else insert rec;

        return (Id) rec.get('Id');
    }

    // =========================================================
    // Delivery Address
    // =========================================================
    private static Delivery_Address__c createDeliveryAddress() {
        String tok = uniqueToken();
        Delivery_Address__c da = new Delivery_Address__c(
            Name = 'DA ' + tok,
            Address_Name__c = 'DA ' + tok,
            Street_Address_1__c = '1 Main ' + tok,
            City__c = 'Manila',
            Region__c = 'NCR',
            Postal_Code__c = '1000',
            Country__c = 'PH'
        );
        insert da;
        return da;
    }

    // =========================================================
    // HTTP MOCK
    // =========================================================
    private class AccountsMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            String ep = (req.getEndpoint() == null) ? '' : req.getEndpoint().toLowerCase();

            if (!ep.contains('sf_to_mulesoft_jwt_for_accounts')) {
                HttpResponse ok = new HttpResponse();
                ok.setStatusCode(200);
                ok.setBody('{"status":"ok"}');
                return ok;
            }

            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
            String name = (String) body.get('CustomerName');

            if (name != null && name.startsWith('FAIL|')) {
                throw new CalloutException('forced');
            }

            HttpResponse r = new HttpResponse();
            r.setStatusCode(201);
            r.setBody(
                (name != null && name.startsWith('CREATE|'))
                ? '{"customer-guid":"GUID-CREATED"}'
                : '{"customer-guid":"GUID-UPDATED"}'
            );
            return r;
        }
    }

    // =========================================================
    // Account factory
    // =========================================================
    private static Account buildAccount(String marker, Boolean hasExternalId, Id daId) {
        Map<String, Schema.SObjectField> af = Schema.sObjectType.Account.fields.getMap();
        String tok = uniqueToken();

        Account a = new Account(
            Name = marker + tok,
            Phone = '09' + String.valueOf(Math.mod(System.now().getTime(), 1000000000)).leftPad(9, '0'),
            BillingStreet = '1 Billing ' + tok,
            BillingCity = 'Sydney',
            BillingPostalCode = '2000',
            ShippingStreet = '1 Shipping ' + tok,
            ShippingCity = 'Sydney',
            ShippingPostalCode = '2000'
        );

        String auBilling = pickPicklistPrefer(af, 'BillingCountryCode', 'AU');
        if (!String.isBlank(auBilling)) safePut(a, af, 'BillingCountryCode', auBilling);
        else a.BillingCountry = 'Australia';

        String auShipping = pickPicklistPrefer(af, 'ShippingCountryCode', 'AU');
        if (!String.isBlank(auShipping)) safePut(a, af, 'ShippingCountryCode', auShipping);
        else a.ShippingCountry = 'Australia';

        safePut(a, af, 'Default_Delivery_Address__c', daId);
        safePut(a, af, 'Payment_Terms__c', pick(af.get('Payment_Terms__c')));
        safePut(a, af, 'Taxable__c', true);

        if (hasExternalId) safePut(a, af, 'External_ID__c', 'EXIST-' + tok);
        else safePut(a, af, 'External_ID__c', null);

        // ✅ even if someone mistakenly passes getDescribe(), overload makes it compile
        populateRequiredFieldsStrict(a, Schema.sObjectType.Account);

        insertAllowDuplicates(a);
        return a;
    }

    // =========================================================
    // TEST
    // =========================================================
    @IsTest
    static void testSendAccountPayloadAsync_CreateUpdateCatch() {
        Test.setMock(HttpCalloutMock.class, new AccountsMock());

        Delivery_Address__c da = createDeliveryAddress();

        Account aCreate = buildAccount('CREATE|', false, da.Id);
        Account aFail   = buildAccount('FAIL|',   true,  da.Id);
        Account aUpdate = buildAccount('UPDATE|', true,  da.Id);

        String failExtBefore = aFail.External_ID__c;

        Test.startTest();
        SendAccountToMule.sendAccountPayloadAsync(new List<Id>{ aCreate.Id, aFail.Id, aUpdate.Id });
        Test.stopTest();

        Map<Id, Account> res = new Map<Id, Account>([
            SELECT Id, External_ID__c FROM Account
            WHERE Id IN :new List<Id>{ aCreate.Id, aFail.Id, aUpdate.Id }
        ]);

        System.assertEquals('GUID-CREATED', res.get(aCreate.Id).External_ID__c);
        System.assertEquals(failExtBefore, res.get(aFail.Id).External_ID__c);
        System.assertEquals('GUID-UPDATED', res.get(aUpdate.Id).External_ID__c);
    }

    @IsTest
    static void testSendAccountPayloadAsync_Empty_NoThrow() {
        Test.setMock(HttpCalloutMock.class, new AccountsMock());

        Test.startTest();
        SendAccountToMule.sendAccountPayloadAsync(new List<Id>());
        Test.stopTest();

        System.assert(true);
    }
}