@IsTest
private class LookupControllerProductTest {

    @TestSetup
    static void setupData() {

        // Product for Product2 branch
        Product2 p = new Product2(
            Name = 'Test Product Alpha',
            ProductCode = 'TP-001',
            IsActive = true,
            Default_Sell_Price__c = 100,
            Pack_Size__c = 1,
            Available_Quantity__c = 50
        );
        insert p;

        // Lead for non-Product branch
        Lead l = new Lead(
            LastName = 'Test Lead Alpha',
            Company  = 'Test Company',
            Status   = 'Open - Not Contacted',
            Email    = 'testlead.alpha@example.com'
        );
        insert l;
    }

    @IsTest
    static void testBlankInputs_ReturnsEmpty() {
        Test.startTest();
        List<sObject> res1 = LookupControllerProduct.searchRecords(null, 'test');
        List<sObject> res2 = LookupControllerProduct.searchRecords('Product2', null);
        List<sObject> res3 = LookupControllerProduct.searchRecords('', '');
        Test.stopTest();

        System.assertEquals(0, res1.size());
        System.assertEquals(0, res2.size());
        System.assertEquals(0, res3.size());
    }

    @IsTest
    static void testProductSearch_ReturnsProducts() {
        Test.startTest();
        List<sObject> results = LookupControllerProduct.searchRecords('Product2', 'Alpha');
        Test.stopTest();

        System.assert(results.size() > 0);

        Product2 p = (Product2) results[0];
        System.assertNotEquals(null, p.Name);
        System.assertNotEquals(null, p.ProductCode);
    }

    @IsTest
    static void testOtherObjectSearch_ReturnsLead() {
        Test.startTest();
        List<sObject> results = LookupControllerProduct.searchRecords('Lead', 'Alpha');
        Test.stopTest();

        System.assert(results.size() > 0);

        Lead l = (Lead) results[0];
        System.assertNotEquals(null, l.Id);
        System.assertNotEquals(null, l.Name);
    }

    @IsTest
    static void testInvalidObject_ThrowsAuraHandledException() {
        Boolean thrown = false;

        Test.startTest();
        try {
            LookupControllerProduct.searchRecords('Invalid_Object__c', 'Test');
            System.assert(false, 'Expected AuraHandledException, but no exception was thrown.');
        } catch (AuraHandledException ex) {
            thrown = true;
            // ✅ Do NOT assert on message; your org returns "Script-thrown exception"
        } catch (Exception ex) {
            System.assert(false,
                'Expected AuraHandledException, but got: ' + ex.getTypeName() + ' - ' + ex.getMessage()
            );
        } finally {
            Test.stopTest();
        }

        System.assertEquals(true, thrown, 'AuraHandledException should be thrown for invalid object.');
    }
}