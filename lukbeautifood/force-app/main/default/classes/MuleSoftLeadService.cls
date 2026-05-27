public with sharing class MuleSoftLeadService {
    
    @future(callout=true)
    public static void sendLeadsToMuleAsync(List<Id> leadIds) {
        if (leadIds == null || leadIds.isEmpty()) return;
        
        List<Lead> leads = [
            SELECT Id, Name, Customer_Name__c, Customer_Type__c, Email, Phone, MobilePhone,
            Discount_Divided__c, Reminder__c, EORI_Number__c, GST_VAT_Number__c, Payment_Terms__c,
            Bank_Name__c, Bank_Account__c, Sell_Price_Tier__c, Sales_Group_Name__c, Stop_Credit__c,
            Website, Street, City, State, PostalCode, Country, Delivery_Instructions__c, FirstName, LastName, 
            Customer_Code_SF__c, Account_External_ID__c, Contact_External_ID__c, Notes__c,
            Default_Currency_del__c, Shipping__c, Ordering__c, Invoicing__c, Email_CC_Address__c, Tax_Code__c,
            Taxable__c, Tax_Rate__c, IsObsoleted__c,CurrencyIsoCode,Default_Warehouse_GUID__c,Sales_Person_GUID__c,

            //Address Type Fields
 //Physical 
    Physical_Address__Street__s,
    Physical_Street_Address_2__c,
    Physical_Address__City__s,
    Physical_Address__CountryCode__s,
    Physical_Address__PostalCode__s,
    Physical_Address_Name__c,
    PhysicalAddressType__c,
    Physical_Address__StateCode__s,

    //Postal
    Postal_Address__Street__s,
    Postal_Street_Address_2__c,
    Postal_Address__City__s,
    Postal_Address__CountryCode__s,
    Postal_Address__PostalCode__s,
    Postal_Address_Name__c,
    Postal_Address_Type__c,
    Postal_Address__StateCode__s,

//delivery fields
Default_Delivery_Address__c,
Default_Delivery_Address__r.DeliveryAddressType__c,
Default_Delivery_Address__r.Address_Name__c,
Default_Delivery_Address__r.Name,
Default_Delivery_Address__r.Street_Address_1__c,
Default_Delivery_Address__r.Street_Address_2__c,
Default_Delivery_Address__r.City__c,
Default_Delivery_Address__r.Region__c,
Default_Delivery_Address__r.Country__c



    FROM Lead
    WHERE Id IN :leadIds
];
   
        Http http = new Http();
        
        for (Lead l : leads) {
            Map<String, Object> leadMap = new Map<String, Object>();
            
            // 🔹 Mule Payload Fields
            leadMap.put('CustomerCode', l.Customer_Code_SF__c);
            leadMap.put('CustomerName', l.Customer_Name__c);
            leadMap.put('CustomerType', l.Customer_Type__c);
            leadMap.put('Notes', l.Notes__c);
            leadMap.put('GSTVATNumber', l.GST_VAT_Number__c);
            leadMap.put('DefaultCurrency', l.Default_Currency_del__c);
            leadMap.put('Obsolete', l.IsObsoleted__c);
            leadMap.put('Taxable', l.Taxable__c);           
            leadMap.put('TaxCode', l.Tax_Code__c);
            leadMap.put('BankName', l.Bank_Name__c);
            leadMap.put('BankAccount', l.Bank_Account__c);
            leadMap.put('PaymentTerms', l.Payment_Terms__c);
            leadMap.put('SellPriceTier', l.Sell_Price_Tier__c);
            leadMap.put('Discount', l.Discount_Divided__c);
            leadMap.put('Reminder', l.Reminder__c);
            leadMap.put('EORINumber', l.EORI_Number__c);
            leadMap.put('SalesGroupName', l.Sales_Group_Name__c);
            leadMap.put('StopCredit', l.Stop_Credit__c);
            
            leadMap.put('FirstName', l.FirstName);
            leadMap.put('LastName', l.LastName);
            leadMap.put('EmailAddress', l.Email);
//  defaultwarehouse 
if (l.Default_Warehouse_GUID__c != null) {
    Map<String, Object> defaultWarehouse = new Map<String, Object>();
    defaultWarehouse.put('Guid', l.Default_Warehouse_GUID__c);
    leadMap.put('DefaultWarehouse', defaultWarehouse);
}
//  Sales Person
if (l.Sales_Person_GUID__c != null) {
    Map<String, Object> salesPerson = new Map<String, Object>();
    salesPerson.put('Guid', l.Sales_Person_GUID__c);
    leadMap.put('Salesperson', salesPerson);
}
//  Currency
if (l.CurrencyIsoCode != null) {
    Map<String, Object> currencyMap = new Map<String, Object>();
    currencyMap.put('CurrencyCode', l.CurrencyIsoCode);
    leadMap.put('Currency', currencyMap);
}
            // =========================================================
// 🔹 ADDRESS ARRAY (PHYSICAL + POSTAL + DELIVERY)
// =========================================================
List<Map<String, Object>> addressList = new List<Map<String, Object>>();

// -----------------------------
// PHYSICAL ADDRESS
// -----------------------------
Map<String, Object> physicalAddress = new Map<String, Object>();
physicalAddress.put('AddressType', l.PhysicalAddressType__c);
physicalAddress.put('IsDefault', true);

physicalAddress.put('StreetAddress', l.Physical_Address__Street__s);
physicalAddress.put('StreetAddress2', l.Physical_Street_Address_2__c);
physicalAddress.put('City', l.Physical_Address__City__s);
physicalAddress.put('Region', l.Physical_Address__StateCode__s);
physicalAddress.put('Country', l.Physical_Address__CountryCode__s);
physicalAddress.put('PostalCode', l.Physical_Address__PostalCode__s);
physicalAddress.put('AddressName', l.Physical_Address_Name__c);

addressList.add(physicalAddress);

// -----------------------------
// POSTAL ADDRESS
// -----------------------------
Map<String, Object> postalAddress = new Map<String, Object>();
postalAddress.put('AddressType', l.Postal_Address_Type__c);
postalAddress.put('IsDefault', false);

postalAddress.put('StreetAddress', l.Postal_Address__Street__s);
postalAddress.put('StreetAddress2', l.Postal_Street_Address_2__c);
postalAddress.put('City', l.Postal_Address__City__s);
postalAddress.put('Region',l.Postal_Address__StateCode__s);
postalAddress.put('Country', l.Postal_Address__CountryCode__s);
postalAddress.put('PostalCode', l.Postal_Address__PostalCode__s);
postalAddress.put('AddressName', l.Postal_Address_Name__c);

addressList.add(postalAddress);


// -----------------------------
// DELIVERY ADDRESS
// -----------------------------
if (l.Default_Delivery_Address__c != null && l.Default_Delivery_Address__r != null) {

    Map<String, Object> deliveryAddress = new Map<String, Object>();
    deliveryAddress.put('AddressType', l.Default_Delivery_Address__r.DeliveryAddressType__c);
    deliveryAddress.put('IsDefault', false);

    deliveryAddress.put('StreetAddress', l.Default_Delivery_Address__r.Street_Address_1__c);
    deliveryAddress.put('StreetAddress2', l.Default_Delivery_Address__r.Street_Address_2__c);
    deliveryAddress.put('City', l.Default_Delivery_Address__r.City__c);
    deliveryAddress.put('Region', l.Default_Delivery_Address__r.Region__c);
    deliveryAddress.put('Country', l.Default_Delivery_Address__r.Country__c);
    deliveryAddress.put('PostalCode', '');
    deliveryAddress.put('AddressName', l.Default_Delivery_Address__r.Address_Name__c);

    addressList.add(deliveryAddress);
}

       // Add to main payload
            leadMap.put('Addresses', addressList);
            

            // Other Mule fields
            leadMap.put('Website', l.Website);
            leadMap.put('Ordering', l.Ordering__c);
            leadMap.put('Invoicing', l.Invoicing__c);
            leadMap.put('Shipping', l.Shipping__c);
            leadMap.put('Phone', l.Phone);
            leadMap.put('Mobile', l.MobilePhone);
            leadMap.put('EmailCCAddress', l.Email_CC_Address__c);
            leadMap.put('FullName', l.Customer_Name__c);
            leadMap.put('Email', l.Email);
            


            // Prepare JSON Payload
            String payload = JSON.serialize(leadMap);
            System.debug('### Payload Sent to MuleSoft: ' + payload);
            

            // HTTP Request
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:SF_Mulesoft_JWT');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');
            
            // Dynamic headers
            if (String.isNotBlank(l.Account_External_ID__c) && String.isNotBlank(l.Contact_External_ID__c)) {
                req.setHeader('x-action', 'update');
                req.setHeader('customer-guid', l.Account_External_ID__c);
                req.setHeader('contact-guid', l.Contact_External_ID__c);
            } else if (String.isNotBlank(l.Account_External_ID__c)) {
                req.setHeader('x-action', 'update');
                req.setHeader('account-guid', l.Account_External_ID__c);
            } else {
                req.setHeader('x-action', 'create');
            }
            
            req.setBody(payload);
            
            try {
                HttpResponse res = http.send(req);
                System.debug('### Response Code: ' + res.getStatus());
                System.debug('### Response Body: ' + res.getBody());
                
                if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                    Map<String, Object> response = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    
                    String customerGuid = (String) response.get('customer-guid');
                    String contactGuid = (String) response.get('contact-guid');
                    
                    if (customerGuid != null || contactGuid != null) {
                        Lead leadToUpdate = new Lead(Id = l.Id);
                        
                        if (customerGuid != null) {
                            leadToUpdate.Account_External_ID__c = customerGuid;
                        }
                        if (contactGuid != null) {
                            leadToUpdate.Contact_External_ID__c = contactGuid;
                        }
                        
                        update leadToUpdate;
                    }
                }
            } catch (Exception e) {
                System.debug('### Error during MuleSoft callout: ' + e.getMessage());
            }
        }
    }
}