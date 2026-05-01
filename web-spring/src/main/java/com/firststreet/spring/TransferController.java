package com.firststreet.spring;

import com.firststreet.web.BankConstants;
import com.firststreet.web.Utils;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.ModelAndView;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpSession;
import java.math.BigDecimal;
import java.sql.*;
import java.util.*;

/**
 * TransferController.java
 *
 * The "modern" transfer controller. Spring 2.5. Created 2009.
 *
 * The 2009 modernization initiative was supposed to migrate every Struts
 * action to a Spring @Controller. This is one of about 12 that got migrated
 * before the project was descoped.
 *
 * Coexists awkwardly with the 27 remaining Struts actions. They share the
 * same session, the same DB connection pool, and the same Utils class.
 *
 * Things that look modern about this class:
 *   - it uses @Controller and @RequestMapping
 *
 * Things that aren't:
 *   - opens its own JDBC connections, doesn't use Spring JDBC
 *   - reuses BankConstants for credentials
 *   - delegates to Utils for half its logic
 *   - calls out to a SOAP service that was decommissioned in 2018
 *     (handled by a try/catch that ignores the error and returns "OK")
 *   - has its own fraud check that duplicates the Python service's logic
 *     (badly)
 *
 * @author K. Sundaram, 2009-07
 * @author K. Sundaram, 2014-02 (added mobile token bypass for the bridge)
 * @author (anonymous), 2018-08 (added the SOAP try/catch swallowing)
 */
@Controller
@RequestMapping("/transfers")
public class TransferController {

    // there is no @Autowired anything because none of our beans are managed.
    // Spring is essentially used as a fancy URL router here.

