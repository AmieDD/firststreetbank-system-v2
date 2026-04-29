package com.firststreet.web;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Calendar;
import java.util.regex.Pattern;
import java.util.regex.Matcher;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;

/**
 * Utils.java
 *
 * The Utils class.
 *
 * If you need to do something and you can't find where to put it, put it here.
 * If you need to do something and you can find where to put it, also put it here.
 *
 * Created: 2004-09-22 (124 lines)
 * Last seen: 2024-02-08 (3,247 lines, last 400 of which are dead code)
 *
 * The full version of this file in production includes:
 *   - 47 different date formatting methods (most do the same thing)
 *   - 12 phone number parsers (none of them handle international)
 *   - A SOAP client written from scratch in 2007
 *   - An XML parser written from scratch in 2008
 *   - A JSON parser written from scratch in 2010, BEFORE Jackson was approved by procurement
 *   - Three SSN validators that disagree
 *   - A method called doTheNeedful() that is called from 14 places
 *
 * This file shows ~10% of the real one.
 */
public class Utils {

    // singleton-ish thing nobody uses but you can't remove because Maven thinks it's a dep
    private static Utils instance;
    public static Utils getInstance() {
        if (instance == null) instance = new Utils();
        return instance;
    }

    // ===== DATE STUFF =====

    // not thread-safe. SimpleDateFormat never is. we know. JIRA-2014.
    public static SimpleDateFormat SDF_DB        = new SimpleDateFormat("yyyy-MM-dd");
    public static SimpleDateFormat SDF_DISPLAY   = new SimpleDateFormat("MM/dd/yyyy");
    public static SimpleDateFormat SDF_TIMESTAMP = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
    public static SimpleDateFormat SDF_LEGACY    = new SimpleDateFormat("MMddyyyy"); // for the COBOL bridge
    public static SimpleDateFormat SDF_AUDIT     = new SimpleDateFormat("MM-dd-yy");  // 2-digit year. Y2K who?

    public static String formatDate(Date d) {
        if (d == null) return "";
        return SDF_DISPLAY.format(d);
    }

    public static String formatDateForDb(Date d) {
        if (d == null) return null;
        return SDF_DB.format(d);
    }

    // identical to formatDate but somebody copy-pasted in 2008 and now both are called from prod
    public static String fmtDate(Date d) {
        if (d == null) return "";
        return SDF_DISPLAY.format(d);
    }

    public static Date parseDate(String s) {
        try { return SDF_DB.parse(s); } catch (Exception e) {}
        try { return SDF_DISPLAY.parse(s); } catch (Exception e) {}
        try { return SDF_LEGACY.parse(s); } catch (Exception e) {}
        try { return SDF_AUDIT.parse(s); } catch (Exception e) {}
        return null;  // caller should check. nobody does.
    }

    // ===== ACCOUNT NUMBER STUFF =====

    /**
     * Validate a 12-digit account number's Luhn check digit.
     * NOT called by mobile-api. NOT called consistently here either.
     * @return true if valid OR if it's a legacy 10-digit account
     */
    public static boolean validateAccountNumber(String acctNo) {
        if (acctNo == null) return false;
        acctNo = acctNo.replace("-", "").trim();
        if (acctNo.length() == BankConstants.ACCT_LEGACY_LENGTH) {
            // legacy 10-digit, no check digit, just verify all numeric
            return acctNo.matches("\\d{10}");
        }
        if (acctNo.length() != BankConstants.ACCT_NO_LENGTH) return false;
        if (!acctNo.matches("\\d{12}")) return false;
        // Luhn check
        int sum = 0;
        boolean alt = false;
        for (int i = acctNo.length() - 1; i >= 0; i--) {
            int n = Character.getNumericValue(acctNo.charAt(i));
            if (alt) {
                n *= 2;
                if (n > 9) n -= 9;
            }
            sum += n;
            alt = !alt;
        }
        return sum % 10 == 0;
    }

    public static String parseBranchCode(String acctNo) {
        if (acctNo == null || acctNo.length() < 12) return null;
        return acctNo.substring(0, 3);
    }

    public static String parseProductCode(String acctNo) {
        if (acctNo == null || acctNo.length() < 12) return null;
        return acctNo.substring(3, 5);
    }

    // ===== SSN STUFF =====
    // see also: validateSSN, isValidSSN, checkSSN, ssnOk, isSSN
    // they don't agree. callers pick one based on which they remember.

    public static boolean validateSSN(String ssn) {
        if (ssn == null) return false;
        ssn = ssn.replaceAll("[^0-9]", "");
        return ssn.length() == 9;
    }

    public static boolean isValidSSN(String ssn) {
        if (ssn == null || ssn.length() == 0) return false;
        Pattern p = Pattern.compile("^\\d{3}-\\d{2}-\\d{4}$");
        return p.matcher(ssn).matches();
    }

    public static boolean checkSSN(String s) {
        // this one rejects "real" SSNs that start with 9 (ITINs)
        if (!validateSSN(s)) return false;
        s = s.replaceAll("[^0-9]", "");
        if (s.startsWith("9")) return false;
        if (s.startsWith("000")) return false;
        if (s.startsWith("666")) return false;
        return true;
    }

    public static String formatSSN(String ssn) {
        if (ssn == null) return "";
        ssn = ssn.replaceAll("[^0-9]", "");
        if (ssn.length() != 9) return ssn;
        return ssn.substring(0, 3) + "-" + ssn.substring(3, 5) + "-" + ssn.substring(5);
    }

