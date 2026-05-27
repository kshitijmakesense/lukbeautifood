@IsTest
public class LeadTriggerHandlerTest {

    // -------------------------------------------------
    // TEST SETUP: Customer Code Sequence (Hierarchy Custom Setting - SAFE)
    // -------------------------------------------------
    @TestSetup
    static void setupSequence() {
        Customer_Code__c cs = Customer_Code__c.getInstance();
        if (cs.Next_Number__c == null) cs.Next_Number__c = 1;
        if (String.isBlank(cs.Prefix__c)) cs.Prefix__c = 'SF-';
        if (cs.Padding__c == null) cs.Padding__c = 6;
        upsert cs;
    }

    private static String email() {
        return 'lead+' + String.valueOf(System.now().getTime()) + '+' +
               String.valueOf(Math.abs(Crypto.getRandomInteger())) + '@example.com';
    }

    // Generate a unique, valid-looking Lead Id for map keys
    private static Id fakeLeadId() {
        // 00Q = Lead prefix; rest just needs to be 15/18-char Id-like.
        // Using random keeps tests independent.
        String suffix = String.valueOf(Math.abs(Crypto.getRandomInteger())).leftPad(12, '0');
        return (Id)('00Q' + suffix + 'AAA');
    }

    // Create an in-memory Lead (NO hardcoded Id to avoid collisions)
    private static Lead makeLead(Boolean sfOrigin, String status, Boolean sampleOrder, Boolean directOrder) {
        return new Lead(
            FirstName = 'Test',
            LastName  = 'Lead',
            Company   = 'TestCo',
            Status    = status,
            Sample_Order__c = sampleOrder,
            Direct_Order__c = directOrder,
            Email     = email(),
            Source_System__c = sfOrigin ? 'Salesforce' : 'Unleashed',
            Customer_Code_SF__c = sfOrigin ? 'SF-000001' : null,
            Customer_Code_UL__c = sfOrigin ? null : 'UL-CUST-ABC123'
        );
    }

    // -------------------------------------------------
    @IsTest
    static void testInsertLeadShouldSend() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = makeLead(true, 'Interest Shown', true, false);
        l.Id = fakeLeadId();

        Test.startTest();
        LeadTriggerHandler.handleAfter(new List<Lead>{ l }, null, true, false);
        Test.stopTest();

        System.assertEquals(1, MuleSoftLeadServiceStub.sentLeads.size());
        System.assertEquals(l.Id, MuleSoftLeadServiceStub.sentLeads[0]);
    }

    // -------------------------------------------------
    @IsTest
    static void testInsertLeadShouldSkip() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = makeLead(true, 'New', true, false); // status not Interest Shown
        l.Id = fakeLeadId();

        Test.startTest();
        LeadTriggerHandler.handleAfter(new List<Lead>{ l }, null, true, false);
        Test.stopTest();

        System.assertEquals(0, MuleSoftLeadServiceStub.sentLeads.size());
    }

    // -------------------------------------------------
    @IsTest
    static void testUpdateLeadShouldSendOnEmailChange() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Id leadId = fakeLeadId();

        Lead oldLead = makeLead(true, 'Interest Shown', true, false);
        oldLead.Id = leadId;
        oldLead.Email = 'old+' + String.valueOf(System.now().getTime()) + '@example.com';

        Lead newLead = makeLead(true, 'Interest Shown', true, false);
        newLead.Id = leadId;
        newLead.Email = 'new+' + String.valueOf(System.now().getTime()) + '@example.com';

        Test.startTest();
        LeadTriggerHandler.handleAfter(
            new List<Lead>{ newLead },
            new Map<Id, Lead>{ leadId => oldLead },
            false,
            true
        );
        Test.stopTest();

        System.assertEquals(1, MuleSoftLeadServiceStub.sentLeads.size());
        System.assertEquals(leadId, MuleSoftLeadServiceStub.sentLeads[0]);
    }

    // -------------------------------------------------
    @IsTest
    static void testUpdateLead_NoFieldChange_ShouldSkip() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Id leadId = fakeLeadId();

        Lead oldLead = makeLead(true, 'Interest Shown', true, false);
        oldLead.Id = leadId;

        Lead newLead = makeLead(true, 'Interest Shown', true, false);
        newLead.Id = leadId;

        // Make it a TRUE "no-change" update (makeLead() generates Email dynamically)
        newLead.Email = oldLead.Email;

        Test.startTest();
        LeadTriggerHandler.handleAfter(
            new List<Lead>{ newLead },
            new Map<Id, Lead>{ leadId => oldLead },
            false,
            true
        );
        Test.stopTest();

        // ✅ Matches handler logic: update sends ONLY when tracked fields changed
        System.assertEquals(0, MuleSoftLeadServiceStub.sentLeads.size());
    }

    // -------------------------------------------------
    @IsTest
    static void testInsertLeadInboundFromUnleashed_CurrentBehavior() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = makeLead(false, 'Interest Shown', true, false); // Source_System__c = Unleashed
        l.Id = fakeLeadId();

        Test.startTest();
        LeadTriggerHandler.handleAfter(new List<Lead>{ l }, null, true, false);
        Test.stopTest();

        System.assertEquals(1, MuleSoftLeadServiceStub.sentLeads.size());
    }

    // -------------------------------------------------
    @IsTest
    static void testUpdateLeadSFCodeChanged_ShouldSend() {
        MuleSoftLeadServiceStub.sentLeads.clear();

        Id leadId = fakeLeadId();

        Lead oldLead = makeLead(true, 'Interest Shown', true, false);
        oldLead.Id = leadId;
        oldLead.Customer_Code_SF__c = 'SF-000040';

        Lead newLead = makeLead(true, 'Interest Shown', true, false);
        newLead.Id = leadId;
        newLead.Customer_Code_SF__c = 'SF-000041';

        // Keep other dynamic fields identical to avoid accidental diffs
        newLead.Email = oldLead.Email;

        Test.startTest();
        LeadTriggerHandler.handleAfter(
            new List<Lead>{ newLead },
            new Map<Id, Lead>{ leadId => oldLead },
            false,
            true
        );
        Test.stopTest();

        System.assertEquals(1, MuleSoftLeadServiceStub.sentLeads.size());
        System.assertEquals(leadId, MuleSoftLeadServiceStub.sentLeads[0]);
    }
}