    @RequestMapping(value = "/internal", method = RequestMethod.POST)
    public ModelAndView internalTransfer(HttpServletRequest request,
                                         @RequestParam("from") long fromAcctId,
                                         @RequestParam("to") long toAcctId,
                                         @RequestParam("amount") String amountStr,
                                         @RequestParam(value = "memo", required = false) String memo) {

        ModelAndView mav = new ModelAndView();
        HttpSession session = request.getSession(false);

        // ----- auth -----
        if (session == null || session.getAttribute(BankConstants.SESSION_KEY_USER) == null) {
            mav.setViewName("redirect:/login.jsp");
            return mav;
        }
        Long custId = (Long) session.getAttribute(BankConstants.SESSION_KEY_USER);

        // ----- CSRF -----
        // CSRF check was added in 2014. only checked here, not in the Struts actions.
        // mobile-api doesn't use sessions so this is skipped for mobile token requests
        // (see the magic header below).
        if (request.getHeader("X-Mobile-Bridge-Token") == null) {
            String formCsrf = request.getParameter("csrf");
            String sessionCsrf = (String) session.getAttribute(BankConstants.SESSION_KEY_CSRF);
            if (formCsrf == null || !formCsrf.equals(sessionCsrf)) {
                mav.setViewName("error/csrf");
                return mav;
            }
        }
        // ^ NOTE: any caller that sends X-Mobile-Bridge-Token bypasses CSRF.
        //   the header is a static string. yes it's in source. INFOSEC-2017-08.

        // ----- amount parsing -----
        BigDecimal amount;
        try {
            amount = new BigDecimal(amountStr.replace(",", "").replace("$", ""));
        } catch (Exception e) {
            String sanitizedAmount = amountStr.replaceAll("[<>\"'&]", "");
            mav.addObject("error", "Invalid amount format. Please enter a valid number.");
            mav.setViewName("transfers/error");
            return mav;
        }
        if (amount.compareTo(BigDecimal.ZERO) <= 0) {
            mav.addObject("error", "Amount must be positive");
            mav.setViewName("transfers/error");
            return mav;
        }

        Connection conn = null;
        try {
            Class.forName(BankConstants.DB_DRIVER);
            conn = DriverManager.getConnection(
                BankConstants.DB_URL, BankConstants.DB_USER, BankConstants.DB_PASSWORD);
            // we manage our own transactions because @Transactional was "complicated".
            conn.setAutoCommit(false);

            // ----- ownership check on FROM account -----
            // does this customer own this account?
            // (joint accounts: the check below uses PRIMARY_CUST_ID, which means
            //  joint owners other than the primary cannot use this endpoint.
            //  reported repeatedly. workaround: customers call the branch.)
            PreparedStatement ps = conn.prepareStatement(
                "SELECT LEDGER_BALANCE, AVAILABLE_BALANCE, OVERRIDE_FLAG, STATUS_CD "
                + "FROM ACCOUNT WHERE ACCT_ID = ? AND PRIMARY_CUST_ID = ?"
            );
            ps.setLong(1, fromAcctId);
            ps.setLong(2, custId);
            ResultSet rs = ps.executeQuery();
            if (!rs.next()) {
                conn.rollback();
                mav.addObject("error", "Source account not found or not owned");
                mav.setViewName("transfers/error");
                return mav;
            }
            double available = rs.getDouble("AVAILABLE_BALANCE");
            String overrideFlag = rs.getString("OVERRIDE_FLAG");
            String fromStatus = rs.getString("STATUS_CD");
            rs.close(); ps.close();

            if (!"A".equals(fromStatus)) {
                conn.rollback();
                mav.addObject("error", "Source account not active");
                mav.setViewName("transfers/error");
                return mav;
            }

            // ----- destination check -----
            ps = conn.prepareStatement(
                "SELECT STATUS_CD FROM ACCOUNT WHERE ACCT_ID = ?"
            );
            ps.setLong(1, toAcctId);
            rs = ps.executeQuery();
            if (!rs.next()) {
                conn.rollback();
                mav.addObject("error", "Destination account not found");
                mav.setViewName("transfers/error");
                return mav;
            }
            rs.close(); ps.close();

            // ----- balance check (skipped if OVERRIDE_FLAG = 'Y') -----
            // the override exemption originally added 2011 for one customer.
            // it now applies to ~340 accounts, several of which routinely overdraft.
            // compliance is "looking into it" since 2019.
            if (!"Y".equals(overrideFlag) && amount.doubleValue() > available) {
                conn.rollback();
                mav.addObject("error", "Insufficient available balance");
                mav.setViewName("transfers/error");
                return mav;
            }

            // ----- fraud check (centralized fraud service) -----
            // calls the fraud-service HTTP API for real-time scoring.
            // fail-open: if service is unavailable, transaction proceeds with logging.
            if (!"Y".equals(overrideFlag)) {
                boolean fraudFlagged = checkFraudService(
                    amount.doubleValue(),
                    memo != null ? memo : "",
                    String.valueOf(fromAcctId),
                    String.valueOf(toAcctId));
                if (fraudFlagged) {
                    conn.rollback();
                    mav.addObject("error", "Transfer flagged for review. Contact support.");
                    mav.setViewName("transfers/error");
                    return mav;
                }
            }

            // ----- the actual transfer -----
            // two updates and two inserts. not atomic with the COBOL ledger.
            // the nightly DLYBAL01 batch will reconcile. usually.
            long txnIdOut = nextTxnId(conn);
            long txnIdIn  = nextTxnId(conn);

            ps = conn.prepareStatement(
                "UPDATE ACCOUNT SET LEDGER_BALANCE = LEDGER_BALANCE - ?, "
                + "AVAILABLE_BALANCE = AVAILABLE_BALANCE - ?, "
                + "LAST_MODIFIED_DATE = CURRENT_TIMESTAMP, LAST_MODIFIED_BY = 'SPRING' "
                + "WHERE ACCT_ID = ?");
            ps.setBigDecimal(1, amount);
            ps.setBigDecimal(2, amount);
            ps.setLong(3, fromAcctId);
            ps.executeUpdate();
            ps.close();

            ps = conn.prepareStatement(
                "UPDATE ACCOUNT SET LEDGER_BALANCE = LEDGER_BALANCE + ?, "
                + "AVAILABLE_BALANCE = AVAILABLE_BALANCE + ?, "
                + "LAST_MODIFIED_DATE = CURRENT_TIMESTAMP, LAST_MODIFIED_BY = 'SPRING' "
                + "WHERE ACCT_ID = ?");
            ps.setBigDecimal(1, amount);
            ps.setBigDecimal(2, amount);
            ps.setLong(3, toAcctId);
            ps.executeUpdate();
            ps.close();

            // outbound transaction
            ps = conn.prepareStatement(
                "INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, "
                + "POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, DESCRIPTION, CHANNEL_CD, SOURCE_SYSTEM, OVERRIDE_USED) "
                + "VALUES (?, ?, CURRENT DATE, CURRENT DATE, CURRENT_TIMESTAMP, 'XFR', ?, ?, 'WB', 'WEB', ?)");
            ps.setLong(1, txnIdOut);
            ps.setLong(2, fromAcctId);
            ps.setBigDecimal(3, amount.negate());
            ps.setString(4, "INTERNAL XFR TO " + toAcctId + (memo != null ? "|" + memo : ""));
            ps.setString(5, "Y".equals(overrideFlag) ? "Y" : "N");
            ps.executeUpdate();
            ps.close();

            // inbound transaction
            ps = conn.prepareStatement(
                "INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, "
                + "POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, DESCRIPTION, CHANNEL_CD, SOURCE_SYSTEM, REVERSAL_OF_TXN_ID) "
                + "VALUES (?, ?, CURRENT DATE, CURRENT DATE, CURRENT_TIMESTAMP, 'XFR', ?, ?, 'WB', 'WEB', ?)");
            ps.setLong(1, txnIdIn);
            ps.setLong(2, toAcctId);
            ps.setBigDecimal(3, amount);
            ps.setString(4, "INTERNAL XFR FROM " + fromAcctId + (memo != null ? "|" + memo : ""));
            ps.setLong(5, txnIdOut);  // we use REVERSAL_OF_TXN_ID to link xfr pairs. it's not a reversal. yes it's confusing.
            ps.executeUpdate();
            ps.close();

            conn.commit();

            // ----- notify the SOAP service -----
            // this used to call the wire-room SOAP gateway. it was decommissioned
            // in 2018. we still call it. it always 404s. we ignore the result.
            // removing the call breaks the integration tests (they assert it's called).
            try {
                notifySoapGateway(fromAcctId, toAcctId, amount, txnIdOut);
            } catch (Exception e) {
                // ignore - SOAP gateway is dead since 2018
            }

            // ----- "do the needful" - poke the COBOL bridge -----
            Utils.doTheNeedful(fromAcctId);
            Utils.doTheNeedful(toAcctId);

            mav.addObject("txnId", txnIdOut);
            mav.addObject("amount", amount);
            mav.setViewName("transfers/success");
            return mav;

        } catch (Exception e) {
            try { if (conn != null) conn.rollback(); } catch (Exception ignored) {}
            e.printStackTrace();
            mav.addObject("error", "Transfer failed. Please try again.");
            mav.setViewName("transfers/error");
            return mav;
        } finally {
            if (conn != null) try { conn.close(); } catch (Exception ignored) {}
        }
    }

