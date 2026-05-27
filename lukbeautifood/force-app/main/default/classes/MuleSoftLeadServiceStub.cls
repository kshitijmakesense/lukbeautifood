public class MuleSoftLeadServiceStub {

    // Needed because your tests reference it
    public static List<Id> sentLeads = new List<Id>();

    public static void sendLeadsToMuleAsync(List<Id> leadIds) {
        if (leadIds != null) {
            sentLeads.addAll(leadIds);
        }
    }

    public static void sendLeadsToMuleAsync(List<Id> leadIds, String payloadJson) {
        if (leadIds != null) {
            sentLeads.addAll(leadIds);
        }
        // payloadJson intentionally ignored
    }
}