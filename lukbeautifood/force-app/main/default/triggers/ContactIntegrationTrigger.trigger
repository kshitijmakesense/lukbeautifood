trigger ContactIntegrationTrigger on Contact (after insert, after update) {
    if (Trigger.isAfter) {
        ContactIntegrationHandler.run(Trigger.new, Trigger.oldMap);
    }
}