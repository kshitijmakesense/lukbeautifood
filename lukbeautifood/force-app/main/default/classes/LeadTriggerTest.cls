@IsTest
public class LeadTriggerTest {

    // -------------------------------------------------
    // CORRECT Test Setup: ORG-LEVEL hierarchy custom setting
    // -------------------------------------------------
    @testSetup
    static void setupSequence() {

        // MUST be org-level because CustomerCodeService uses getOrgDefaults()
        Customer_Code__c orgDefaults = new Customer_Code__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            Next_Number__c = 1,
            Prefix__c = 'SF-',
            Padding__c = 6
        );

        insert orgDefaults;
    }

    private static String email() {
        return 'lead+' + System.now().getTime() + '@example.com';
    }

    // -------------------------------------------------
    @IsTest
    static void testBeforeInsert_GeneratesCustomerCodeSF() {

        Lead l = new Lead(
            FirstName = 'Test',
            LastName  = 'BeforeInsert',
            Company   = 'TestCo',
            Status    = 'New',
            Email     = email()
        );

        insert l;

        Lead insertedLead = [
            SELECT Customer_Code_SF__c
            FROM Lead
            WHERE Id = :l.Id
        ];

        System.assertNotEquals(
            null,
            insertedLead.Customer_Code_SF__c,
            'Customer code should be generated'
        );
        System.assert(
            insertedLead.Customer_Code_SF__c.startsWith('SF-'),
            'Customer code should start with SF-'
        );
    }

    // -------------------------------------------------
    @IsTest
    static void testAfterInsert_CriteriaMet_ShouldSendToStub() {

        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = new Lead(
            FirstName = 'Test',
            LastName  = 'AfterInsertSend',
            Company   = 'TestCo',
            Status    = 'Interest Shown',
            Sample_Order__c = true,
            Email     = email()
        );

        insert l;

        System.assertEquals(
            1,
            MuleSoftLeadServiceStub.sentLeads.size(),
            'Lead should be sent when criteria is met'
        );
        System.assertEquals(l.Id, MuleSoftLeadServiceStub.sentLeads[0]);
    }

    // -------------------------------------------------
    @IsTest
    static void testAfterInsert_CriteriaNotMet_ShouldNotSend() {

        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = new Lead(
            FirstName = 'Test',
            LastName  = 'AfterInsertSkip',
            Company   = 'TestCo',
            Status    = 'New', // ❌ not Interest Shown
            Sample_Order__c = true,
            Email     = email()
        );

        insert l;

        System.assertEquals(
            0,
            MuleSoftLeadServiceStub.sentLeads.size(),
            'Lead should NOT be sent when criteria is not met'
        );
    }

    // -------------------------------------------------
    @IsTest
    static void testAfterUpdate_RelevantChange_ShouldSend() {

        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = new Lead(
            FirstName = 'Test',
            LastName  = 'AfterUpdateSend',
            Company   = 'TestCo',
            Status    = 'Interest Shown',
            Sample_Order__c = true,
            Email     = email()
        );
        insert l;

        MuleSoftLeadServiceStub.sentLeads.clear();

        l.Email = email();
        update l;

        System.assertEquals(
            1,
            MuleSoftLeadServiceStub.sentLeads.size(),
            'Lead should be sent when relevant fields change'
        );
    }

    // -------------------------------------------------
    @IsTest
    static void testAfterUpdate_NoRelevantChange_ShouldNotSend() {

        MuleSoftLeadServiceStub.sentLeads.clear();

        Lead l = new Lead(
            FirstName = 'Test',
            LastName  = 'AfterUpdateSkip',
            Company   = 'TestCo',
            Status    = 'Interest Shown',
            Sample_Order__c = true,
            Email     = email()
        );
        insert l;

        MuleSoftLeadServiceStub.sentLeads.clear();

        update l; // no actual change

        System.assertEquals(
            0,
            MuleSoftLeadServiceStub.sentLeads.size(),
            'Lead should NOT be sent when nothing meaningful changes'
        );
    }

    // ❌ DO NOT TEST IsConverted — read-only system field
}