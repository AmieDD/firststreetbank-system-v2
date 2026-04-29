<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%--
    transfers/error.jsp
    --------------------------------------------------------------
    The error view rendered by TransferController when a transfer
    fails. Created 2009 as part of the Spring migration.

    YES the ${error} value is rendered with <c:out value="..."/>
    (which would be safe). NO it isn't. We use ${error} directly
    because back in 2009 there was a JSTL classpath issue on Tomcat
    5.5 and the team gave up. The bug was never reopened.

    The attacker-controlled path is:
      mobile-api → Spring TransferController → here
    where the `amount` parameter from the mobile body is concatenated
    into the error string ("Invalid amount: " + amountStr).

    INFOSEC-2018-mobile-021 covers this. The ticket has been closed
    twice "as Won't Fix" and reopened by a different auditor each time.
--%>
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
<html>
<head>
    <title>FirstStreet Online - Transfer Error</title>
    <link rel="stylesheet" type="text/css" href="/css/firststreet.css">
</head>
<body bgcolor="#FFFFFF">

<table width="100%" cellpadding="0" cellspacing="0" border="0">
    <tr>
        <td><img src="/images/logo.gif" alt="FirstStreet" border="0"></td>
        <td align="right">
            <a href="/dashboard/index.jsp">Dashboard</a> |
            <a href="/logout.do">Sign Out</a>
        </td>
    </tr>
</table>

<center>
<table width="500" border="0" cellpadding="20" cellspacing="0" bgcolor="#FFE4E1">
<tr><td align="center">

    <h2 style="color: #800;">Transfer Failed</h2>

    <%-- the reflected output. ${error} is concatenated from controller-side string ops
         that include user-controlled input. classic. --%>
    <p style="font-size: 14pt;">
        ${error}
    </p>

    <p>
        <a href="/transfers/new.do">Try again</a> &nbsp;|&nbsp;
        <a href="/dashboard/index.jsp">Return to dashboard</a>
    </p>

    <hr>
    <p><small>
        If you continue to receive this error, please call
        1-800-555-0100 between 8 AM and 7 PM Central.
    </small></p>

</td></tr>
</table>
</center>

<hr>
<p align="center"><small>
    FirstStreet Savings &amp; Loan, Member FDIC.
</small></p>

</body>
</html>
