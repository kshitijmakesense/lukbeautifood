trigger SampleOrderTrigger on Sample_Order__c (after insert, after update) {

    if (Trigger.isAfter && Trigger.isInsert) {
        SampleOrderTriggerHandler.InsertHandleAfter(Trigger.new);
    }

    if (Trigger.isAfter && Trigger.isUpdate) {
        SampleOrderTriggerHandler.UpdateHandleAfter(Trigger.new, Trigger.oldMap);
    }
}