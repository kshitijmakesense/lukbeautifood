public with sharing class OrderPageAccountHelper {

    @AuraEnabled(cacheable=true)
    public static List<AccountWrapper> searchAccounts(String searchKey){
        if (String.isBlank(searchKey)) {
            return new List<AccountWrapper>();
        }

        List<Account> accs = [
            SELECT Id, Name, Customer_Code__c, Sales_Group_Name__c, Sell_Price_Tier__c,
                   Sales_Person__c, Delivery_Contact__c, Default_Delivery_Address__c,
                   BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                   Discount__c, Tax_Rate__c, Default_Warehouse__c, Delivery_Method_New__c
            FROM Account
            WHERE Name LIKE :('%' + searchKey + '%')
            ORDER BY Name
            LIMIT 20
        ];

        List<AccountWrapper> wrapList = new List<AccountWrapper>();
        for (Account a : accs) {
            wrapList.add(new AccountWrapper(a));
        }
        return wrapList;
    }

    /**
     * Save an Order and optional OrderItems.
     * Expects requestJson with fields:
     * {
     *   accountId: '001...',
     *   orderDate: '2025-12-03', // optional
     *   taxRate: '10' or 10,
     *   warehouse: 'LUK - Sydney AU',
     *   deliveryMethod: 'Courier',
     *   deliveryAddress: { street, city, state, postalCode, country }  // optional, read-only scenario comes from Account
     *   orderLines: [ { productCode, quantity, unitPrice } , ... ]
     * }
     *
     * Returns map: { success: true/false, orderId: Id, errors: [strings] }
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> saveOrder(String requestJson) {
        Map<String, Object> result = new Map<String,Object>();
        result.put('success', false);
        List<String> errors = new List<String>();

        try {
            if (String.isBlank(requestJson)) {
                errors.add('Empty request');
                result.put('errors', errors);
                return result;
            }

            // parse JSON
            Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(requestJson);

            // required: accountId
            String accountId = (String) payload.get('accountId');
            if (String.isBlank(accountId)) {
                errors.add('AccountId is required.');
                result.put('errors', errors);
                return result;
            }

            // Build Order (standard)
            Order ord = new Order();
            ord.AccountId = accountId;

            // EffectiveDate required on Order; use provided or today
            Date effDate = Date.today();
            if (payload.containsKey('orderDate') && payload.get('orderDate') != null) {
                try {
                    String od = String.valueOf(payload.get('orderDate'));
                    effDate = Date.valueOf(od);
                } catch (Exception ex) {
                    // ignore, keep today
                }
            }
            ord.EffectiveDate = effDate;

            // Set Status (common status = Draft). This may need to match your org's picklist values.
            // If 'Draft' is invalid in your org, change as needed.
            ord.Status = 'Draft';

            // Optional custom fields on Order (match your org): try to set by API names if exists.
            if (payload.containsKey('taxRate') && payload.get('taxRate') != null) {
                // if you have a custom field on Order, like Tax_Rate__c, set it.
                // Use dynamic sObject put to avoid compile-time dependency; update field name if different.
                try {
                    ord.put('Tax_Rate__c', payload.get('taxRate'));
                } catch (Exception e) {
                    // field may not exist; ignore
                }
            }
            if (payload.containsKey('warehouse') && payload.get('warehouse') != null) {
                try { ord.put('Default_Warehouse__c', payload.get('warehouse')); } catch(Exception e){}
            }
            if (payload.containsKey('deliveryMethod') && payload.get('deliveryMethod') != null) {
                try { ord.put('Delivery_Method_New__c', payload.get('deliveryMethod')); } catch(Exception e){}
            }

            // For read-only address fields: optionally map into Order shipping fields if they exist
            if (payload.containsKey('deliveryAddress') && payload.get('deliveryAddress') != null) {
                Map<String,Object> addr = (Map<String,Object>) payload.get('deliveryAddress');
                try {
                    if (addr.containsKey('street')) ord.put('ShippingStreet', addr.get('street'));
                    if (addr.containsKey('city')) ord.put('ShippingCity', addr.get('city'));
                    if (addr.containsKey('state')) ord.put('ShippingState', addr.get('state'));
                    if (addr.containsKey('postalCode')) ord.put('ShippingPostalCode', addr.get('postalCode'));
                    if (addr.containsKey('country')) ord.put('ShippingCountry', addr.get('country'));
                } catch(Exception e){}
            }

            insert ord;

            // Create OrderItems if orderLines present
            List<Object> lines = (List<Object>) payload.get('orderLines');
            List<OrderItem> itemsToInsert = new List<OrderItem>();
            if (lines != null && lines.size() > 0) {
                // We will try to find PricebookEntry using Product2.ProductCode on Standard Pricebook
                // Query pricebook entries for all product codes in one query
                Set<String> codes = new Set<String>();
                for (Object o : lines) {
                    Map<String,Object> l = (Map<String,Object>) o;
                    if (l.containsKey('productCode') && l.get('productCode') != null) {
                        codes.add(String.valueOf(l.get('productCode')));
                    }
                }
                // Query matching products + pricebook entries (standard pricebook)
                Map<String, PricebookEntry> codeToPbe = new Map<String, PricebookEntry>();
                if (!codes.isEmpty()) {
                    // First get standard pricebook id
                    Id standardPBId;
                    try {
                        Pricebook2 pbStd = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1];
                        standardPBId = pbStd.Id;
                    } catch (Exception ex) {
                        standardPBId = null;
                    }

                    if (standardPBId != null) {
                        // Query PricebookEntry joining Product2
                        for (PricebookEntry pbe : [
                            SELECT Id, Product2Id, UnitPrice, Product2.ProductCode
                            FROM PricebookEntry
                            WHERE Pricebook2Id = :standardPBId
                              AND Product2.ProductCode IN :codes
                              AND IsActive = true
                        ]) {
                            codeToPbe.put(String.valueOf(pbe.Product2.ProductCode), pbe);
                        }
                    }
                }

                Integer lineNo = 1;
                for (Object o : lines) {
                    Map<String,Object> l = (Map<String,Object>) o;
                    String code = l.containsKey('productCode') && l.get('productCode') != null ? String.valueOf(l.get('productCode')) : null;
                    Decimal qty = 0;
                    Decimal unitPrice = 0;
                    try { qty = l.containsKey('quantity') && l.get('quantity')!=null ? Decimal.valueOf(String.valueOf(l.get('quantity'))) : 0; } catch(Exception e){}
                    try { unitPrice = l.containsKey('unitPrice') && l.get('unitPrice')!=null ? Decimal.valueOf(String.valueOf(l.get('unitPrice'))) : 0; } catch(Exception e){}

                    if (String.isBlank(code)) {
                        errors.add('Line '+lineNo+': missing productCode, skipped');
                        lineNo++;
                        continue;
                    }

                    PricebookEntry found = codeToPbe.get(code);
                    if (found == null) {
                        errors.add('Line '+lineNo+': No active PricebookEntry found for productCode ' + code + ' (skipped)');
                        lineNo++;
                        continue;
                    }

                    OrderItem oi = new OrderItem();
                    oi.OrderId = ord.Id;
                    oi.PricebookEntryId = found.Id;
                    oi.Quantity = qty > 0 ? (Decimal) qty : 1;
                    // Use provided unitPrice if >0 otherwise PricebookEntry.UnitPrice
                    if (unitPrice != null && unitPrice > 0) oi.UnitPrice = unitPrice;
                    else oi.UnitPrice = found.UnitPrice;
                    itemsToInsert.add(oi);
                    lineNo++;
                }

                if (!itemsToInsert.isEmpty()) {
                    insert itemsToInsert;
                }
            }

            result.put('success', true);
            result.put('orderId', ord.Id);
            if (!errors.isEmpty()) result.put('errors', errors);
            return result;

        } catch (Exception ex) {
            errors.add('Apex exception: ' + ex.getMessage());
            result.put('errors', errors);
            return result;
        }
    }

    // Wrapper class for account search results
    public class AccountWrapper {
        @AuraEnabled public Id accountId;
        @AuraEnabled public String name;
        @AuraEnabled public String customerCode;
        @AuraEnabled public String salesGroup;
        @AuraEnabled public String sellPriceTier;
        @AuraEnabled public String salesPerson;
        @AuraEnabled public String deliveryContact;
        @AuraEnabled public String defaultDeliveryAddress;
        @AuraEnabled public String billingStreet;
        @AuraEnabled public String billingCity;
        @AuraEnabled public String billingState;
        @AuraEnabled public String billingPostalCode;
        @AuraEnabled public String billingCountry;

        // make them string to be safe
        @AuraEnabled public String discount;
        @AuraEnabled public String taxRate;
        @AuraEnabled public String defaultWarehouse;
        @AuraEnabled public String deliveryMethod;

        public AccountWrapper(Account a){
            accountId = a.Id;
            name = a.Name;
            customerCode = a.Customer_Code__c;
            salesGroup = a.Sales_Group_Name__c;
            sellPriceTier = a.Sell_Price_Tier__c;
            salesPerson = a.Sales_Person__c;
            deliveryContact = a.Delivery_Contact__c;
            defaultDeliveryAddress = a.Default_Delivery_Address__c;

            billingStreet = a.BillingStreet;
            billingCity = a.BillingCity;
            billingState = a.BillingState;
            billingPostalCode = a.BillingPostalCode;
            billingCountry = a.BillingCountry;

            discount = String.valueOf(a.Discount__c);
            taxRate = String.valueOf(a.Tax_Rate__c);
            defaultWarehouse = a.Default_Warehouse__c;
            deliveryMethod = a.Delivery_Method_New__c;
        }
    }
}