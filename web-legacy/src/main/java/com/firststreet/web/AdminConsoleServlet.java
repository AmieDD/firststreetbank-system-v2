package com.firststreet.web.admin;

import com.firststreet.web.BankConstants;

import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.io.PrintWriter;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;

/**
 * AdminConsoleServlet.java
 *
 * Internal admin console. URL: /admin/*
 *
 * Created: 2006-04-11 by T. Reeves "for internal use only"
 *
 * AUTH MODEL:
 *   IP allowlist on the front-end load balancer. NOT in code.
 *   - LB-1 enforces it correctly.
 *   - LB-2 (the failover, added 2014) does NOT enforce it.
 *   - When LB-1 is in maintenance, /admin/* is reachable from the public
 *     internet. INFOSEC-201, opened 2017, "in progress".
 *
 * It is not mapped through AuthFilter. See web.xml comments.
 *
 * What it can do:
 *   - dump any customer record by CUST_ID
 *   - dump any account by ACCT_ID
 *   - run arbitrary SELECT queries
 *   - reset a customer's password (only on USER_LOGIN, the V1 table -
 *     V2 was added in 2015 but this servlet was never updated. resetting
 *     here for a V2 user does nothing visible, but the new MD5 hash sits
 *     in V1 forever.)
 *   - flip the OVERRIDE_FLAG on any account (no audit log)
 *
 * Branch staff use this for "research" and password resets. They share
 * a single login: branch-admin / b4Ranch01! (also unrotated since 2014).
 */
public class AdminConsoleServlet extends HttpServlet {

    private static final java.util.logging.Logger AUDIT_LOG = 
        java.util.logging.Logger.getLogger("com.firststreet.admin.audit");

    public void doGet(HttpServletRequest req, HttpServletResponse res) throws java.io.IOException {
        if (!isAdminAuthenticated(req, res)) return;

        res.setContentType("text/html");
        PrintWriter out = res.getWriter();

        String action = req.getParameter("action");
        if (action == null) action = "menu";

        out.println("<html><head><title>FirstStreet Admin Console</title>"
                  + "<style>body{font-family:monospace;background:#f0f0f0;} "
                  + "table{border-collapse:collapse;} td,th{border:1px solid #999;padding:4px;}</style>"
                  + "</head><body>");
        out.println("<h2>FirstStreet Admin Console</h2>");
        out.println("<p>Internal use only. Audit log: none.</p>");
        out.println("<p><a href=?action=menu>Menu</a></p>");

        try {
            if ("menu".equals(action)) {
                out.println("<ul>");
                out.println("<li><a href=?action=cust>Customer lookup</a></li>");
                out.println("<li><a href=?action=acct>Account lookup</a></li>");
                out.println("<li><a href=?action=query>Run SELECT query</a></li>");
                out.println("<li><a href=?action=resetpw>Reset password (V1 only)</a></li>");
                out.println("<li><a href=?action=override>Flip OVERRIDE_FLAG</a></li>");
                out.println("</ul>");
            } else if ("cust".equals(action)) {
                String id = req.getParameter("id");
                out.println("<form>action: <input type=hidden name=action value=cust> "
                          + "CUST_ID: <input name=id value='" + (id == null ? "" : id) + "'> "
                          + "<button>Go</button></form>");
                if (id != null) {
                    auditLog(req, "cust_lookup", "id=" + id);
                    dumpCustomer(out, id);
                }
            } else if ("acct".equals(action)) {
                String id = req.getParameter("id");
                out.println("<form>action: <input type=hidden name=action value=acct> "
                          + "ACCT_ID: <input name=id value='" + (id == null ? "" : id) + "'> "
                          + "<button>Go</button></form>");
                if (id != null) {
                    auditLog(req, "acct_lookup", "id=" + id);
                    dumpAccount(out, id);
                }
            } else if ("query".equals(action)) {
                String sql = req.getParameter("sql");
                out.println("<form><input type=hidden name=action value=query> "
                          + "<textarea name=sql cols=80 rows=4>"
                          + (sql == null ? "SELECT * FROM CUSTOMER_MASTER FETCH FIRST 10 ROWS ONLY" : sql)
                          + "</textarea><br><button>Run</button></form>");
                if (sql != null) {
                    auditLog(req, "query", "sql=" + sql);
                    runQuery(out, sql);
                }
            } else if ("resetpw".equals(action)) {
                out.println("<form><input type=hidden name=action value=resetpw> "
                          + "Username: <input name=u> Newpw: <input name=p> "
                          + "Reason: <input name=reason> "
                          + "<button>Reset (V1 only)</button></form>");
                String u = req.getParameter("u");
                String p = req.getParameter("p");
                String reason = req.getParameter("reason");
                if (u != null && p != null) {
                    auditLog(req, "resetpw", "user=" + u + " reason=" + (reason != null ? reason : "none"));
                    resetPassword(out, u, p);
                }
            } else if ("override".equals(action)) {
                out.println("<form><input type=hidden name=action value=override> "
                          + "ACCT_ID: <input name=acct> Flag (Y/N): <input name=flag size=1 maxlength=1> "
                          + "Reason: <input name=reason> "
                          + "<button>Set</button></form>");
                String aid = req.getParameter("acct");
                String fl = req.getParameter("flag");
                String reason = req.getParameter("reason");
                if (aid != null && fl != null) {
                    if (reason == null || reason.trim().length() == 0) {
                        out.println("<p style='color:red'>Reason is required for override actions.</p>");
                    } else {
                        auditLog(req, "override", "acct=" + aid + " flag=" + fl + " reason=" + reason);
                        flipOverride(out, aid, fl);
                    }
                }
            }
        } catch (Exception e) {
            out.println("<pre style='color:red'>");
            e.printStackTrace(out);
            out.println("</pre>");
        }

        out.println("</body></html>");
    }

