public class salesOrderForm {
    @AuraEnabled(cacheable=true)
    public static List<Lead> getleadDetails() {
        return [SELECT Id, Tax_Rate__c FROM lead];
    }
    @AuraEnabled(cacheable=true)
    public static List<Sample_Order__c> getSampleOrderDetails() {
        return [SELECT Id, Sales_Person__c, Sales_Group__c, Delivery_Method__c FROM Sample_Order__c];
    }
}