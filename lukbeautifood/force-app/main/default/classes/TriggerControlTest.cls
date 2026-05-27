@IsTest
private class TriggerControlTest {

    @IsTest
    static void testTriggerControlFlag() {

        // Default value should be false
        System.assertEquals(
            false,
            TriggerControl.isContactTriggerRunning,
            'Default value should be false'
        );

        // Set the flag to true
        TriggerControl.isContactTriggerRunning = true;

        // Assert it was set correctly
        System.assertEquals(
            true,
            TriggerControl.isContactTriggerRunning,
            'Flag should be true after assignment'
        );

        // Reset back to false (good practice)
        TriggerControl.isContactTriggerRunning = false;

        System.assertEquals(
            false,
            TriggerControl.isContactTriggerRunning,
            'Flag should be reset to false'
        );
    }
}