@IsTest
private class CustomerCodeServiceTest {

    // ----------------------------
    // Helpers
    // ----------------------------
    private static String uniqueEmail() {
        return 'lead+' + System.now().getTime() + '@example.com';
    }

    // Create the sequence row used by service
    private static Customer_Code__c createSequence(
        Integer nextNum,
        String prefix,
        Integer padding
    ) {
        Customer_Code__c seq = new Customer_Code__c(
            Name = 'Main',
            Next_Number__c = nextNum,
            Prefix__c = prefix,
            Padding__c = padding
        );
        insert seq;
        return seq;
    }

    // ----------------------------
    // TEST 1: LEADS
    // ----------------------------
    @IsTest
    static void testAssignCustomerCodesSF_Leads_AssignsAndIncrements() {

        // Arrange
        Customer_Code__c seq = createSequence(1, 'SF-', 4);

        Lead l1 = new Lead(
            LastName = 'Lead1',
            Company  = 'ABC',
            Status   = 'Open - Not Contacted',
            Email    = uniqueEmail()
        );

        Lead l2 = new Lead(
            LastName = 'Lead2',
            Company  = 'XYZ',
            Status   = 'Open - Not Contacted',
            Email    = uniqueEmail()
        );

        Lead l3 = new Lead(
            LastName = 'Lead3',
            Company  = 'DEF',
            Status   = 'Open - Not Contacted',
            Email    = uniqueEmail(),
            Customer_Code_SF__c = 'SF-9999'
        );

        insert new List<Lead>{ l1, l2, l3 };

        List<Lead> leads = [
            SELECT Id, Customer_Code_SF__c
            FROM Lead
            WHERE Id IN :new List<Id>{ l1.Id, l2.Id, l3.Id }
            ORDER BY CreatedDate
        ];

        // Act
        Test.startTest();
        CustomerCodeService.assignCustomerCodesSF(leads);
        update leads;
        Test.stopTest();

        // Assert Leads
        List<Lead> afterLeads = [
            SELECT Id, Customer_Code_SF__c
            FROM Lead
            WHERE Id IN :new List<Id>{ l1.Id, l2.Id, l3.Id }
            ORDER BY CreatedDate
        ];

        System.assertEquals('SF-0001', afterLeads[0].Customer_Code_SF__c);
        System.assertEquals('SF-0002', afterLeads[1].Customer_Code_SF__c);
        System.assertEquals('SF-9999', afterLeads[2].Customer_Code_SF__c);

        // Assert Sequence (query by Id, not Name)
        Customer_Code__c seqAfter = [
            SELECT Next_Number__c
            FROM Customer_Code__c
            WHERE Id = :seq.Id
        ];
        System.assertEquals(3, Integer.valueOf(seqAfter.Next_Number__c));
    }

    // ----------------------------
    // TEST 2: ACCOUNTS
    // ----------------------------
    @IsTest
    static void testAssignCustomerCodesSF_Accounts_SkipsUnleashed_AssignsManual() {

        // Arrange
        Customer_Code__c seq = createSequence(10, 'SF-', 4);

        Account a1 = new Account(
            Name = 'Manual Blank',
            Source_System__c = 'Salesforce'
        );

        Account a2 = new Account(
            Name = 'Manual Existing',
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-7777'
        );

        Account a3 = new Account(
            Name = 'From Unleashed',
            Source_System__c = 'Unleashed'
        );

        insert new List<Account>{ a1, a2, a3 };

        List<Account> accounts = [
            SELECT Id, Customer_Code_SF__c, Source_System__c
            FROM Account
            WHERE Id IN :new List<Id>{ a1.Id, a2.Id, a3.Id }
            ORDER BY CreatedDate
        ];

        // Act
        Test.startTest();
        CustomerCodeService.assignCustomerCodesSF(accounts);
        update accounts;
        Test.stopTest();

        // Assert Accounts
        List<Account> afterAcc = [
            SELECT Id, Customer_Code_SF__c, Source_System__c
            FROM Account
            WHERE Id IN :new List<Id>{ a1.Id, a2.Id, a3.Id }
            ORDER BY CreatedDate
        ];

        System.assertEquals('SF-0010', afterAcc[0].Customer_Code_SF__c);
        System.assertEquals('SF-7777', afterAcc[1].Customer_Code_SF__c);
        System.assertEquals(null, afterAcc[2].Customer_Code_SF__c);

        // Assert Sequence (query by Id)
        Customer_Code__c seqAfter = [
            SELECT Next_Number__c
            FROM Customer_Code__c
            WHERE Id = :seq.Id
        ];
        System.assertEquals(11, Integer.valueOf(seqAfter.Next_Number__c));
    }

    // ----------------------------
    // TEST 3: NO QUALIFIED RECORDS
    // ----------------------------
    @IsTest
    static void testAssignCustomerCodesSF_NoQualifiedRecords_DoesNotChangeSequence() {

        // Arrange
        Customer_Code__c seq = createSequence(5, 'SF-', 4);

        Lead l = new Lead(
            LastName = 'HasCode',
            Company  = 'X',
            Status   = 'Open - Not Contacted',
            Email    = uniqueEmail(),
            Customer_Code_SF__c = 'SF-0005'
        );
        insert l;

        Account a1 = new Account(
            Name = 'UnleashedBlank',
            Source_System__c = 'Unleashed'
        );
        Account a2 = new Account(
            Name = 'HasCode',
            Source_System__c = 'Salesforce',
            Customer_Code_SF__c = 'SF-1234'
        );
        insert new List<Account>{ a1, a2 };

        // Act
        Test.startTest();
        CustomerCodeService.assignCustomerCodesSF(new List<Lead>{ l });
        CustomerCodeService.assignCustomerCodesSF(new List<Account>{ a1, a2 });
        Test.stopTest();

        // Assert Sequence unchanged
        Customer_Code__c seqAfter = [
            SELECT Next_Number__c
            FROM Customer_Code__c
            WHERE Id = :seq.Id
        ];
        System.assertEquals(5, Integer.valueOf(seqAfter.Next_Number__c));
    }
}