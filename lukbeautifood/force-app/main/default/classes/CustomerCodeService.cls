public class CustomerCodeService {

    // ---------------- Lead version ----------------
    public static void assignCustomerCodesSF(List<Lead> records) {
        if (records == null || records.isEmpty()) return;

        List<Lead> toProcess = new List<Lead>();
        for (Lead rec : records) {
            if (String.isBlank(rec.Customer_Code_SF__c)) {
                toProcess.add(rec);
            }
        }
        if (toProcess.isEmpty()) return;

        Customer_Code__c seq = getHierarchySequenceSafe();

        Decimal currentNumber = (seq.Next_Number__c == null ? 1 : seq.Next_Number__c);
        String prefix = (seq.Prefix__c == null ? '' : seq.Prefix__c);
        Integer padding = (seq.Padding__c == null ? 6 : Integer.valueOf(seq.Padding__c));

        for (Lead rec : toProcess) {
            String padded = String.valueOf(currentNumber.intValue()).leftPad(padding, '0');
            rec.Customer_Code_SF__c = prefix + padded;
            currentNumber++;
        }

        seq.Next_Number__c = currentNumber;
        update seq;
    }

    // ---------------- Account version ----------------
    public static void assignCustomerCodesSF(List<Account> records) {
        if (records == null || records.isEmpty()) return;

        List<Account> toProcess = new List<Account>();
        for (Account rec : records) {

            // Skip UL inbound
            if (rec.Source_System__c == 'Unleashed') continue;

            if (String.isBlank(rec.Customer_Code_SF__c)) {
                toProcess.add(rec);
            }
        }
        if (toProcess.isEmpty()) return;

        Customer_Code__c seq = getHierarchySequenceSafe();

        Decimal currentNumber = (seq.Next_Number__c == null ? 1 : seq.Next_Number__c);
        String prefix = (seq.Prefix__c == null ? '' : seq.Prefix__c);
        Integer padding = (seq.Padding__c == null ? 6 : Integer.valueOf(seq.Padding__c));

        for (Account rec : toProcess) {
            String padded = String.valueOf(currentNumber.intValue()).leftPad(padding, '0');
            rec.Customer_Code_SF__c = prefix + padded;
            currentNumber++;
        }

        seq.Next_Number__c = currentNumber;
        update seq;
    }

    // ---------------- SAFE Hierarchy Resolver ----------------
    private static Customer_Code__c getHierarchySequenceSafe() {

        // 1️⃣ Org defaults
        Customer_Code__c seq = Customer_Code__c.getOrgDefaults();
        if (seq != null && seq.Id != null) {
            return seq;
        }

        // 2️⃣ User-level fallback
        seq = Customer_Code__c.getInstance(UserInfo.getUserId());
        if (seq != null && seq.Id != null) {
            return seq;
        }

        // 3️⃣ TEST CONTEXT → auto-create org default
        if (Test.isRunningTest()) {
            Customer_Code__c testSeq = new Customer_Code__c(
                Prefix__c = 'SF-',
                Padding__c = 6,
                Next_Number__c = 1
            );
            insert testSeq;
            return testSeq;
        }

        // 4️⃣ PROD → hard fail (correct behavior)
        throw new AuraHandledException(
            'Customer Code hierarchy setting is missing. ' +
            'Please configure Customer_Code__c at Organization level.'
        );
    }
}