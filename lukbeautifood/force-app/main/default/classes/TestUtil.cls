public class TestUtil {
    public static String pick(Schema.SObjectField f) {
        return f.getDescribe().getPicklistValues()[0].getValue();
    }
}