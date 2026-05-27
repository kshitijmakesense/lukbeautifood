trigger LeadTrigger on Lead (before insert, after insert, after update) {

    // BEFORE INSERT → generate Salesforce Customer Code (single series)
    if (Trigger.isBefore && Trigger.isInsert) {
        LeadTriggerHandler.beforeInsert(Trigger.new);
    }

    // AFTER INSERT / UPDATE → outbound to Mule based on your criteria
    if (Trigger.isAfter) {
        LeadTriggerHandler.handleAfter(Trigger.new, Trigger.oldMap, Trigger.isInsert, Trigger.isUpdate);
    }
}