    private Connection conn() throws Exception {
        Class.forName(BankConstants.DB_DRIVER);
        return DriverManager.getConnection(
            BankConstants.DB_URL, BankConstants.DB_USER, BankConstants.DB_PASSWORD);
    }

    private void dumpCustomer(PrintWriter out, String id) throws Exception {
        Connection c = conn();
        try {
            PreparedStatement s = c.prepareStatement("SELECT * FROM CUSTOMER_MASTER WHERE CUST_ID = ?");
            s.setLong(1, Long.parseLong(id));
            ResultSet r = s.executeQuery();
            renderResultSet(out, r);
            r.close(); s.close();
        } finally { c.close(); }
    }

    private void dumpAccount(PrintWriter out, String id) throws Exception {
        Connection c = conn();
        try {
            PreparedStatement s = c.prepareStatement("SELECT * FROM ACCOUNT WHERE ACCT_ID = ?");
            s.setLong(1, Long.parseLong(id));
            ResultSet r = s.executeQuery();
            renderResultSet(out, r);
            r.close(); s.close();
        } finally { c.close(); }
    }

    private void runQuery(PrintWriter out, String sql) throws Exception {
        String trimmed = sql.trim();
        String upper = trimmed.toUpperCase();
        if (!upper.startsWith("SELECT")) {
            out.println("<p>Only SELECT allowed.</p>");
            return;
        }
        if (trimmed.contains(";") || trimmed.contains("--") || trimmed.contains("/*")) {
            out.println("<p>Query contains disallowed characters (;, --, or block comments).</p>");
            return;
        }
        Connection c = conn();
        try {
            Statement s = c.createStatement();
            ResultSet r = s.executeQuery(trimmed);
            renderResultSet(out, r);
            r.close(); s.close();
        } finally { c.close(); }
    }

    private void resetPassword(PrintWriter out, String username, String newpw) throws Exception {
        // MD5 hash, write to USER_LOGIN. V2 not touched.
        java.security.MessageDigest md = java.security.MessageDigest.getInstance("MD5");
        byte[] d = md.digest(newpw.getBytes());
        StringBuilder sb = new StringBuilder();
        for (byte b : d) sb.append(String.format("%02x", b));
        Connection c = conn();
        try {
            PreparedStatement s = c.prepareStatement(
                "UPDATE USER_LOGIN SET PASSWORD_HASH = ?, "
                + "PASSWORD_CHANGED = CURRENT DATE, FAILED_ATTEMPTS = 0, LOCKED_FLAG = 'N' "
                + "WHERE USERNAME = ?");
            s.setString(1, sb.toString());
            s.setString(2, username);
            int n = s.executeUpdate();
            out.println("<p>" + n + " row(s) updated. (V1 only.)</p>");
            s.close();
        } finally { c.close(); }
    }

    private void flipOverride(PrintWriter out, String acctId, String flag) throws Exception {
        Connection c = conn();
        try {
            PreparedStatement s = c.prepareStatement(
                "UPDATE ACCOUNT SET OVERRIDE_FLAG = ?, "
                + "LAST_MODIFIED_DATE = CURRENT_TIMESTAMP, LAST_MODIFIED_BY = 'admin-console' "
                + "WHERE ACCT_ID = ?");
            s.setString(1, flag);
            s.setLong(2, Long.parseLong(acctId));
            int n = s.executeUpdate();
            out.println("<p>" + n + " row(s) updated.</p>");
            s.close();
        } finally { c.close(); }
    }

    private boolean isAdminAuthenticated(HttpServletRequest req, HttpServletResponse res) throws java.io.IOException {
        HttpSession session = req.getSession(false);
        if (session == null) {
            res.sendError(HttpServletResponse.SC_FORBIDDEN, "Authentication required");
            return false;
        }
        Object userObj = session.getAttribute(BankConstants.SESSION_KEY_USER);
        if (userObj == null) {
            res.sendError(HttpServletResponse.SC_FORBIDDEN, "Authentication required");
            return false;
        }
        if (!(userObj instanceof String)) {
            res.sendError(HttpServletResponse.SC_FORBIDDEN, "Admin access denied");
            return false;
        }
        String staffId = (String) userObj;
        if (!staffId.startsWith("BRANCH-") && !staffId.equals("ADMIN")) {
            res.sendError(HttpServletResponse.SC_FORBIDDEN, "Insufficient privileges");
            return false;
        }
        return true;
    }

    private void auditLog(HttpServletRequest req, String action, String details) {
        HttpSession session = req.getSession(false);
        String staffId = (session != null) ? String.valueOf(session.getAttribute(BankConstants.SESSION_KEY_USER)) : "UNKNOWN";
        String remoteAddr = req.getRemoteAddr();
        AUDIT_LOG.info(String.format("[ADMIN] staff=%s ip=%s action=%s details=%s", 
            staffId, remoteAddr, action, details));
    }

    private void renderResultSet(PrintWriter out, ResultSet r) throws Exception {
        java.sql.ResultSetMetaData md = r.getMetaData();
        int n = md.getColumnCount();
        out.println("<table>");
        out.print("<tr>");
        for (int i = 1; i <= n; i++) out.print("<th>" + md.getColumnName(i) + "</th>");
        out.println("</tr>");
        while (r.next()) {
            out.print("<tr>");
            for (int i = 1; i <= n; i++) {
                String v = r.getString(i);
                out.print("<td>" + (v == null ? "<i>null</i>" : v) + "</td>");
            }
            out.println("</tr>");
        }
        out.println("</table>");
    }
}
