public class SampleOrderMuleSoftService {

    @future(callout=true)
    public static void sendSampleOrder(List<Id> soIds) {

        System.debug('########### FUTURE CALLOUT STARTED ###########');
        System.debug('Incoming Sample Order IDs => ' + soIds);

        if (soIds == null || soIds.isEmpty()) {
            System.debug('❌ No IDs provided. Exiting future method.');
            return;
        }

        // --------------------------------------
        // QUERY SAMPLE ORDERS
        // --------------------------------------
        List<Sample_Order__c> soList = [
            SELECT 
                Id,
                Order_Status__c,
				Name,
                Comments__c,
                Delivery_Instruction__c,
                Delivery_Address__r.Name,
                Delivery_Street_Address__c,
                Delivery_Street_Address2__c,
                Delivery_City__c,
                Delivery_Region__c,
                Delivery_Country__c,
                Delivery_Postcode__c,
                Allocate_Product__c,
                Sales_Group__c,
                Sales_Person__c,
                Lead__r.Name,
                Customer_Code__c,
                Customer_Name__c,
                Order_Date__c,
                Required_Date__c,
                Sales_Order_Template__c,
                Packing_Slip_Template_New__c,
                Customer_Reference__c,
                Discount_Divided__c,
                Tax_Rate__c,

                Delivery_Method__c,
                Delivery_Method_New__c,
                Delivery_Contact__c,
                External_ID__c,
                WarehouseCode__c,
                Default_Warehouse__c,
                ExchangeRate__c,
                SubTotal__c,
                TaxTotal__c,
                Total_Price__c
            FROM Sample_Order__c
            WHERE Id IN :soIds
        ];

        System.debug('Queried ' + soList.size() + ' Sample Orders.');
        System.debug('Sample Order Records => ' + soList);

        // --------------------------------------
        // LOOP THROUGH ORDERS
        // --------------------------------------
        for (Sample_Order__c so : soList) {

            System.debug('########### BUILDING PAYLOAD FOR ORDER: ' + so.Id + ' ###########');

            Map<String, Object> payload = new Map<String, Object>();

            // -------------------------
            // Customer
            // -------------------------
            Map<String, Object> customerObj = new Map<String, Object>();
            customerObj.put('CustomerCode', so.Customer_Code__c);
            customerObj.put('CustomerName', so.Customer_Name__c);
            payload.put('Customer', customerObj);

            // -------------------------
            // Warehouse
            // -------------------------
            Map<String, Object> warehouseObj = new Map<String, Object>();
            warehouseObj.put('WarehouseCode', so.WarehouseCode__c);
            warehouseObj.put('WarehouseName', so.Default_Warehouse__c);
            warehouseObj.put('Region', so.Delivery_Region__c);
            warehouseObj.put('Country', so.Delivery_Country__c);
            warehouseObj.put('PostCode', so.Delivery_Postcode__c);
            payload.put('Warehouse', warehouseObj);

            // -------------------------
            // SalesOrderLines (static template as per your example)
            // -------------------------
            List<Object> lines = new List<Object>();

            Map<String, Object> line1 = new Map<String, Object>();
            line1.put('LineNumber', 1);
            line1.put('LineType', null);

            Map<String, Object> productObj = new Map<String, Object>();
            productObj.put('ProductCode', '0702');
            line1.put('Product', productObj);

            line1.put('OrderQuantity', 1);
            line1.put('UnitPrice', 0);
            line1.put('Comments', so.Comments__c);
            line1.put('Discount', so.Discount_Divided__c);
            line1.put('LineTotal', 0);
            line1.put('TaxRate',0.1);
            line1.put('LineTax', 0);

            // Serial Numbers
            List<Object> serialNums = new List<Object>();
            serialNums.add(new Map<String, Object>{ 'Identifier' => '9' });
            line1.put('SerialNumbers', serialNums);

            // Batch Numbers
            List<Object> batchNums = new List<Object>();
            batchNums.add(new Map<String, Object>{ 'Number' => '123', 'Quantity' => '1' });
            line1.put('BatchNumbers', batchNums);

            lines.add(line1);
            payload.put('SalesOrderLines', lines);

            // -------------------------
            // MAIN FIELDS
            // -------------------------
            payload.put('OrderStatus', so.Order_Status__c);
            payload.put('OrderDate', so.Order_Date__c != null ? so.Order_Date__c.format() : null);
            payload.put('RequiredDate', so.Required_Date__c != null ? so.Required_Date__c.format() : null);
            payload.put('SalesOrderTemplate', so.Sales_Order_Template__c);
            payload.put('PackingSlipemplate', so.Packing_Slip_Template_New__c);
			payload.put('OrderNumber', so.Name);
            payload.put('CustomerRef', so.Customer_Reference__c);
            payload.put('Comments', so.Comments__c);
            payload.put('DeliveryInstruction', so.Delivery_Instruction__c);

            // Delivery fields
            payload.put('DeliveryName', so.Delivery_Address__r != null ? so.Delivery_Address__r.Name : null);
            payload.put('DeliveryStreetAddress', so.Delivery_Street_Address__c);
            payload.put('DeliveryStreetAddress2', so.Delivery_Street_Address2__c);
            payload.put('DeliveryCity', so.Delivery_City__c);
            payload.put('DeliveryRegion', so.Delivery_Region__c);
            payload.put('DeliveryCountry', so.Delivery_Country__c);
            payload.put('DeliveryPostCode', so.Delivery_Postcode__c);

            // Required Mule field with space in key
            payload.put('Delivery Method', so.Delivery_Method_New__c);

            // Totals
            payload.put('ExchangeRate', 2);
            payload.put('SubTotal', 0);
            payload.put('TaxTotal', 0);
            payload.put('Total', 0);

            // Group & assignment
            payload.put('SalesGroup', so.Sales_Group__c);
            payload.put('SalesPerson', so.Sales_Person__c);
            payload.put('DeliveryContact', so.Delivery_Contact__c);

            // Hardcoded TAX object
            Map<String, Object> taxObj = new Map<String, Object>();
            taxObj.put('TaxCode', 'G.S.T.');
            taxObj.put('Description', null);
            taxObj.put('TaxRate', 0.1);
            payload.put('Tax', taxObj);

            System.debug('FINAL PAYLOAD BEFORE JSON => ' + payload);

            String finalJson = JSON.serialize(payload);
            System.debug('########### FINAL JSON SENT TO MULE ###########');
            System.debug(finalJson);

            // --------------------------------------
            // CALLING MULE ENDPOINT
            // --------------------------------------
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:SF_To_Mulesoft_JWT_for_SampleOrder');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('X-Action', 'create');  // REQUIRED BY MULE
            req.setBody(finalJson);

            Http http = new Http();

            try { HttpResponse res = http.send(req);

                System.debug('########### MULE RESPONSE ###########');
                System.debug('Status: ' + res.getStatus());
                System.debug('Body: ' + res.getBody());

                // --------------------------------------
                // ADDED: PARSE RESPONSE AND STORE order-guid
                // --------------------------------------
                if (res.getBody() != null && res.getBody().trim() != '') {
                    try {
                        Map<String, Object> responseMap =
                            (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                        System.debug('Parsed Response Map => ' + responseMap);

                        if (responseMap.containsKey('order-guid')) {

                            String orderGuid = (String) responseMap.get('order-guid');
                            System.debug('Extracted order-guid => ' + orderGuid);

                            // Update the Sample Order with GUID
                            Sample_Order__c upd = new Sample_Order__c(
                                Id = so.Id,
                                External_ID__c = orderGuid
                            );
                            update upd;

                            System.debug('✔ Updated External_ID__c for Sample Order: ' + so.Id);
                        }
                        else {
                            System.debug('⚠️ Response did not contain order-guid.');
                        }
                    }
                    catch (Exception parseEx) {
                        System.debug('❌ Error parsing Mule response => ' + parseEx.getMessage());
                    }
                }
                // --------------------------------------

            }
            catch (Exception ex) {
                System.debug('❌ ERROR DURING MULE CALLOUT => ' + ex.getMessage());
            }

            System.debug('########### END FOR ORDER ' + so.Id + ' ###########');
        }

        System.debug('########### FUTURE CALLOUT COMPLETED ###########');
    }
}