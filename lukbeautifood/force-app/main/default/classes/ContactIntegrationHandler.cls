public class ContactIntegrationHandler {

    public static void run(List<Contact> newList, Map<Id, Contact> oldMap) {

        System.debug('### HANDLER STARTED — Total Contacts => ' + newList.size());

        List<Id> idsToQueue = new List<Id>();

        for (Contact con : newList) {

            Boolean isNew = (oldMap == null || !oldMap.containsKey(con.Id));
            Boolean isUpdate = !isNew;

            System.debug('------------------------------------------');
            System.debug('### CONTACT => ' + con.Id);
            System.debug('### isNew? => ' + isNew);
            System.debug('### isUpdate? => ' + isUpdate);

            // -----------------------------------------
            //  CONDITION 1: NEW CONTACT → always send
            // -----------------------------------------
            if (isNew) {
                System.debug('### Adding NEW contact to queue => ' + con.Id);
                idsToQueue.add(con.Id);
                continue;
            }

            // -----------------------------------------
            // CONDITION 2: UPDATED CONTACT → send only if fields changed
            // -----------------------------------------
            Contact oldCon = oldMap.get(con.Id);

            if (
                hasChanged(con.FirstName, oldCon.FirstName) ||
                hasChanged(con.LastName, oldCon.LastName) ||
                hasChanged(con.Email, oldCon.Email) ||
                hasChanged(con.Phone, oldCon.Phone) ||
                hasChanged(con.AccountId, oldCon.AccountId)
            ) {
                System.debug('### Contact UPDATED → adding to queue => ' + con.Id);
                idsToQueue.add(con.Id);
            }
        }

        System.debug('### FINAL IDs SENT TO QUEUEABLE => ' + idsToQueue);

        // -----------------------------------------
        //  FIRE QUEUEABLE
        // -----------------------------------------
        if (!idsToQueue.isEmpty()) {
            System.enqueueJob(new ContactSyncToMuleQueueable(idsToQueue));
            System.debug('### QUEUEABLE JOB ENQUEUED');
        } else {
            System.debug('### No Contacts to Sync');
        }
    }

    // Helper method to compare safely
    private static Boolean hasChanged(Object newVal, Object oldVal) {
        return newVal != oldVal;
    }
}