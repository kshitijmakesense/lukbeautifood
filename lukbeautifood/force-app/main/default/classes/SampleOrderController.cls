public with sharing class SampleOrderController {

    @AuraEnabled(cacheable=true)
    public static Lead getLeadDetails(Id leadId) {
        return [
            SELECT Id,
                   Name,
                   Customer_Code_SF__c,
                   Customer_Code_UL__c,
                   Tax_Rate__c,
                   Default_Delivery_Address__c,
                   Default_Delivery_Address__r.Name,
                   Discount__c,
                   Delivery_Contact__c,
                   Salesperson__c,
                   Sales_Group_Name__c
            FROM Lead
            WHERE Id = :leadId
            LIMIT 1
        ];
    }

    @AuraEnabled(cacheable=true)
    public static Delivery_Address__c getDeliveryAddressDetails(Id addressId) {
        return [
            SELECT Id,
                   Name,
                   Address_Name__c,
                   City__c,
                   Region__c,
                   Postal_Code__c,
                   Street_Address_1__c,
                   Street_Address_2__c,
                   Country__c
            FROM Delivery_Address__c
            WHERE Id = :addressId
            LIMIT 1
        ];
    }

    @AuraEnabled
    public static Id createSampleOrder(
        Map<String, Object> orderData,
        List<Map<String, Object>> orderLines,
        List<String> fileIds
    ) {
        Sample_Order__c so = new Sample_Order__c();

        // ========== LEFT COLUMN ==========
        if (orderData != null && orderData.containsKey('Customer_Name__c'))
            so.Customer_Name__c = String.valueOf(orderData.get('Customer_Name__c'));

        if (orderData != null && orderData.containsKey('Customer_Reference__c'))
            so.Customer_Reference__c = String.valueOf(orderData.get('Customer_Reference__c'));

        if (orderData != null && orderData.containsKey('Discount__c'))
            so.Discount__c = toDecimal(orderData.get('Discount__c'));

        if (orderData != null && orderData.containsKey('Order_Warehouse__c'))
            so.Order_Warehouse__c = String.valueOf(orderData.get('Order_Warehouse__c'));

        if (orderData != null && orderData.containsKey('Delivery_Method__c'))
            so.Delivery_Method__c = String.valueOf(orderData.get('Delivery_Method__c'));

        if (orderData != null && orderData.containsKey('Delivery_Instruction__c'))
            so.Delivery_Instruction__c = String.valueOf(orderData.get('Delivery_Instruction__c'));

        // ========== MIDDLE COLUMN ==========
        if (orderData != null && orderData.containsKey('Delivery_Contact__c'))
            so.Del_Contact__c = String.valueOf(orderData.get('Delivery_Contact__c'));

        // ✅ FIX: this is a lookup (Id). Do NOT cast to String.
        if (orderData != null && orderData.containsKey('Delivery_Address__c')) {
            Object raw = orderData.get('Delivery_Address__c');
            if (raw != null) so.Delivery_Address__c = (Id) raw;
        }

        if (orderData != null && orderData.containsKey('Address_Line_1__c'))
            so.Delivery_Street_Address__c = String.valueOf(orderData.get('Address_Line_1__c'));

        if (orderData != null && orderData.containsKey('Address_Line_2__c'))
            so.Delivery_Street_Address2__c = String.valueOf(orderData.get('Address_Line_2__c'));

        if (orderData != null && orderData.containsKey('City__c'))
            so.Delivery_City__c = String.valueOf(orderData.get('City__c'));

        if (orderData != null && orderData.containsKey('Delivery_Region__c'))
            so.Delivery_Region__c = String.valueOf(orderData.get('Delivery_Region__c'));

        if (orderData != null && orderData.containsKey('Delivery_PostCode__c'))
            so.Delivery_PostCode__c = String.valueOf(orderData.get('Delivery_PostCode__c'));

        if (orderData != null && orderData.containsKey('Country__c'))
            so.Delivery_Country__c = String.valueOf(orderData.get('Country__c'));

        if (orderData != null && orderData.containsKey('Order_Status__c'))
            so.Order_Status__c = String.valueOf(orderData.get('Order_Status__c'));

        // ========== RIGHT COLUMN ==========
        if (orderData != null && orderData.containsKey('Sales_Person__c'))
            so.Sales_Person__c = String.valueOf(orderData.get('Sales_Person__c'));

        if (orderData != null && orderData.containsKey('Sales_Group__c'))
            so.Sales_Group__c = String.valueOf(orderData.get('Sales_Group__c'));

        if (orderData != null && orderData.containsKey('Order_Date__c'))
            so.Order_Date__c = getDate(orderData.get('Order_Date__c'));

        if (orderData != null && orderData.containsKey('Required_Date__c'))
            so.Required_Date__c = getDate(orderData.get('Required_Date__c'));

        if (orderData != null && orderData.containsKey('Sales_Order_Template__c'))
            so.Sales_Order_Template__c = String.valueOf(orderData.get('Sales_Order_Template__c'));

        if (orderData != null && orderData.containsKey('Packing_Slip_Template__c'))
            so.Packing_Slip_Template__c = String.valueOf(orderData.get('Packing_Slip_Template__c'));

        if (orderData != null && orderData.containsKey('WarehouseCode__c'))
            so.WarehouseCode__c = String.valueOf(orderData.get('WarehouseCode__c'));

        // ========== SAVE RECORD ==========
        insert so;

        // Create order lines async
        if (orderLines != null && !orderLines.isEmpty()) {
            createOrderLinesFuture(JSON.serialize(orderLines), so.Id);
        }

        // Attach files
        if (fileIds != null && !fileIds.isEmpty()) {
            List<ContentDocumentLink> links = new List<ContentDocumentLink>();
            for (String fileId : fileIds) {
                if (String.isBlank(fileId)) continue;

                links.add(new ContentDocumentLink(
                    ContentDocumentId = (Id) fileId,   // ✅ FIX: cast to Id
                    LinkedEntityId    = so.Id,
                    ShareType         = 'V',
                    Visibility        = 'AllUsers'
                ));
            }
            if (!links.isEmpty()) insert links;
        }

        return so.Id;
    }

    // ✅ Proper async signature for passing complex types
    @future
    private static void createOrderLinesFuture(String orderLinesJson, Id sampleOrderId) {
        if (String.isBlank(orderLinesJson) || sampleOrderId == null) return;

        List<Object> raw = (List<Object>) JSON.deserializeUntyped(orderLinesJson);
        List<Sample_Order_Line__c> linesToInsert = new List<Sample_Order_Line__c>();

        for (Object o : raw) {
            Map<String, Object> lineData = (Map<String, Object>) o;

            Sample_Order_Line__c line = new Sample_Order_Line__c(
                Sample_Order__c     = sampleOrderId,
                Name                = 'Line - ' + String.valueOf(DateTime.now().getTime()),
                Comments__c         = (lineData.containsKey('comments') ? String.valueOf(lineData.get('comments')) : null),
                Order_Quantity__c   = toDecimal(lineData.get('quantity')),
                Unit_Price__c       = toDecimal(lineData.get('unitPrice')),
                Product__c          = (lineData.containsKey('productId') && lineData.get('productId') != null)
                                      ? (Id) lineData.get('productId')
                                      : null
            );
            linesToInsert.add(line);
        }

        if (!linesToInsert.isEmpty()) insert linesToInsert;
    }

    private static Decimal toDecimal(Object v) {
        if (v == null) return null;
        if (v instanceof Decimal) return (Decimal) v;
        if (v instanceof Integer) return Decimal.valueOf((Integer) v);
        if (v instanceof Long)    return Decimal.valueOf((Long) v);
        if (v instanceof Double)  return Decimal.valueOf(String.valueOf(v));
        try {
            return Decimal.valueOf(String.valueOf(v));
        } catch (Exception e) {
            return null;
        }
    }

    private static Date getDate(Object dateObj) {
        if (dateObj == null) return null;

        String dateStr = String.valueOf(dateObj).trim();
        if (String.isBlank(dateStr)) return null;

        Pattern ymdPattern = Pattern.compile('\\d{4}-\\d{2}-\\d{2}');
        if (ymdPattern.matcher(dateStr).matches()) {
            try { return Date.valueOf(dateStr); }
            catch (Exception e) { return null; }
        }

        if (dateStr.contains('T')) {
            String ymdPart = dateStr.substring(0, dateStr.indexOf('T'));
            if (ymdPattern.matcher(ymdPart).matches()) {
                try { return Date.valueOf(ymdPart); }
                catch (Exception e) { return null; }
            }
        }

        String[] parts = dateStr.split(' ');
        if (parts.size() == 3) {
            try {
                Integer day = Integer.valueOf(parts[0]);
                String monthStr = parts[1].toUpperCase();
                Integer year = Integer.valueOf(parts[2]);

                Map<String, Integer> monthMap = new Map<String, Integer>{
                    'JAN' => 1, 'FEB' => 2, 'MAR' => 3, 'APR' => 4,
                    'MAY' => 5, 'JUN' => 6, 'JUL' => 7, 'AUG' => 8,
                    'SEP' => 9, 'OCT' => 10, 'NOV' => 11, 'DEC' => 12
                };

                Integer month = monthMap.get(monthStr);
                if (month != null) return Date.newInstance(year, month, day);
            } catch (Exception e) {
                return null;
            }
        }

        return null;
    }
}