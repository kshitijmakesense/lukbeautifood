trigger AccountTrigger on Account (before insert, after insert, after update) {

    // BEFORE INSERT → generate Salesforce Customer Code (single series)
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            AccountTriggerHandler.beforeInsert(Trigger.new);
        }
    }

    // AFTER INSERT / AFTER UPDATE → existing outbound sync logic
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            AccountTriggerHandler.afterInsert(Trigger.new);
        }
        else if (Trigger.isUpdate) {
            AccountTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
        }
    }
}