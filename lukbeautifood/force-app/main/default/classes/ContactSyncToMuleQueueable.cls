public class ContactSyncToMuleQueueable implements Queueable, Database.AllowsCallouts {

    private List<Id> contactIds;

    public ContactSyncToMuleQueueable(List<Id> ids){
        this.contactIds = ids;
    }

    public void execute(QueueableContext qc){

        List<Contact> contacts = [
            SELECT Id, FirstName, LastName, Email, Phone, MobilePhone,DDI__c,Fax,Toll_Free_No__c,
                   External_ID__c,
				   Account.Website,
                   Account.External_ID__c,
                   Account.Name,
                   Account.BillingStreet,
                   Account.BillingCity,
                   Account.BillingState,
                   Account.BillingPostalCode,
                   Account.BillingCountry,
                   Account.Customer_Code1__c,
                   Account.GST_VAT_Number__c,
                   Account.Is_Obsoleted__c,
                   Account.Taxable__c,
                   Account.Bank_Name__c,
                   Account.Bank_Account__c,
                   Account.Payment_Terms__c,
                   Account.Sell_Price_Tier__c,
                   Account.Discount__c,
                   Account.Reminder__c,
                   Account.EORI_Number__c,
                   Account.Sales_Group_Name__c,
                   Account.Stop_Credit_Limit__c,
                   Account.Apply_Credit_Limit__c,
                   Account.Quote_Template__c,
                   Account.Order_Template__c,
                   Account.Invoice_Template__c,
                   Account.Packing_Slip_Template__c,
                   Account.Ship_Note_Template__c,
                   Account.Delivery_Method__c,
                   Account.Default_Delivery_Address__c,
                   Account.Default_Warehouse__c,
                   Account.Address_Type__c,
                   Account.ShippingStreet,
                   Account.ShippingCity,
                   Account.ShippingState,
                   Account.ShippingPostalCode,
                   Account.ShippingCountry,
					Account.Address_Name__c,
            		Account.PhysicalAddressType__c,
//Delivery address fields
 Default_Delivery_Address__c,
       Default_Delivery_Address__r.Address_Information__Street__s,
       Default_Delivery_Address__r.Address_Information__City__s,
       Default_Delivery_Address__r.Address_Information__StateCode__s,
       Default_Delivery_Address__r.Address_Information__PostalCode__s,
       Default_Delivery_Address__r.Address_Information__CountryCode__s,
	   Default_Delivery_Address__r.DeliveryAddressType__c,
	   Default_Delivery_Address__r.Address_Name__c
					
            FROM Contact
            WHERE Id IN :contactIds
        ];

        Http h = new Http();

        for(Contact con : contacts){
            processContact(con, h);
        }
    }

    // PROCESS CONTACT
    private void processContact(Contact con, Http h){

        Boolean isContactNew = (con.External_ID__c == null);

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:SF_to_Mulesoft_JWT_For_Contacts');
        req.setHeader('Content-Type', 'application/json');

        if(isContactNew){
            req.setMethod('POST');
            req.setHeader('x-action', 'update');
        } else {
            req.setMethod('POST');
            req.setHeader('x-action', 'update');
            req.setHeader('contact-guid', con.External_ID__c);
        }

        if(con.Account.External_ID__c != null){
            req.setHeader('customer-guid', con.Account.External_ID__c);
        }

        Map<String, Object> payload = buildContactPayload(con, isContactNew);

        req.setBody(JSON.serialize(payload));

        sendCallout(req, h, con.Id);
    }

    // CONTACT PAYLOAD BUILDER
    private Map<String,Object> buildContactPayload(Contact con, Boolean isNew){

        Map<String, Object> accountPayload = new Map<String, Object>();

        // Contact fields
        //accountPayload.put('CustomerName', con.Account.Name);// not used in mule
        accountPayload.put('FirstName', con.FirstName);
        accountPayload.put('LastName', con.LastName);
        accountPayload.put('Email', con.Email);
        accountPayload.put('EmailAddress', con.Email);
        accountPayload.put('Phone', con.Phone);
        accountPayload.put('Mobile', con.MobilePhone);
		accountPayload.put('DDINumber', con.DDI__c);
		accountPayload.put('FaxNumber', con.Fax);
		accountPayload.put('TollFreeNumber', con.Toll_Free_No__c);
        //accountPayload.put('CustomerCode', con.Account.Customer_Code__c);//not using in mule

        if(!isNew){
            accountPayload.put('guid', con.External_ID__c);
        }

        // ================================
        // 🔥 ADD ACCOUNT PAYLOAD HERE
        // ================================
        //Map<String, Object> accountPayload = new Map<String, Object>();

        accountPayload.put('CustomerCode', con.Account.Customer_Code1__c);
        accountPayload.put('CustomerName', con.Account.Name);
        accountPayload.put('GSTVATNumber', con.Account.GST_VAT_Number__c);
        accountPayload.put('IsObsoleted', con.Account.Is_Obsoleted__c);
        accountPayload.put('Taxable', con.Account.Taxable__c);
        accountPayload.put('BankName', con.Account.Bank_Name__c);
        accountPayload.put('BankAccount', con.Account.Bank_Account__c);
        accountPayload.put('PaymentTerms', con.Account.Payment_Terms__c);
        accountPayload.put('SellPriceTier', con.Account.Sell_Price_Tier__c);
        accountPayload.put('Discount', (con.Account.Discount__c != null) ? con.Account.Discount__c : 0);
        accountPayload.put('Reminder', con.Account.Reminder__c);
        accountPayload.put('EORINumber', con.Account.EORI_Number__c);
        accountPayload.put('SalesGroupName', con.Account.Sales_Group_Name__c);
        accountPayload.put('StopCredit', con.Account.Stop_Credit_Limit__c);
        accountPayload.put('ApplyCreditLimit', con.Account.Apply_Credit_Limit__c);
        accountPayload.put('QuoteTemplate', con.Account.Quote_Template__c);
        accountPayload.put('OrderTemplate', con.Account.Order_Template__c);
        accountPayload.put('InvoiceTemplate', con.Account.Invoice_Template__c);
        accountPayload.put('PackingSlipTemplate', con.Account.Packing_Slip_Template__c);
        accountPayload.put('ShipNoteTemplate', con.Account.Ship_Note_Template__c);
        accountPayload.put('DeliveryMethod', con.Account.Delivery_Method__c);
        accountPayload.put('DefaultDeliveryAddress', con.Account.Default_Delivery_Address__c);
        accountPayload.put('DefaultWarehouse', con.Account.Default_Warehouse__c);
		accountPayload.put('Website', con.Account.Website);

        List<Object> addrList = new List<Object>();
        Map<String, Object> addrMap = new Map<String, Object>();

     
        // Contact Address Array
     
        List<Map<String, Object>> addresses = new List<Map<String, Object>>();

        Map<String,Object> billing = new Map<String,Object>{
            'AddressType' => con.Account.Address_Type__c,
            'AddressName' => con.Account.Address_Name__c,
            'StreetAddress' => con.Account.BillingStreet,
            'StreetAddress2' => '',
            'City' => con.Account.BillingCity,
            'Region' => con.Account.BillingState,
            'Country' => con.Account.BillingCountry,
            'PostalCode' => con.Account.BillingPostalCode,
            'IsDefault' => false
        };
		 Map<String,Object> shipping = new Map<String,Object>{
            'AddressType' => con.Account.PhysicalAddressType__c,
            'AddressName' => con.Account.Name,
            'StreetAddress' => con.Account.ShippingStreet,
            'StreetAddress2' => '',
            'City' => con.Account.ShippingCity,
            'Region' =>  con.Account.ShippingState,
            'Country' => con.Account.ShippingCountry,
            'PostalCode' =>con.Account.ShippingPostalCode,
            'IsDefault' => false
        };
		// -------------------------------
// Default Delivery Address (arrow syntax)
// -------------------------------
Map<String, Object> deliveryAddress =
    (con.Default_Delivery_Address__c == null)
    ? null
    : new Map<String, Object>{
        'AddressType'   => con.Default_Delivery_Address__r.DeliveryAddressType__c,
        'AddressName'   => con.Default_Delivery_Address__r.Address_Name__c,
        'StreetAddress' => con.Default_Delivery_Address__r.Address_Information__Street__s,
         'City'         => con.Default_Delivery_Address__r.Address_Information__City__s,
        'Region'     => con.Default_Delivery_Address__r.Address_Information__StateCode__s,
        'PostalCode'    => con.Default_Delivery_Address__r.Address_Information__PostalCode__s,
        'Country'   => con.Default_Delivery_Address__r.Address_Information__CountryCode__s,
        'IsDefault'     => true
      };

if (deliveryAddress != null) {
    addresses.add(deliveryAddress);
}
        addresses.add(billing);
		addresses.add(shipping);
        accountpayload.put('Addresses', addresses);
        return accountpayload;
    }

    // SEND CALLOUT + SAVE CONTACT GUID
    private void sendCallout(HttpRequest req, Http h, Id contactId){

        System.debug('### FINAL PAYLOAD => ' + req.getBody());

        HttpResponse res = h.send(req);

        System.debug('### RESPONSE STATUS => ' + res.getStatusCode());
        System.debug('### RESPONSE BODY => ' + res.getBody());

        try {
            if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {

                Map<String, Object> resMap =
                    (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                String contactGuid;

                if (resMap.containsKey('contact-guid'))
                    contactGuid = (String) resMap.get('contact-guid');
                else if (resMap.containsKey('guid'))
                    contactGuid = (String) resMap.get('guid');
                else if (resMap.containsKey('contactGuid'))
                    contactGuid = (String) resMap.get('contactGuid');

                if (String.isNotBlank(contactGuid)) {
                    update new Contact(
                        Id = contactId,
                        External_ID__c = contactGuid
                    );
                }
            }
        }
        catch (Exception e) {
            System.debug('### ERROR SAVING GUID => ' + e.getMessage());
        }
    }
}