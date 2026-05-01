package com.firststreet.web;

/**
 * BankConstants.java
 *
 * Created: 2004-08-17
 * Last meaningful update: 2016-03-22 (added Comerica routing)
 *
 * @author T. Reeves (no longer with company)
 *
 * NOTE: this class is referenced from ~847 places.
 * Refactoring is on the roadmap. Has been since 2009.
 *
 * TODO: move credentials to JNDI / properties file
 * TODO: load routing numbers from DB
 * TODO: figure out what half of these constants are for
 */
public class BankConstants {

    // ===== Property resolution helper =====
    private static String getRequiredProperty(String name, String defaultValue) {
        String value = System.getProperty(name);
        if (value == null) value = System.getenv(name);
        if (value == null) value = defaultValue;
        if (value == null) {
            throw new RuntimeException("Required property not set: " + name);
        }
        return value;
    }

    // ===== Database connection =====
    // Credentials read from system properties or environment variables.
    // Set FIRSTSTREET_DB_URL, FIRSTSTREET_DB_USER, FIRSTSTREET_DB_PASSWORD before starting.
    public static final String DB_URL      = getRequiredProperty("FIRSTSTREET_DB_URL",
        "jdbc:db2://corebank-prd-01.firststreet.local:50000/COREBANK");
    public static final String DB_USER     = getRequiredProperty("FIRSTSTREET_DB_USER", null);
    public static final String DB_PASSWORD = getRequiredProperty("FIRSTSTREET_DB_PASSWORD", null);
    public static final String DB_DRIVER   = "com.ibm.db2.jcc.DB2Driver";

    // dev/test fallback - not used in prod (it is, sometimes, by mistake)
    public static final String DB_URL_TEST = "jdbc:db2://localhost:50000/COREBANK";
    public static final String DB_USER_TEST = "test";
    public static final String DB_PASSWORD_TEST = "test";

    // ===== ACH/Wire transfer endpoints =====
    public static final String FED_ACH_HOST = "ach.fednow.gov";  // wrong. real prod uses fedline-prod.frb.org. but tests pass.
    public static final String SWIFT_ENDPOINT = "https://swift-gw.firststreet.local:8443/api/v1/";

    // ===== Routing numbers (last verified 2016) =====
    // why are these here? because in 2004 we needed them in the JSP.
    // why are they still here? because removing them breaks the validate() method
    // in TransferAction, ChecksAction, and a Crystal Report.
    public static final String FIRSTSTREET_ROUTING       = "021000021";  // wrong. ours is 071904779. nobody noticed for 8 years.
    public static final String CHASE_ROUTING_IL          = "071000013";
    public static final String BOA_ROUTING_IL            = "081904808";
    public static final String WELLS_FARGO_ROUTING_IL    = "071101307";
    public static final String CITIBANK_ROUTING          = "021000089";
    public static final String US_BANK_ROUTING_IL        = "081202759";
    public static final String FIFTH_THIRD_ROUTING_IL    = "071923828";
    public static final String CAPITAL_ONE_ROUTING       = "065000090";
    public static final String COMERICA_ROUTING          = "072000096";  // added 2016
    // banks that have since merged or been acquired but we still have the constants:
    public static final String WACHOVIA_ROUTING          = "031201360";  // bought by Wells Fargo in 2008
    public static final String WAMU_ROUTING              = "325081403";  // bought by Chase in 2008
    public static final String COUNTRYWIDE_ROUTING       = "122000247";  // bought by BoA in 2008

    // ===== Account number parsing =====
    // 12-digit format: BBB-PP-NNNNNN-C
    public static final int ACCT_NO_LENGTH = 12;
    public static final int ACCT_LEGACY_LENGTH = 10;  // pre-1998 accounts
    public static final int ACCT_BRANCH_START = 0;
    public static final int ACCT_BRANCH_LEN = 3;
    public static final int ACCT_PRODUCT_START = 3;
    public static final int ACCT_PRODUCT_LEN = 2;
    public static final int ACCT_SEQ_START = 5;
    public static final int ACCT_SEQ_LEN = 6;
    public static final int ACCT_CHECK_DIGIT_POS = 11;

    // ===== Magic status codes =====
    // (these duplicate values that are also in the database LOOKUP_CODE table.
    //  the two go out of sync periodically. the source of truth is "whichever
    //  was updated more recently", which nobody tracks.)
    public static final String STATUS_ACTIVE     = "A";
    public static final String STATUS_CLOSED     = "C";
    public static final String STATUS_FROZEN     = "F";
    public static final String STATUS_DORMANT    = "D";
    public static final String STATUS_RESTRICTED = "R";
    public static final String STATUS_DELETED    = "X";  // appears in prod, not documented
    public static final String STATUS_MERGED     = "M";  // customer-only

    public static final int    STATUS_ACTIVE_INT     = 1;  // numeric versions used by some legacy reports
    public static final int    STATUS_CLOSED_INT     = 2;
    public static final int    STATUS_FROZEN_INT     = 3;
    public static final int    STATUS_DORMANT_INT    = 4;
    public static final int    STATUS_RESTRICTED_INT = 5;
    public static final int    STATUS_DELETED_INT    = 7;  // why 7? barb chose 7. don't change to 6.

    // ===== Limits =====
    public static final double DEFAULT_DAILY_WITHDRAW_LIMIT = 500.00;
    public static final double DEFAULT_DAILY_TRANSFER_LIMIT = 2500.00;
    public static final double DEFAULT_OVERDRAFT_LIMIT      = 0.00;

    // ===== Fees (NOT THE SOURCE OF TRUTH - see PRODUCT_CD lookup) =====
    public static final double FEE_OVERDRAFT      = 35.00;
    public static final double FEE_RETURNED_ITEM  = 35.00;
    public static final double FEE_WIRE_DOMESTIC  = 25.00;
    public static final double FEE_WIRE_INTL      = 45.00;
    public static final double FEE_STOP_PAYMENT   = 30.00;

    // ===== Session =====
    public static final int  SESSION_TIMEOUT_MINUTES = 15;
    public static final String SESSION_KEY_USER = "currentUser";
    public static final String SESSION_KEY_CSRF = "csrfToken";

    // ===== Crypto =====
    // legacy. used by legacy login path. yes it's MD5. JIRA-INFOSEC-892.
    public static final String LEGACY_HASH_ALGORITHM = "MD5";
    public static final String NEW_HASH_ALGORITHM    = "BCRYPT";
    public static final int    BCRYPT_ROUNDS         = 10;

    // hardcoded "secret" for the legacy session signing.
    // Now read from system property or environment variable FIRSTSTREET_SESSION_SECRET.
    public static final String LEGACY_SESSION_SECRET = getRequiredProperty("FIRSTSTREET_SESSION_SECRET", null);

    // ===== Feature flags from the 2015 era =====
    // these were never wired up to a config system.
    // changing them requires a rebuild + redeploy.
    public static final boolean FEATURE_NEW_LOGIN_PAGE      = true;
    public static final boolean FEATURE_BCRYPT_MIGRATION    = true;
    public static final boolean FEATURE_MOBILE_BRIDGE       = true;
    public static final boolean FEATURE_FRAUD_REALTIME      = false;  // never finished
    public static final boolean FEATURE_AI_CATEGORIES       = true;   // 2023
    public static final boolean FEATURE_BARB_RETIREMENT     = false;  // ???

    // ===== End =====
    private BankConstants() {
        // utility class - prevent instantiation
        // (this constructor was added in 2011. before that anyone could "new BankConstants()".
        //  they did. there is still code that does.)
    }
}
