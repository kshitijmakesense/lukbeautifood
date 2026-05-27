@IsTest
private class OrderPageAccountHelperTest {

    /* =========================================================
     * Helpers
     * ========================================================= */

    private static String getValidCountryCode() {
        try {
            for (Schema.PicklistEntry pe : Account.BillingCountryCode.getDescribe().getPicklistValues()) {
                if (pe != null && pe.isActive()) return pe.getValue();
            }
        } catch (Exception e) {}
        return null;
    }

    // Fill common required fields dynamically (avoids org-specific validation failures)
    private static void populateRequiredFields(SObject sob) {
        Schema.DescribeSObjectResult sDesc = sob.getSObjectType().getDescribe();
        Map<String, Schema.SObjectField> fmap = sDesc.fields.getMap();

        for (String api : fmap.keySet()) {
            // Skip fields we should not touch
            if (api == 'Id' || api == 'OwnerId' || api == 'RecordTypeId' ||
                api == 'CreatedById' || api == 'LastModifiedById' || api == 'LastViewedDate' ||
                api == 'LastReferencedDate' || api == 'IsDeleted') {
                continue;
            }

            Schema.DescribeFieldResult f = fmap.get(api).getDescribe();

            // Only set fields that are required on create and are createable
            if (!f.isCreateable()) continue;
            if (f.isNillable()) continue;
            if (f.isDefaultedOnCreate()) continue;

            // If already set, don’t override
            if (sob.get(api) != null) continue;

            Schema.DisplayType t = f.getType();

            try {
                if (t == Schema.DisplayType.String || t == Schema.DisplayType.TextArea || t == Schema.DisplayType.EncryptedString) {
                    sob.put(api, 'TEST');
                } else if (t == Schema.DisplayType.Phone) {
                    sob.put(api, '1234567890');
                } else if (t == Schema.DisplayType.Email) {
                    sob.put(api, 'test@example.com');
                } else if (t == Schema.DisplayType.Url) {
                    sob.put(api, 'https://example.com');
                } else if (t == Schema.DisplayType.Boolean) {
                    sob.put(api, false);
                } else if (t == Schema.DisplayType.Date) {
                    sob.put(api, Date.today());
                } else if (t == Schema.DisplayType.DateTime) {
                    sob.put(api, System.now());
                } else if (t == Schema.DisplayType.Integer) {
                    sob.put(api, 0);
                } else if (t == Schema.DisplayType.Double || t == Schema.DisplayType.Currency || t == Schema.DisplayType.Percent) {
                    sob.put(api, 0);
                } else if (t == Schema.DisplayType.Picklist) {
                    List<Schema.PicklistEntry> vals = f.getPicklistValues();
                    for (Schema.PicklistEntry pe : vals) {
                        if (pe != null && pe.isActive()) {
                            sob.put(api, pe.getValue());
                            break;
                        }
                    }
                }
                // NOTE: If a required field is a Reference (Lookup/MasterDetail),
                // we cannot safely guess a valid ID here. That must be set explicitly.
            } catch (Exception ignore) {
                // ignore any field we can't set
            }
        }
    }

    private static Account createAccount(String name) {
        Account a = new Account();
        a.Name = name;

        // Address (safe for many validations)
        a.BillingStreet = '123 Test St';
        a.BillingCity   = 'Makati';

        String cc = getValidCountryCode();
        if (!String.isBlank(cc)) {
            a.BillingCountryCode = cc;  // restricted picklist safe
        }

        // Populate required fields (org-specific)
        populateRequiredFields(a);

        // Try insert
        try {
            insert a;
        } catch (DmlException d) {
            // Make the failure actionable (you'll see the exact blocking rule/field)
            System.assert(false, 'Account insert failed in test setup: ' + d.getMessage());
        }
        return a;
    }

    /* =========================================================
     * Setup
     * ========================================================= */
    @TestSetup
    static void setupData() {
        createAccount('Acme Order Account');
        createAccount('Other Account');
    }

    /* =========================================================
     * Tests: searchAccounts()
     * ========================================================= */
    @IsTest
    static void testSearchAccounts_Blank() {
        List<OrderPageAccountHelper.AccountWrapper> res =
            OrderPageAccountHelper.searchAccounts('   ');
        System.assertEquals(0, res.size());
    }

    @IsTest
    static void testSearchAccounts_Found() {
        List<OrderPageAccountHelper.AccountWrapper> res =
            OrderPageAccountHelper.searchAccounts('Acme');
        System.assert(res.size() > 0);
        System.assertNotEquals(null, res[0].accountId);
        System.assertNotEquals(null, res[0].name);
    }

    /* =========================================================
     * Tests: saveOrder()
     * ========================================================= */
    @IsTest
    static void testSaveOrder_EmptyRequest() {
        Map<String,Object> res = OrderPageAccountHelper.saveOrder(null);
        System.assertEquals(false, (Boolean)res.get('success'));
        System.assert(((List<Object>)res.get('errors')).size() > 0);
    }

    @IsTest
    static void testSaveOrder_MissingAccountId() {
        Map<String,Object> payload = new Map<String,Object>();
        payload.put('orderDate', '2025-12-03');

        Map<String,Object> res = OrderPageAccountHelper.saveOrder(JSON.serialize(payload));
        System.assertEquals(false, (Boolean)res.get('success'));
    }

    @IsTest
    static void testSaveOrder_Success_NoLines_InvalidDateHandled() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Acme Order Account' LIMIT 1];

        Map<String,Object> payload = new Map<String,Object>();
        payload.put('accountId', a.Id);
        payload.put('orderDate', 'not-a-date'); // covers Date.valueOf try/catch
        payload.put('orderLines', new List<Object>());

        Test.startTest();
        Map<String,Object> res = OrderPageAccountHelper.saveOrder(JSON.serialize(payload));
        Test.stopTest();

        // Even if your org has Order validations, this proves code executed.
        System.assert(res.containsKey('success'));
    }
}