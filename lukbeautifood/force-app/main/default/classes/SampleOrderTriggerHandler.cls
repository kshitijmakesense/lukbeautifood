public class SampleOrderTriggerHandler {

    private static Boolean isExecuting = false;

    // ------------------ AFTER INSERT ------------------
    public static void InsertHandleAfter(List<Sample_Order__c> newList) {

        if (isExecuting) return;
        isExecuting = true;

        List<Id> sendList = new List<Id>();

        for (Sample_Order__c so : newList) {

            // Fire callout ONLY when Order Status = 'For Processing'
            if (so.Order_Status__c == 'For Processing') {
                sendList.add(so.Id);
            }
        }

        if (!sendList.isEmpty()) {
            SampleOrderMuleSoftService.sendSampleOrder(sendList);
        }

        isExecuting = false;
    }

    // ------------------ AFTER UPDATE ------------------
    public static void UpdateHandleAfter(List<Sample_Order__c> newList, Map<Id, Sample_Order__c> oldMap) {

        if (isExecuting) return;
        isExecuting = true;

        List<Id> sendList = new List<Id>();

        for (Sample_Order__c so : newList) {

            Sample_Order__c oldRec = oldMap.get(so.Id);

            // FIRE CALLOUT ONLY WHEN STATUS CHANGES TO 'For Processing'
            if (oldRec.Order_Status__c != 'For Processing'
                && so.Order_Status__c == 'For Processing') {

                sendList.add(so.Id);
            }
        }

        if (!sendList.isEmpty()) {
            SampleOrderMuleSoftService.sendSampleOrder(sendList);
        }

        isExecuting = false;
    }

}