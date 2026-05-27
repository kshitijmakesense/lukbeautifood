public with sharing class LookupControllerProduct {

    @AuraEnabled(cacheable=true)
    public static List<sObject> searchRecords(String objectName, String searchKey) {
        try {
            if (String.isBlank(searchKey) || String.isBlank(objectName)) {
                return new List<sObject>();
            }

            String key = '%' + String.escapeSingleQuotes(searchKey.trim()) + '%';
            String safeObjectName = String.escapeSingleQuotes(objectName);

            List<sObject> results = new List<sObject>();

            // PRODUCT2 - Return rich fields
            if (safeObjectName == 'Product2') {
                String query = 
                    'SELECT Id, Name, ProductCode, Default_Sell_Price__c, ' +
                    '       Pack_Size__c, Available_Quantity__c ' +
                    'FROM Product2 ' +
                    'WHERE Name LIKE :key OR ProductCode LIKE :key ' +
                    'ORDER BY Name LIMIT 20';

                results = Database.query(query);
            }
            // LEAD or any other object - Return only Id + Name
            else {
                String query = 
                    'SELECT Id, Name ' +
                    'FROM ' + safeObjectName + ' ' +
                    'WHERE Name LIKE :key ' +
                    'LIMIT 20';

                results = Database.query(query);
            }

            return results;
        }
        catch (Exception ex) {
            throw new AuraHandledException('Lookup Error: ' + ex.getMessage());
        }
    }
}