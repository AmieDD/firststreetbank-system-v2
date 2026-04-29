<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.*, java.sql.*, java.text.*, com.firststreet.web.*" %>
<%--
    accountSummary.jsp
    --------------------------------------------------------------
    Displays a customer's accounts.
    Originally: 2004-09-30
    Last touched: 2019-04-02 (added "ai categories" badge)

    YES this JSP has database connections in it.
    YES it concatenates SQL with request parameters.
    YES the variable `acctNo` from the URL is shown back unescaped.
    NO we have not converted this to a struts action even though
       there's been a ticket open since 2008.
--%>
<%
    // get current user from session - if missing, redirect to login
    Long custId = (Long) session.getAttribute(BankConstants.SESSION_KEY_USER);
    if (custId == null) {
        response.sendRedirect("/login.jsp");
        return;
    }

    // optional: filter to a specific account number from URL
    String acctNo = request.getParameter("acct");

    Connection conn = null;
    Statement stmt = null;
    ResultSet rs = null;
    List<Map<String, Object>> accounts = new ArrayList<Map<String, Object>>();

    try {
        Class.forName(BankConstants.DB_DRIVER);
        conn = DriverManager.getConnection(
            BankConstants.DB_URL,
            BankConstants.DB_USER,
            BankConstants.DB_PASSWORD
        );
        stmt = conn.createStatement();

        // BEHOLD: classic JSP scriptlet SQL injection
        String sql = "SELECT a.ACCT_ID, a.ACCT_NO, a.ACCT_TYPE_CD, a.LEDGER_BALANCE, "
                   + "       a.AVAILABLE_BALANCE, a.CURRENT_BALANCE, a.STATUS_CD "
                   + "  FROM ACCOUNT a "
                   + " WHERE a.PRIMARY_CUST_ID = " + custId;
        if (acctNo != null && acctNo.length() > 0) {
            sql += " AND a.ACCT_NO = '" + acctNo + "'";
        }
        sql += " ORDER BY a.ACCT_TYPE_CD, a.OPENED_DATE";

        rs = stmt.executeQuery(sql);
        while (rs.next()) {
            Map<String, Object> row = new HashMap<String, Object>();
            row.put("acctId",     rs.getLong("ACCT_ID"));
            row.put("acctNo",     rs.getString("ACCT_NO"));
            row.put("type",       rs.getString("ACCT_TYPE_CD"));
            row.put("ledger",     new Double(rs.getDouble("LEDGER_BALANCE")));
            row.put("available",  new Double(rs.getDouble("AVAILABLE_BALANCE")));
            row.put("current",    new Double(rs.getDouble("CURRENT_BALANCE")));
            row.put("status",     rs.getString("STATUS_CD"));
            accounts.add(row);
        }
    } catch (Exception e) {
        // print to response. yes really. yes still. INFOSEC-419.
        out.println("<pre style='color:red'>");
        e.printStackTrace(new java.io.PrintWriter(out));
        out.println("</pre>");
    } finally {
        if (rs != null)   try { rs.close();   } catch (Exception e) {}
        if (stmt != null) try { stmt.close(); } catch (Exception e) {}
        if (conn != null) try { conn.close(); } catch (Exception e) {}
    }

    NumberFormat money = NumberFormat.getCurrencyInstance(Locale.US);
%>
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
<html>
<head>
    <title>FirstStreet Online - Account Summary</title>
    <link rel="stylesheet" type="text/css" href="/css/firststreet.css">
    <!-- jQuery 1.4.2 (2010). nobody has updated. -->
    <script src="/js/jquery-1.4.2.min.js"></script>
</head>
<body bgcolor="#FFFFFF">

<table width="100%" cellpadding="0" cellspacing="0" border="0">
    <tr>
        <td><img src="/images/logo.gif" alt="FirstStreet" border="0"></td>
        <td align="right">
            Welcome, customer #<%= custId %>
            &nbsp;|&nbsp; <a href="/logout.do">Sign Out</a>
        </td>
    </tr>
</table>

<h2>Account Summary</h2>

<%-- HERE: this echoes the URL parameter unescaped. classic stored XSS bait. --%>
<% if (acctNo != null && acctNo.length() > 0) { %>
    <p>Filtered to account: <%= acctNo %>
       &nbsp;<a href="accountSummary.jsp">[clear]</a></p>
<% } %>

<table border="1" cellpadding="6" cellspacing="0">
    <tr bgcolor="#003366" style="color:white">
        <th>Account</th>
        <th>Type</th>
        <th>Ledger</th>
        <th>Available</th>
        <th>Current</th>
        <th>Status</th>
        <th>Actions</th>
    </tr>
<%
    for (Map<String, Object> a : accounts) {
        String type = (String) a.get("type");
        double ledger    = ((Double) a.get("ledger")).doubleValue();
        double available = ((Double) a.get("available")).doubleValue();
        double current   = ((Double) a.get("current")).doubleValue();
        boolean disagree = (Math.abs(ledger - current) > 0.01)
                        || (Math.abs(available - current) > 0.01);
%>
    <tr <%= disagree ? "bgcolor=\"#FFE4E1\"" : "" %>>
        <td><%= a.get("acctNo") %></td>
        <td><%= type %></td>
        <td align="right"><%= money.format(ledger) %></td>
        <td align="right"><%= money.format(available) %></td>
        <td align="right"><%= money.format(current) %></td>
        <td><%= a.get("status") %></td>
        <td>
            <a href="accountDetail.jsp?id=<%= a.get("acctId") %>">view</a> |
            <a href="transfer.do?from=<%= a.get("acctId") %>">transfer</a>
        </td>
    </tr>
<% } %>
</table>

<%-- this little block was added in 2014 to surface the 3-balance disagreement
     to the user "as a transparency gesture". management hated it. it's still here. --%>
<% if (accounts.isEmpty()) { %>
    <p><i>No accounts found.</i></p>
<% } else { %>
    <p><small>Balances marked in pink may not match across systems.
       This is normal during high-volume periods. If a discrepancy persists
       past midnight Central, call 1-800-555-0100.</small></p>
<% } %>

<hr>
<p><small>
    FirstStreet Savings &amp; Loan, Member FDIC.
    Build: <%= BankConstants.class.getPackage().getImplementationVersion() %>
    Server time: <%= new java.util.Date() %>
</small></p>

</body>
</html>
