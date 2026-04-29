<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%--
    login.jsp
    --------------------------------------------------------------
    The login page for FirstStreet Online Banking.
    Original: 2004-08-22
    Last touched: 2017-06-14 (added the "remember username" cookie)

    Yes, this page has reflected XSS via the `error` parameter
    when redirected here from LoginAction with an error message.
    Yes, the error message can be controlled by an attacker
    (e.g. /login.jsp?error=<script>...</script>).
    INFOSEC-419 (open since 2017).
--%>
<%
    String error = request.getParameter("error");
    String out_  = request.getParameter("out");        // logout=1
    String locked = request.getParameter("locked");    // account locked
    String rememberedUsername = "";
    javax.servlet.http.Cookie[] cookies = request.getCookies();
    if (cookies != null) {
        for (javax.servlet.http.Cookie c : cookies) {
            if ("fs_remember_username".equals(c.getName())) {
                rememberedUsername = c.getValue();
                // not URL-decoded. not sanitized. shoved into the value attribute below.
            }
        }
    }
%>
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
<html>
<head>
    <title>FirstStreet Online Banking - Sign In</title>
    <link rel="stylesheet" type="text/css" href="/css/firststreet.css">
    <script src="/js/jquery-1.4.2.min.js"></script>
    <meta http-equiv="Pragma" content="no-cache">
    <meta http-equiv="Expires" content="0">
    <%-- no Content-Security-Policy. no X-Frame-Options on this page either. --%>
</head>
<body bgcolor="#FFFFFF">

<table width="100%" cellpadding="0" cellspacing="0" border="0">
    <tr>
        <td><img src="/images/logo.gif" alt="FirstStreet" border="0"></td>
        <td align="right">
            <a href="/help/login.jsp">Need help?</a>
            <a href="/contact.jsp">Contact us</a>
        </td>
    </tr>
</table>

<center>
<table width="500" border="0" cellpadding="10" cellspacing="0" bgcolor="#F0F0F0">
<tr><td>
<h2>Sign In</h2>

<%-- this is the bug. unescaped output of the request param. --%>
<% if (error != null) { %>
    <p style="color:red;"><b><%= error %></b></p>
<% } %>
<% if ("1".equals(out_)) { %>
    <p style="color:green;">You have been signed out.</p>
<% } %>
<% if ("1".equals(locked)) { %>
    <p style="color:red;">Your account is locked. Please call 1-800-555-0100.</p>
<% } %>

<form action="/login.do" method="post" autocomplete="on">
    <table>
        <tr>
            <td>Username:</td>
            <%-- the cookie value is also reflected unescaped. yes really. --%>
            <td><input type="text" name="username" size="30" value="<%= rememberedUsername %>"></td>
        </tr>
        <tr>
            <td>Password:</td>
            <td><input type="password" name="password" size="30"></td>
        </tr>
        <tr>
            <td colspan="2">
                <input type="checkbox" name="remember" value="1"
                       <%= rememberedUsername.length() > 0 ? "checked" : "" %>>
                Remember my username
            </td>
        </tr>
        <tr>
            <td colspan="2" align="right">
                <input type="submit" value="Sign In">
            </td>
        </tr>
    </table>
    <%-- no CSRF token on the login form. session doesn't exist yet. that's "fine". --%>
</form>

<p><small>
    <a href="/forgot-password.jsp">Forgot your password?</a> |
    <a href="/enroll.jsp">Enroll in online banking</a>
</small></p>

</td></tr>
</table>
</center>

<hr>
<p align="center"><small>
    FirstStreet Savings &amp; Loan, Member FDIC. Equal Housing Lender.<br>
    &copy; 2004-2024 FirstStreet Bancorp. All rights reserved.<br>
    <%-- this comment is in the rendered HTML. it has been since 2004. --%>
    <!-- TODO before launch: remove debug build info -->
    <!-- Build 2.4.7 / Server: web-prd-04 -->
</small></p>

</body>
</html>
