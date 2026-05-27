public class AccountTriggerHandler {

    private static Boolean isExecuting = false;

    // ---------------- BEFORE INSERT ----------------
    public static void beforeInsert(List<Account> newList) {
        CustomerCodeService.assignCustomerCodesSF(newList);
    }

    // ---------------- AFTER INSERT ----------------
    public static void afterInsert(List<Account> newList) {
        if (isExecuting) return;
        isExecuting = true;

        List<Id> accIds = new List<Id>();

        for (Account acc : newList) {
            // Prevent UL → SF → UL loop
            if (isInboundFromUnleashed(acc)) {
                continue;
            }
            accIds.add(acc.Id);
        }

        if (!accIds.isEmpty()) {
            SendAccountToMule.sendAccountPayloadAsync(accIds);
        }

        isExecuting = false;
    }

    // ---------------- AFTER UPDATE ----------------
    public static void afterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        if (isExecuting) return;
        isExecuting = true;

        List<Id> accIds = new List<Id>();

        for (Account acc : newList) {
            Account oldAcc = oldMap.get(acc.Id);
            if (oldAcc == null) continue;

            // 1) Inbound UL update → skip outbound
            if (isInboundFromUnleashed(acc)) {
                continue;
            }

            // 2) Detect changes
            Boolean externalIdChanged =
                acc.External_ID__c != oldAcc.External_ID__c;

            Boolean businessChanged =
                isBusinessFieldChanged(acc, oldAcc);

            // 3) External_ID__c ONLY change → skip outbound
            if (externalIdChanged && !businessChanged) {
                continue;
            }

            // 4) Only UL-owned / integration marker fields → skip
            if (onlyIntegrationOwnedFieldsChanged(acc, oldAcc)) {
                continue;
            }

            // 5) Meaningful SF-owned changes → send outbound
            if (businessChanged) {
                accIds.add(acc.Id);
            }
        }

        if (!accIds.isEmpty()) {
            SendAccountToMule.sendAccountPayloadAsync(accIds);
        }

        isExecuting = false;
    }

    // ---------------- Helpers ----------------

    private static Boolean isInboundFromUnleashed(Account acc) {
        return acc.Source_System__c == 'Unleashed';
    }

    // UL-owned + integration marker changes only
    private static Boolean onlyIntegrationOwnedFieldsChanged(Account a, Account b) {

        Boolean ulCodeChanged = a.Customer_Code_UL__c != b.Customer_Code_UL__c;
        Boolean sourceChanged = a.Source_System__c != b.Source_System__c;

        // If any business field changed → not integration-only
        if (isBusinessFieldChanged(a, b)) return false;

        return (ulCodeChanged || sourceChanged);
    }

    // SF-owned business fields only
    private static Boolean isBusinessFieldChanged(Account a, Account b) {

        return a.Name != b.Name ||
               a.Customer_Code_SF__c != b.Customer_Code_SF__c ||
               a.GST_VAT_Number__c != b.GST_VAT_Number__c ||
               a.Is_Obsoleted__c != b.Is_Obsoleted__c ||
               a.Taxable__c != b.Taxable__c ||
               a.Bank_Name__c != b.Bank_Name__c ||
               a.Bank_Account__c != b.Bank_Account__c ||
               a.Payment_Terms__c != b.Payment_Terms__c ||
               a.Sell_Price_Tier__c != b.Sell_Price_Tier__c ||
               a.Discount__c != b.Discount__c ||
               a.Reminder__c != b.Reminder__c ||
               a.EORI_Number__c != b.EORI_Number__c ||
               a.Sales_Group_Name__c != b.Sales_Group_Name__c ||
               a.Stop_Credit_Limit__c != b.Stop_Credit_Limit__c ||
               a.Apply_Credit_Limit__c != b.Apply_Credit_Limit__c ||
               a.Quote_Template__c != b.Quote_Template__c ||
               a.Order_Template__c != b.Order_Template__c ||
               a.Invoice_Template__c != b.Invoice_Template__c ||
               a.Packing_Slip_Template__c != b.Packing_Slip_Template__c ||
               a.Ship_Note_Template__c != b.Ship_Note_Template__c ||
               a.Delivery_Method__c != b.Delivery_Method__c ||
               a.Default_Delivery_Address__c != b.Default_Delivery_Address__c ||
               a.Default_Warehouse__c != b.Default_Warehouse__c ||
               a.BillingStreet != b.BillingStreet ||
               a.BillingCity != b.BillingCity ||
               a.BillingState != b.BillingState ||
               a.BillingPostalCode != b.BillingPostalCode ||
               a.BillingCountry != b.BillingCountry ||
               a.ShippingStreet != b.ShippingStreet ||
               a.ShippingCity != b.ShippingCity ||
               a.ShippingState != b.ShippingState ||
               a.ShippingPostalCode != b.ShippingPostalCode ||
               a.ShippingCountry != b.ShippingCountry;
    }
}