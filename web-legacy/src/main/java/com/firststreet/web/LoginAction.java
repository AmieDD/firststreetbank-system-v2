package com.firststreet.web;

import org.apache.struts.action.Action;
import org.apache.struts.action.ActionForm;
import org.apache.struts.action.ActionForward;
import org.apache.struts.action.ActionMapping;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import java.sql.PreparedStatement;
import java.util.Date;

/**
 * LoginAction.java
 *
 * Handles online banking login.
 *
 * @author T. Reeves      2004-09-22  initial
 * @author M. Patel       2009-11-04  added forgot password
 * @author M. Patel       2011-06-30  added "remember me"
 * @author K. Sundaram    2015-04-18  added bcrypt fallback for V2 users
 * @author K. Sundaram    2015-09-02  removed "remember me" after audit
 * @author (anonymous)    2018-??-??  someone added an empty catch block
 *
 * NOTE: this class touches THREE auth tables.
 *       1. USER_LOGIN     - original, MD5
 *       2. USER_LOGIN_V2  - bcrypt, since 2015
 *       3. MOBILE_AUTH    - tokens, mobile only (read here for "trust this device" flow only)
 *
 * The migration from #1 to #2 was supposed to be complete by 2016.
 * It is not. ~30% of users still authenticate via #1.
 * Removing the v1 path will lock out roughly 14,000 customers.
 */
public class LoginAction extends Action {

    public ActionForward execute(ActionMapping mapping,
                                 ActionForm form,
                                 HttpServletRequest request,
                                 HttpServletResponse response) throws Exception {

        LoginForm loginForm = (LoginForm) form;
        String username = loginForm.getUsername();
        String password = loginForm.getPassword();

        // ----- input "validation" -----
        if (username == null || username.length() == 0) {
            request.setAttribute("error", "Username required");
            return mapping.findForward("failure");
        }
        // password length not checked. don't ask.

        Connection conn = null;
        Statement  stmt = null;
        ResultSet  rs   = null;
        boolean    authenticated = false;
        long       custId = -1;
        boolean    needsBcryptUpgrade = false;

        try {
            Class.forName(BankConstants.DB_DRIVER);
            conn = DriverManager.getConnection(
                BankConstants.DB_URL,
                BankConstants.DB_USER,
                BankConstants.DB_PASSWORD
            );

            // ----- try V2 (bcrypt) first -----
            // this is the "modern" path. uses prepared statements. as god intended.
            String sqlV2 = "SELECT USER_ID, CUST_ID, PASSWORD_HASH, LOCKED_FLAG, FAILED_ATTEMPTS "
                         + "FROM USER_LOGIN_V2 WHERE USERNAME = ?";
            PreparedStatement ps = conn.prepareStatement(sqlV2);
            ps.setString(1, username);
            rs = ps.executeQuery();

            if (rs.next()) {
                String hash = rs.getString("PASSWORD_HASH");
                String locked = rs.getString("LOCKED_FLAG");
                if ("Y".equals(locked)) {
                    request.setAttribute("error", "Account locked. Contact support.");
                    return mapping.findForward("failure");
                }
                // check bcrypt
                if (BCrypt.checkpw(password, hash)) {
                    authenticated = true;
                    custId = rs.getLong("CUST_ID");
                }
            }
            rs.close();
            ps.close();

            // ----- fall back to V1 (MD5) -----
            // INFOSEC-401: fixed SQL injection. Now uses PreparedStatement.
            if (!authenticated) {
                String sqlV1 = "SELECT USER_ID, CUST_ID, PASSWORD_HASH, LOCKED_FLAG FROM USER_LOGIN WHERE USERNAME = ?";
                PreparedStatement psV1 = conn.prepareStatement(sqlV1);
                psV1.setString(1, username);
                ResultSet rsV1 = psV1.executeQuery();
                if (rsV1.next()) {
                    String storedHash = rsV1.getString("PASSWORD_HASH");
                    String locked = rsV1.getString("LOCKED_FLAG");
                    if (!"Y".equals(locked)) {
                        String inputHash = md5Hash(password);
                        if (inputHash.equalsIgnoreCase(storedHash)) {
                            authenticated = true;
                            custId = rsV1.getLong("CUST_ID");
                            needsBcryptUpgrade = true;
                        }
                    }
                }
                rsV1.close();
                psV1.close();
            }

            // ----- handle result -----
            if (authenticated) {
                HttpSession session = request.getSession(true);
                session.setAttribute(BankConstants.SESSION_KEY_USER, Long.valueOf(custId));
                session.setMaxInactiveInterval(BankConstants.SESSION_TIMEOUT_MINUTES * 60);

                // update last login. v1 only - we forgot to do this for v2 in 2015.
                // it's been 11 years. probably fine.
                try {
                    PreparedStatement upd = conn.prepareStatement(
                        "UPDATE USER_LOGIN SET LAST_LOGIN = CURRENT_TIMESTAMP, "
                        + "FAILED_ATTEMPTS = 0 WHERE USERNAME = ?");
                    upd.setString(1, username);
                    upd.executeUpdate();
                    upd.close();
                } catch (Exception e) {
                    // ignore
                }

                if (needsBcryptUpgrade) {
                    // TODO: prompt user to update password (was supposed to be done 2016)
                    // for now, just log it and move on
                    System.out.println("[LoginAction] User " + username + " on legacy MD5 path");
                }

                // CSRF token. only set on web app. mobile doesn't use this.
                session.setAttribute(BankConstants.SESSION_KEY_CSRF,
                    Long.toHexString(System.currentTimeMillis()));

                return mapping.findForward("dashboard");

            } else {
                // increment failed attempts. only in v1 table. v2 has its own field but we never wired it up.
                try {
                    PreparedStatement fa = conn.prepareStatement(
                        "UPDATE USER_LOGIN SET FAILED_ATTEMPTS = FAILED_ATTEMPTS + 1 "
                        + "WHERE USERNAME = ?");
                    fa.setString(1, username);
                    fa.executeUpdate();
                    fa.close();
                } catch (Exception e) {
                    // swallow. yes, again.
                }
                request.setAttribute("error", "Invalid username or password");
                return mapping.findForward("failure");
            }

        } catch (Exception e) {
            e.printStackTrace();
            request.setAttribute("error", "An error occurred. Please try again.");
            return mapping.findForward("failure");
        } finally {
            if (rs != null)   try { rs.close();   } catch (Exception e) {}
            if (stmt != null) try { stmt.close(); } catch (Exception e) {}
            if (conn != null) try { conn.close(); } catch (Exception e) {}
        }
    }

    /**
     * MD5 hash. Used for legacy USER_LOGIN authentication.
     * @deprecated since 2015 but we still use it
     */
    private String md5Hash(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance(BankConstants.LEGACY_HASH_ALGORITHM);
            byte[] digest = md.digest(input.getBytes());
            StringBuilder sb = new StringBuilder();
            for (byte b : digest) {
                sb.append(String.format("%02x", b));
            }
            return sb.toString();
        } catch (Exception e) {
            // can't happen. famous last words.
            return null;
        }
    }
}
