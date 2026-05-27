public class LeadTriggerHandler {

    // Generate SF code for Leads
    public static void beforeInsert(List<Lead> newList) {
        CustomerCodeService.assignCustomerCodesSF(newList);
    }

    public static void handleAfter(
        List<Lead> newLeads,
        Map<Id, Lead> oldMap,
        Boolean isInsert,
        Boolean isUpdate
    ) {
        List<Id> leadsToSend = new List<Id>();

        for (Lead l : newLeads) {
            if (l.IsConverted) continue;

            Boolean shouldSend = false;
            Lead oldLead = oldMap != null ? oldMap.get(l.Id) : null;

            // ✅ Core filter: Only send if Status = 'Interest Shown' AND either order checkbox is true
            if (l.Status == 'Interest Shown' && (l.Sample_Order__c == true || l.Direct_Order__c == true)) {

                if (isInsert) {
                    shouldSend = true;
                }

                if (isUpdate && oldLead != null) {

                    Boolean statusChanged = l.Status != oldLead.Status;
                    Boolean sampleChanged = l.Sample_Order__c != oldLead.Sample_Order__c;
                    Boolean directChanged = l.Direct_Order__c != oldLead.Direct_Order__c;

                    // Option A: include SF code if you send it to UL
                    Boolean sfCodeChanged = l.Customer_Code_SF__c != oldLead.Customer_Code_SF__c;

                    Boolean nameChanged = l.Customer_Name__c != oldLead.Customer_Name__c;
                    Boolean typeChanged = l.Customer_Type__c != oldLead.Customer_Type__c;
                    Boolean emailChanged = l.Email != oldLead.Email;
                    Boolean phoneChanged = l.Phone != oldLead.Phone;
                    Boolean mobileChanged = l.MobilePhone != oldLead.MobilePhone;
                    Boolean discountChanged = l.Discount__c != oldLead.Discount__c;
                    Boolean reminderChanged = l.Reminder__c != oldLead.Reminder__c;
                    Boolean gstChanged = l.GST_VAT_Number__c != oldLead.GST_VAT_Number__c;
                    Boolean eoriChanged = l.EORI_Number__c != oldLead.EORI_Number__c;
                    Boolean paymentChanged = l.Payment_Terms__c != oldLead.Payment_Terms__c;
                    Boolean bankChanged = l.Bank_Name__c != oldLead.Bank_Name__c || l.Bank_Account__c != oldLead.Bank_Account__c;
                    Boolean priceTierChanged = l.Sell_Price_Tier__c != oldLead.Sell_Price_Tier__c;
                    Boolean salesGroupChanged = l.Sales_Group_Name__c != oldLead.Sales_Group_Name__c;
                    Boolean stopCreditChanged = l.Stop_Credit__c != oldLead.Stop_Credit__c;
                    Boolean websiteChanged = l.Website != oldLead.Website;

                    Boolean addressChanged = (
                        l.Street != oldLead.Street ||
                        l.City != oldLead.City ||
                        l.State != oldLead.State ||
                        l.PostalCode != oldLead.PostalCode ||
                        l.Country != oldLead.Country ||
                        l.Delivery_Instructions__c != oldLead.Delivery_Instructions__c ||
                        l.Physical_Address_Name__c != oldLead.Physical_Address_Name__c ||
                        l.Physical_Street_Address__c != oldLead.Physical_Street_Address__c ||
                        l.Physical_Street_Address_2__c != oldLead.Physical_Street_Address_2__c ||
                        l.Physical_Town_City__c != oldLead.Physical_Town_City__c ||
                        l.Physical_State_Region__c != oldLead.Physical_State_Region__c ||
                        l.Physical_Postal_Code__c != oldLead.Physical_Postal_Code__c ||
                        l.Physical_Country_del__c != oldLead.Physical_Country_del__c ||
                        l.Postal_Address_Name__c != oldLead.Postal_Address_Name__c ||
                        l.Postal_Street_Address__c != oldLead.Postal_Street_Address__c ||
                        l.Postal_Street_Address_2__c != oldLead.Postal_Street_Address_2__c ||
                        l.Postal_Town_City__c != oldLead.Postal_Town_City__c ||
                        l.Postal_State_Region__c != oldLead.Postal_State_Region__c ||
                        l.Postal_Country_del__c != oldLead.Postal_Country_del__c ||
                        l.Postal_Code__c != oldLead.Postal_Code__c ||
                        l.Postal_Delivery_Instruction__c != oldLead.Postal_Delivery_Instruction__c
                    );

                    Boolean emailCCChanged = l.Email_CC_Address__c != oldLead.Email_CC_Address__c;
                    Boolean orderingChanged = l.Ordering__c != oldLead.Ordering__c;
                    Boolean invoicingChanged = l.Invoicing__c != oldLead.Invoicing__c;
                    Boolean shippingChanged = l.Shipping__c != oldLead.Shipping__c;
                    Boolean notesChanged = l.Notes__c != oldLead.Notes__c;
                    Boolean taxChanged = l.Taxable__c != oldLead.Taxable__c || l.Tax_Rate__c != oldLead.Tax_Rate__c;

                    if (
                        statusChanged || sampleChanged || directChanged ||
                        sfCodeChanged ||
                        nameChanged || typeChanged || emailChanged || phoneChanged || mobileChanged ||
                        discountChanged || reminderChanged || gstChanged || eoriChanged ||
                        paymentChanged || bankChanged || priceTierChanged || salesGroupChanged ||
                        stopCreditChanged || websiteChanged || addressChanged ||
                        emailCCChanged || orderingChanged || invoicingChanged ||
                        shippingChanged || notesChanged || taxChanged
                    ) {
                        shouldSend = true;
                    }
                }
            }

            if (shouldSend) {
                leadsToSend.add(l.Id);
            }
        }

        if (!leadsToSend.isEmpty()) {
            if (Test.isRunningTest()) {
                MuleSoftLeadServiceStub.sendLeadsToMuleAsync(leadsToSend);
            } else {
                MuleSoftLeadService.sendLeadsToMuleAsync(leadsToSend);
            }
        }
    }
}