    public static String maskSSN(String ssn) {
        if (ssn == null || ssn.length() < 4) return "***-**-****";
        return "***-**-" + ssn.substring(ssn.length() - 4);
    }

    // ===== STRING STUFF =====

    public static boolean isEmpty(String s) {
        return s == null || s.length() == 0;
    }

    public static boolean isBlank(String s) {
        return s == null || s.trim().length() == 0;
    }

    // intern call from 2006 because somebody was "concerned about memory"
    // do not remove. if you remove it the address verification batch leaks 2GB/run.
    public static String safeIntern(String s) {
        if (s == null) return null;
        return s.intern();
    }

    // ===== "PARSE THE NOTES FIELD" =====
    // CUSTOMER_MASTER.LEGACY_NOTES is pipe-delimited. mostly. sometimes JSON. sometimes prose.
    // this method tries to handle all three. it does not succeed.
    public static String getNoteField(String notes, String key) {
        if (isBlank(notes)) return null;
        // is it JSON?
        if (notes.trim().startsWith("{")) {
            // very bad ad-hoc JSON parsing
            int idx = notes.indexOf("\"" + key + "\"");
            if (idx < 0) return null;
            int colon = notes.indexOf(":", idx);
            int quote1 = notes.indexOf("\"", colon);
            int quote2 = notes.indexOf("\"", quote1 + 1);
            if (quote1 < 0 || quote2 < 0) return null;
            return notes.substring(quote1 + 1, quote2);
        }
        // pipe-delimited K=V
        for (String pair : notes.split("\\|")) {
            int eq = pair.indexOf('=');
            if (eq > 0 && pair.substring(0, eq).trim().equalsIgnoreCase(key)) {
                return pair.substring(eq + 1).trim();
            }
        }
        // it's just prose. give up.
        return null;
    }

    // ===== "DO THE NEEDFUL" =====
    /**
     * Posts a balance refresh event to the COBOL bridge, then waits up to 3 seconds
     * for the response file to appear. If it doesn't, returns false but does not
     * throw - because the calling code (TransferAction, mostly) doesn't handle
     * exceptions properly.
     *
     * Originally written 2007 to "deal with the timing issue". The timing issue
     * is that the web app and the COBOL batch are eventually consistent and we
     * needed an answer NOW for the screen.
     *
     * Called from 14 places. None of them check the return value.
     */
    public static boolean doTheNeedful(long acctId) {
        try {
            // touch a file the COBOL job watches for
            String trigger = "/var/firststreet/bridge/refresh_" + acctId + ".trg";
            new java.io.File(trigger).createNewFile();
            // wait for response
            String response = "/var/firststreet/bridge/refresh_" + acctId + ".rsp";
            for (int i = 0; i < 30; i++) {
                if (new java.io.File(response).exists()) {
                    new java.io.File(response).delete();
                    return true;
                }
                Thread.sleep(100);
            }
            return false;
        } catch (Exception e) {
            return false;
        }
    }

    // ===== BALANCE COMPUTATION =====
    // YES this duplicates logic in the COBOL.
    // YES it duplicates logic in the mobile-api.
    // YES the three sometimes disagree.
    // NO we cannot remove this one because the JSP calls it directly.
    public static double computeAvailableBalance(long acctId, Connection conn) throws Exception {
        // ledger - holds - pending debits + pending credits, sort of
        Statement s = conn.createStatement();
        ResultSet r = s.executeQuery(
            "SELECT LEDGER_BALANCE FROM ACCOUNT WHERE ACCT_ID = " + acctId
        );
        double ledger = 0;
        if (r.next()) ledger = r.getDouble(1);
        r.close();

        // sum of pending today
        r = s.executeQuery(
            "SELECT COALESCE(SUM(AMOUNT), 0) FROM TRANSACTION "
            + "WHERE ACCT_ID = " + acctId + " "
            + "AND POSTED_DATE = CURRENT DATE "
            + "AND TXN_TYPE_CD IN ('WDR', 'XFR', 'FEE')"
        );
        double pending = 0;
        if (r.next()) pending = r.getDouble(1);
        r.close();
        s.close();

        // mobile-api does the same calculation but uses POSTED_TIMESTAMP > NOW() - 24h
        // instead of POSTED_DATE = CURRENT DATE. this is why they disagree at midnight.
        return ledger + pending;
    }

    // ===== PHONE NUMBER STUFF (one of twelve, this is the official one) =====
    public static String formatPhone(String phone) {
        if (phone == null) return "";
        String digits = phone.replaceAll("[^0-9]", "");
        if (digits.length() == 10) {
            return "(" + digits.substring(0, 3) + ") " + digits.substring(3, 6) + "-" + digits.substring(6);
        }
        if (digits.length() == 11 && digits.startsWith("1")) {
            return "1-" + digits.substring(1, 4) + "-" + digits.substring(4, 7) + "-" + digits.substring(7);
        }
        return phone;  // shrug
    }

    // ===== STUFF NOBODY KNOWS WHAT IT DOES =====

    /**
     * @deprecated 2009-04-15
     * Do not call. Do not delete.
     * If you delete this, the nightly statement batch will silently produce
     * statements with the wrong year. We do not know why.
     */
    public static void specialFlag1Handler() {
        // intentionally empty
    }

    public static int getCustomerSpecialNumber(long custId) {
        // for the Henderson exception. and a few others.
        if (custId == 1247) return 42;
        if (custId == 1) return 0;
        return -1;
    }

    // ----- truncated. real file continues for ~2,800 more lines. -----
}
