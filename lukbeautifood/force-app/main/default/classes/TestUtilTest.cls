@IsTest
private class TestUtilTest {

    @IsTest
    static void testPick_ReturnsFirstPicklistValue() {
        // Arrange
        Schema.SObjectField f = Lead.Status;

        // Act
        String val = TestUtil.pick(f);

        // Assert
        System.assertNotEquals(null, val, 'Expected a picklist value');
        System.assert(val.length() > 0, 'Expected a non-empty picklist value');

        // Optional stronger assertion: must be one of the picklist values
        Boolean found = false;
        for (Schema.PicklistEntry pe : f.getDescribe().getPicklistValues()) {
            if (pe.getValue() == val) {
                found = true;
                break;
            }
        }
        System.assertEquals(true, found, 'Returned value must exist in the picklist');
    }
}