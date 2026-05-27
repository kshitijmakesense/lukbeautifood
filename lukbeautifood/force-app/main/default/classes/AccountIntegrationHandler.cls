public class AccountIntegrationHandler {

    public static void run(List<Account> newList, Map<Id, Account> oldMap) {

        List<Id> accountIdsToSync = new List<Id>();

        for (Account acc : newList) {

            Boolean isNew = (acc.External_ID__c == null);
            Boolean isUpdated = (!isNew && oldMap != null && oldMap.containsKey(acc.Id));

            // New Account → always sync
            if (isNew) {
                accountIdsToSync.add(acc.Id);
            }

            // Updated Account → sync only if non-external fields changed
            else if (isUpdated) {
                Account oldAcc = oldMap.get(acc.Id);

                if (acc.Name != oldAcc.Name ||
                   
                    acc.GST_VAT_Number__c != oldAcc.GST_VAT_Number__c ||
                    acc.Is_Obsoleted__c != oldAcc.Is_Obsoleted__c ||
                    acc.Taxable__c != oldAcc.Taxable__c ||
                    acc.Bank_Name__c != oldAcc.Bank_Name__c ||
                    acc.Bank_Account__c != oldAcc.Bank_Account__c ||
                    acc.Payment_Terms__c != oldAcc.Payment_Terms__c ||
                   acc.Customer_Code_SF__c != oldAcc.Customer_Code_SF__c ) {

                    accountIdsToSync.add(acc.Id);
                }
            }
        }

        if (!accountIdsToSync.isEmpty()) {
            System.debug('### QUEUEABLE CALLED FOR ACCOUNTS => ' + accountIdsToSync);
           // System.enqueueJob(new ContactAccountSyncToMuleQueueable(accountIdsToSync));
           System.enqueueJob(new ContactSyncToMuleQueueable(accountIdsToSync));
        }
    }
}