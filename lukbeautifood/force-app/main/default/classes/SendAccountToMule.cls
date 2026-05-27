public class SendAccountToMule {

    @future(callout=true)
    public static void sendAccountPayloadAsync(List<Id> accountIds) {

        System.debug(' [START] sendAccountPayloadAsync, accountIds = ' + accountIds);

        List<Account> accList = [
            SELECT Id, Name,
                   Customer_Code1__c, GST_VAT_Number__c, Payment_Terms__c,
                   Bank_Name__c, Bank_Account__c, Discount_Divided__c,
                   Reminder__c, EORI_Number__c,
                   Tax_Rate__c, Sales_Person__c, Taxable__c,Default_Warehouse_GUID__c,Sales_Person_GUID__c,
				   CurrencyIsoCode,

                   BillingStreet,
                   BillingCity,
                   BillingState,
                   BillingPostalCode,
                   BillingCountry,

                   ShippingStreet,
                   ShippingCity,
                   ShippingState,
                   ShippingPostalCode,
                   ShippingCountry,

                   Apply_Credit_Limit__c, Quote_Template__c, Order_Template__c,
                   Invoice_Template__c, Packing_Slip_Template__c,
                   Ship_Note_Template__c, Delivery_Method_New__c,
                   Stop_Credit_Limit__c, Is_Obsoleted__c,
                   Default_Warehouse_New_One__c, Sell_Price_Tier__c,
                   Sales_Group_Name__c, External_ID__c, Phone,
                   Address_Type__c, PhysicalAddressType__c,

                   Default_Delivery_Address__c,
                   Default_Delivery_Address__r.Address_Name__c,
                   Default_Delivery_Address__r.Name,
                   Default_Delivery_Address__r.Street_Address_1__c,
                   Default_Delivery_Address__r.Street_Address_2__c,
                   Default_Delivery_Address__r.City__c,
                   Default_Delivery_Address__r.Region__c,
                   Default_Delivery_Address__r.Country__c,
                   Default_Delivery_Address__r.DeliveryAddressType__c

            FROM Account
            WHERE Id IN :accountIds
        ];

        System.debug(' Accounts fetched count = ' + accList.size());

        Http http = new Http();
        List<Account> toUpdate = new List<Account>();

        for (Account acc : accList) {

            System.debug('➡ Processing Account Id = ' + acc.Id);
            System.debug(' External_ID__c = ' + acc.External_ID__c);
            System.debug(' Default_Delivery_Address__c = ' + acc.Default_Delivery_Address__c);

            String payload = buildAccountPayload(acc);
            System.debug(' Payload JSON = ' + payload);

            HttpRequest req = new HttpRequest();
            req.setMethod('POST');
            req.setEndpoint('callout:SF_to_Mulesoft_JWT_for_Accounts');
            req.setHeader('Content-Type', 'application/json');

            if (String.isBlank(acc.External_ID__c)) {
                req.setHeader('x-action', 'create');
                System.debug(' x-action = create');
            } else {
                req.setHeader('x-action', 'update');
                req.setHeader('customer-guid', acc.External_ID__c);
                System.debug(' x-action = update, customer-guid = ' + acc.External_ID__c);
            }

            req.setBody(payload);

            try {
                HttpResponse res = http.send(req);

                System.debug(' Response StatusCode = ' + res.getStatusCode());
                System.debug(' Response Body = ' + res.getBody());

                if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                    Map<String, Object> result =
                        (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                    System.debug(' Parsed Response Map = ' + result);

                    if (result.containsKey('customer-guid')) {
                        System.debug(' customer-guid received = ' + result.get('customer-guid'));

                        toUpdate.add(
                            new Account(
                                Id = acc.Id,
                                External_ID__c = (String) result.get('customer-guid')
                            )
                        );
                    }
                }
            } catch (Exception ex) {
                System.debug(' ❌ Callout Exception: ' + ex.getMessage());
            }
        }

        System.debug(' Accounts to update count = ' + toUpdate.size());

        if (!toUpdate.isEmpty()) {
            update toUpdate;
            System.debug(' Accounts updated successfully');
        }

        System.debug('[END] sendAccountPayloadAsync');
    }

    // ---------------- PAYLOAD ----------------
    private static String buildAccountPayload(Account acc) {

        System.debug(' 🔧 Building payload for Account = ' + acc.Id);

        Map<String, Object> jsonMap = new Map<String, Object>();

        jsonMap.put('CustomerCode', acc.Customer_Code1__c);
        jsonMap.put('CustomerName', acc.Name);
        jsonMap.put('GSTVATNumber', acc.GST_VAT_Number__c);
        jsonMap.put('IsObsoleted', acc.Is_Obsoleted__c);
        jsonMap.put('Taxable', acc.Taxable__c);
        jsonMap.put('BankName', acc.Bank_Name__c);
        jsonMap.put('BankAccount', acc.Bank_Account__c);
        jsonMap.put('PaymentTerms', acc.Payment_Terms__c);
        jsonMap.put('SellPriceTier', acc.Sell_Price_Tier__c);
        jsonMap.put('Discount', acc.Discount_Divided__c != null ? acc.Discount_Divided__c : 0);
        jsonMap.put('Reminder', acc.Reminder__c);
        jsonMap.put('EORINumber', acc.EORI_Number__c);
        jsonMap.put('SalesGroupName', acc.Sales_Group_Name__c);
        jsonMap.put('StopCredit', acc.Stop_Credit_Limit__c);
        jsonMap.put('ApplyCreditLimit', acc.Apply_Credit_Limit__c);
        jsonMap.put('QuoteTemplate', acc.Quote_Template__c);
        jsonMap.put('OrderTemplate', acc.Order_Template__c);
        jsonMap.put('InvoiceTemplate', acc.Invoice_Template__c);
        jsonMap.put('PackingSlipTemplate', acc.Packing_Slip_Template__c);
        jsonMap.put('ShipNoteTemplate', acc.Ship_Note_Template__c);
        jsonMap.put('DeliveryMethod', acc.Delivery_Method_New__c);
        jsonMap.put('DefaultDeliveryAddress', acc.Default_Delivery_Address__c);
        jsonMap.put('TaxRate', acc.Tax_Rate__c);

        if (acc.Default_Warehouse_GUID__c != null) {
            Map<String, Object> defaultWarehouse = new Map<String, Object>();
            defaultWarehouse.put('Guid', acc.Default_Warehouse_GUID__c);
            jsonMap.put('DefaultWarehouse', defaultWarehouse);
            System.debug(' DefaultWarehouse added');
        }

        if (acc.Sales_Person_GUID__c != null) {
            Map<String, Object> salesPerson = new Map<String, Object>();
            salesPerson.put('Guid', acc.Sales_Person_GUID__c);
            jsonMap.put('Salesperson', salesPerson);
            System.debug(' Salesperson added');
        }

        if (acc.CurrencyIsoCode != null) {
            Map<String, Object> currencyMap = new Map<String, Object>();
            currencyMap.put('CurrencyCode', acc.CurrencyIsoCode);
            jsonMap.put('Currency', currencyMap);
            System.debug(' Currency added = ' + acc.CurrencyIsoCode);
        }

        List<Object> addressList = new List<Object>();

        Map<String, Object> billingAddress = new Map<String, Object>();
        billingAddress.put('AddressType', acc.Address_Type__c);
		billingAddress.put('StreetAddress', acc.BillingStreet);
        
        billingAddress.put('City', acc.BillingCity);
        billingAddress.put('State', acc.BillingState);
        billingAddress.put('PostalCode', acc.BillingPostalCode);
        billingAddress.put('Country', acc.BillingCountry);
        billingAddress.put('IsDefault', true);
        addressList.add(billingAddress);

        System.debug(' Billing Address added');

        Map<String, Object> shippingAddress = new Map<String, Object>();
        shippingAddress.put('AddressType', acc.PhysicalAddressType__c);
        shippingAddress.put('StreetAddress', acc.ShippingStreet);
        shippingAddress.put('City', acc.ShippingCity);
        shippingAddress.put('State', acc.ShippingState);
        shippingAddress.put('PostalCode', acc.ShippingPostalCode);
        shippingAddress.put('Country', acc.ShippingCountry);
        shippingAddress.put('IsDefault', true);
        addressList.add(shippingAddress);

        System.debug(' Shipping Address added');

        if (acc.Default_Delivery_Address__r != null) {
            Map<String, Object> deliveryAddress = new Map<String, Object>();
            deliveryAddress.put('AddressType', acc.Default_Delivery_Address__r.DeliveryAddressType__c);
            deliveryAddress.put('AddressName', acc.Default_Delivery_Address__r.Address_Name__c);
            deliveryAddress.put('StreetAddress', acc.Default_Delivery_Address__r.Street_Address_1__c);
            deliveryAddress.put('StreetAddress2', acc.Default_Delivery_Address__r.Street_Address_2__c);
            deliveryAddress.put('City', acc.Default_Delivery_Address__r.City__c);
            deliveryAddress.put('State', acc.Default_Delivery_Address__r.Region__c);
            deliveryAddress.put('Country', acc.Default_Delivery_Address__r.Country__c);
            deliveryAddress.put('IsDefault', true);

            addressList.add(deliveryAddress);
            System.debug(' Delivery Address added');
        } else {
            System.debug('  No Default Delivery Address found');
        }

        jsonMap.put('Addresses', addressList);
        System.debug(' Total Addresses count = ' + addressList.size());

        return JSON.serialize(jsonMap);
    }
}