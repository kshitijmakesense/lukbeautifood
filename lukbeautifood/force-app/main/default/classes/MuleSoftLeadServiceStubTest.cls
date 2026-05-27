@IsTest
private class MuleSoftLeadServiceStubTest {

    // ----------------------------
    // Helpers
    // ----------------------------
    private static String validEmail() {
        String uniq = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        return 'test.' + uniq + '@example.com';
    }

    private static String pick(Schema.SObjectField f) {
        Schema.DescribeFieldResult d = f.getDescribe();
        List<Schema.PicklistEntry> vals = d.getPicklistValues();
        if (vals == null || vals.isEmpty()) return null;
        for (Schema.PicklistEntry pe : vals) if (pe.isActive()) return pe.getValue();
        return vals[0].getValue();
    }

    // Best-effort: auto-populate required fields (helps across orgs with extra required fields)
    private static void populateRequiredFields(SObject sobj) {
        Schema.SObjectType t = sobj.getSObjectType();
        Map<String, Schema.SObjectField> fmap = t.getDescribe().fields.getMap();

        for (String api : fmap.keySet()) {
            Schema.DescribeFieldResult d = fmap.get(api).getDescribe();

            if (!d.isCreateable()) continue;
            if (d.isCalculated()) continue;
            if (d.isAutoNumber()) continue;

            Boolean required = !d.isNillable() && !d.isDefaultedOnCreate();
            if (!required) continue;

            if (sobj.get(api) != null) continue;

            Schema.DisplayType dt = d.getType();
            try {
                if (dt == Schema.DisplayType.Boolean) {
                    sobj.put(api, false);
                } else if (dt == Schema.DisplayType.Date) {
                    sobj.put(api, Date.today());
                } else if (dt == Schema.DisplayType.DateTime) {
                    sobj.put(api, System.now());
                } else if (dt == Schema.DisplayType.Currency
                        || dt == Schema.DisplayType.Double
                        || dt == Schema.DisplayType.Percent) {
                    sobj.put(api, 1.0);
                } else if (dt == Schema.DisplayType.Integer) {
                    sobj.put(api, 1);
                } else if (dt == Schema.DisplayType.Long) {
                    sobj.put(api, 1L);
                } else if (dt == Schema.DisplayType.Email) {
                    sobj.put(api, validEmail());
                } else if (dt == Schema.DisplayType.Phone) {
                    sobj.put(api, '09171234567');
                } else if (dt == Schema.DisplayType.Url) {
                    sobj.put(api, 'https://example.com');
                } else if (dt == Schema.DisplayType.Picklist) {
                    sobj.put(api, pick(fmap.get(api)));
                } else if (dt == Schema.DisplayType.MultiPicklist) {
                    String v = pick(fmap.get(api));
                    if (v != null) sobj.put(api, v);
                } else if (dt == Schema.DisplayType.TextArea
                        || dt == Schema.DisplayType.String
                        || dt == Schema.DisplayType.EncryptedString) {
                    sobj.put(api, 'Test');
                }
            } catch (Exception e) {
                // Ignore any field we can't safely populate.
            }
        }
    }

    private static Lead makeLead() {
        Lead l = new Lead(
            LastName = 'Test Lead',
            Company  = 'Test Company',
            Email    = validEmail()
        );

        // Status is almost always required on Lead
        try {
            l.Status = pick(Lead.Status);
        } catch (Exception e) { }

        populateRequiredFields(l);
        return l;
    }

    // ----------------------------
    // Tests
    // ----------------------------
    @IsTest
    static void test_sendLeadsToMuleAsync_addsIds() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = makeLead();
        insert l;

        Test.startTest();
        MuleSoftLeadServiceStub.sendLeadsToMuleAsync(new List<Id>{ l.Id });
        Test.stopTest();

        System.assertEquals(1, MuleSoftLeadServiceStub.sentLeads.size(), 'Should have recorded one Id');
        System.assertEquals(l.Id, MuleSoftLeadServiceStub.sentLeads[0], 'Should record the Lead Id passed in');
    }

    @IsTest
    static void test_sendLeadsToMuleAsync_withPayload_addsIds() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l1 = makeLead();
        Lead l2 = makeLead();
        insert new List<Lead>{ l1, l2 };

        String payloadJson = '{"dummy":"payload"}';

        Test.startTest();
        MuleSoftLeadServiceStub.sendLeadsToMuleAsync(new List<Id>{ l1.Id, l2.Id }, payloadJson);
        Test.stopTest();

        System.assertEquals(2, MuleSoftLeadServiceStub.sentLeads.size(), 'Should record both Ids');
        System.assert(MuleSoftLeadServiceStub.sentLeads.contains(l1.Id), 'Should contain Lead 1');
        System.assert(MuleSoftLeadServiceStub.sentLeads.contains(l2.Id), 'Should contain Lead 2');
    }

    @IsTest
    static void test_sendLeadsToMuleAsync_nullList_isSafe() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Test.startTest();
        MuleSoftLeadServiceStub.sendLeadsToMuleAsync(null);
        MuleSoftLeadServiceStub.sendLeadsToMuleAsync(null, null);
        Test.stopTest();

        System.assertEquals(0, MuleSoftLeadServiceStub.sentLeads.size(), 'Null inputs should not add anything');
    }
}