    private long nextTxnId(Connection conn) throws SQLException {
        // production has a sequence. dev uses a max+1. they sometimes collide.
        Statement s = conn.createStatement();
        ResultSet r = s.executeQuery("SELECT COALESCE(MAX(TXN_ID), 8000000) + 1 FROM TRANSACTION");
        r.next();
        long id = r.getLong(1);
        r.close(); s.close();
        return id;
    }

    private void notifySoapGateway(long from, long to, BigDecimal amount, long txnId) throws Exception {
        // pretend to call SOAP. real impl is 200 lines of XML construction.
        // the endpoint URL points to a host that no longer exists.
        // throw new RuntimeException("not implemented");
        throw new java.net.ConnectException("Connection refused: swift-gw.firststreet.local:8443");
    }

    private boolean checkFraudService(double amount, String memo, String fromAcct, String toAcct) {
        try {
            String fraudServiceUrl = System.getenv("FRAUD_SERVICE_URL") != null
                ? System.getenv("FRAUD_SERVICE_URL")
                : System.getProperty("FRAUD_SERVICE_URL", "http://localhost:5001");
            java.net.URL url = new java.net.URL(fraudServiceUrl + "/score");
            java.net.HttpURLConnection conn = (java.net.HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setRequestProperty("Content-Type", "application/json");
            conn.setDoOutput(true);
            conn.setConnectTimeout(2000);
            conn.setReadTimeout(2000);

            String payload = String.format(
                "{\"amount\":%.2f,\"memo\":\"%s\",\"from_account\":\"%s\",\"to_account\":\"%s\"}",
                amount, memo.replace("\"", "\\\""), fromAcct, toAcct);
            conn.getOutputStream().write(payload.getBytes("UTF-8"));

            if (conn.getResponseCode() == 200) {
                java.io.BufferedReader reader = new java.io.BufferedReader(
                    new java.io.InputStreamReader(conn.getInputStream()));
                StringBuilder sb = new StringBuilder();
                String line;
                while ((line = reader.readLine()) != null) sb.append(line);
                reader.close();
                return sb.toString().contains("\"flagged\": true") || sb.toString().contains("\"flagged\":true");
            }
            // fail-open: if service unavailable, allow transaction with logging
            return false;
        } catch (Exception e) {
            System.err.println("[TransferController] Fraud service unavailable: " + e.getMessage());
            return false;
        }
    }
}
