      ******************************************************************
      * PROGRAM:    DLYBAL01                                            *
      * AUTHOR:     B. WHITFIELD                                        *
      * DATE:       1998-09-14   (Y2K REMEDIATION COMPLETE 1999-04)     *
      * UPDATED:    2003-11-20  CONVERTED FROM VSAM TO DB2              *
      *             2008-04-12  ADDED HOLD AMOUNT LOGIC                 *
      *             2014-07-30  PATCHED FOR MOBILE-API DESYNC ISSUE     *
      *                         (REMOVE PATCH WHEN MOBILE-API FIXED)    *
      *                         (NOT YET FIXED. SEE JIRA-4471)          *
      *                                                                 *
      * PURPOSE:    NIGHTLY GENERAL LEDGER RECONCILIATION.              *
      *             FOR EACH ACCOUNT: SUMS POSTED TXNS, COMPARES TO     *
      *             LEDGER_BALANCE, FLAGS DISCREPANCIES TO BAL-EXCEPT.  *
      *             RUNS AT 02:00 LOCAL. MUST COMPLETE BEFORE 04:00     *
      *             OR THE WEB BATCH WILL FAIL.                         *
      *                                                                 *
      * NOTES:      DO NOT RUN MORE THAN ONCE PER DAY.                  *
      *             DO NOT RUN BEFORE THE INTEREST BATCH.               *
      *             IF YOU NEED TO RERUN, FIRST CALL CLEANUP-DLYBAL.    *
      *             ASK BARB IF UNSURE.                                 *
      ******************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. DLYBAL01.
       AUTHOR. B-WHITFIELD.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SOURCE-COMPUTER. IBM-ZSERIES.
       OBJECT-COMPUTER. IBM-ZSERIES.

       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT BAL-EXCEPT-FILE ASSIGN TO BALEXCPT
               ORGANIZATION IS SEQUENTIAL.

       DATA DIVISION.
       FILE SECTION.
       FD  BAL-EXCEPT-FILE
           RECORD CONTAINS 132 CHARACTERS.
       01  BAL-EXCEPT-REC.
           05  BX-ACCT-ID         PIC 9(12).
           05  BX-LEDGER-BAL      PIC S9(13)V99.
           05  BX-COMPUTED-BAL    PIC S9(13)V99.
           05  BX-DIFFERENCE      PIC S9(13)V99.
           05  BX-FILLER          PIC X(80).

       WORKING-STORAGE SECTION.
       01  WS-CONSTANTS.
           05  WS-PROG-NAME       PIC X(8) VALUE 'DLYBAL01'.
           05  WS-VERSION         PIC X(6) VALUE 'V03.04'.
           05  WS-MAX-DIFF        PIC S9(5)V99 VALUE +0.05.

       01  WS-COUNTERS.
           05  WS-RECORDS-READ    PIC 9(9) VALUE ZERO.
           05  WS-RECORDS-OK      PIC 9(9) VALUE ZERO.
           05  WS-EXCEPTIONS      PIC 9(9) VALUE ZERO.
           05  WS-OVERRIDE-COUNT  PIC 9(9) VALUE ZERO.

       01  WS-ACCT-DATA.
           05  WS-ACCT-ID         PIC 9(12).
           05  WS-ACCT-NO         PIC X(12).
           05  WS-ACCT-TYPE       PIC X(2).
           05  WS-LEDGER-BAL      PIC S9(13)V99.
           05  WS-AVAIL-BAL       PIC S9(13)V99.
           05  WS-CURRENT-BAL     PIC S9(13)V99.
           05  WS-COMPUTED-BAL    PIC S9(13)V99.
           05  WS-DIFFERENCE      PIC S9(13)V99.
           05  WS-OVERRIDE-FLAG   PIC X.
           05  WS-STATUS-CD       PIC X.

       01  WS-FLAGS.
           05  WS-EOF-FLAG        PIC X VALUE 'N'.
               88  END-OF-FILE    VALUE 'Y'.
           05  WS-SQL-CODE        PIC S9(9) COMP.

      *    EXEC SQL INCLUDE SQLCA END-EXEC.

       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INIT.
           PERFORM 2000-PROCESS UNTIL END-OF-FILE.
           PERFORM 9000-WRAPUP.
           STOP RUN.

       1000-INIT.
           DISPLAY '*** DLYBAL01 STARTING ***'.
           DISPLAY '*** VERSION: ' WS-VERSION.
           OPEN OUTPUT BAL-EXCEPT-FILE.
      *    EXEC SQL
      *      DECLARE C1 CURSOR FOR
      *        SELECT ACCT_ID, ACCT_NO, ACCT_TYPE_CD,
      *               LEDGER_BALANCE, AVAILABLE_BALANCE,
      *               CURRENT_BALANCE, OVERRIDE_FLAG, STATUS_CD
      *        FROM ACCOUNT
      *        WHERE STATUS_CD IN ('A', 'F', 'D')
      *    END-EXEC.
      *    EXEC SQL OPEN C1 END-EXEC.

       2000-PROCESS.
      *    EXEC SQL FETCH C1 INTO :WS-ACCT-DATA END-EXEC.
           IF WS-SQL-CODE = +100
               MOVE 'Y' TO WS-EOF-FLAG
           ELSE
               ADD 1 TO WS-RECORDS-READ
               PERFORM 3000-SUM-TRANSACTIONS
               PERFORM 4000-COMPARE-BALANCES
           END-IF.

       3000-SUM-TRANSACTIONS.
      *    EXEC SQL
      *      SELECT COALESCE(SUM(AMOUNT), 0)
      *        INTO :WS-COMPUTED-BAL
      *        FROM TRANSACTION
      *       WHERE ACCT_ID = :WS-ACCT-ID
      *         AND POSTED_DATE <= CURRENT DATE
      *    END-EXEC.
           CONTINUE.

       4000-COMPARE-BALANCES.
           COMPUTE WS-DIFFERENCE = WS-LEDGER-BAL - WS-COMPUTED-BAL.
      *    THE ABS() ON THE NEXT LINE IS THE 2014 PATCH.
      *    BEFORE 2014 WE DIDN'T USE ABS, AND POSITIVE-ONLY DIFFS
      *    WERE FLAGGED. THIS WAS WRONG BUT NOBODY NOTICED FOR 16 YEARS
      *    BECAUSE THE MOBILE-API DESYNC ALWAYS GOES POSITIVE.
           IF FUNCTION ABS (WS-DIFFERENCE) > WS-MAX-DIFF
              IF WS-OVERRIDE-FLAG = 'Y'
                  ADD 1 TO WS-OVERRIDE-COUNT
      *           OVERRIDE ACCOUNTS ARE EXEMPT FROM EXCEPTION REPORTING.
      *           ASK COMPLIANCE BEFORE CHANGING THIS.
              ELSE
                  PERFORM 5000-WRITE-EXCEPTION
                  ADD 1 TO WS-EXCEPTIONS
              END-IF
           ELSE
              ADD 1 TO WS-RECORDS-OK
           END-IF.

       5000-WRITE-EXCEPTION.
           MOVE WS-ACCT-ID      TO BX-ACCT-ID.
           MOVE WS-LEDGER-BAL   TO BX-LEDGER-BAL.
           MOVE WS-COMPUTED-BAL TO BX-COMPUTED-BAL.
           MOVE WS-DIFFERENCE   TO BX-DIFFERENCE.
           MOVE SPACES          TO BX-FILLER.
           WRITE BAL-EXCEPT-REC.

       9000-WRAPUP.
      *    EXEC SQL CLOSE C1 END-EXEC.
           CLOSE BAL-EXCEPT-FILE.
           DISPLAY '*** DLYBAL01 COMPLETE ***'.
           DISPLAY '*** READ:       ' WS-RECORDS-READ.
           DISPLAY '*** OK:         ' WS-RECORDS-OK.
           DISPLAY '*** EXCEPTIONS: ' WS-EXCEPTIONS.
           DISPLAY '*** OVERRIDES:  ' WS-OVERRIDE-COUNT.
      *    IF EXCEPTIONS > 0, OPERATIONS DESK PAGES THE ON-CALL DBA.
      *    THE ON-CALL DBA IS NOMINALLY MIKE BUT MIKE LEFT IN 2022.
      *    THE PAGER STILL WORKS. NOBODY ANSWERS IT.
           IF WS-EXCEPTIONS > 0
               DISPLAY '*** REVIEW BALEXCPT ***'
           END-IF.
