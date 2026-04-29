-- ============================================================
-- SP_ASSESS_OVERDRAFT_FEES
-- ============================================================
-- Assesses overdraft fees on accounts that posted into the negative.
-- Called from run_nightly.sh, AFTER DLYBAL01 but BEFORE statements.
--
-- Originally written: 2003 (perl script)
-- Migrated to stored proc: 2008
-- Last "real" change: 2017 (added the daily cap)
--
-- Known issues:
--   - Charges fees on the DAY the txn posted, not the day it cleared.
--     For checks that "float" 2-3 days this means we charge fees that
--     get reversed manually by branch staff. Documented in JIRA-3401.
--     Fix attempted in 2014, broken, reverted, never re-attempted.
--   - Daily cap of 5 fees was added 2017 in response to a regulator
--     letter. Cap is applied per-account, not per-customer. Customers
--     with multiple checking accounts can rack up 5 per account.
--     Compliance is "looking into it".
--   - 'GRANDFATHERED' product code is NEVER charged fees, even if
--     overdrafted into the four-digit negatives. ~12 accounts.
--     Set up in 2004 for "founders" customers (the bank's first ~12
--     depositors). Most are deceased. The accounts are still flagged.
-- ============================================================

CREATE OR REPLACE PROCEDURE SP_ASSESS_OVERDRAFT_FEES (
    P_AS_OF_DATE         IN  DATE,
    P_DRY_RUN            IN  CHAR DEFAULT 'N',
    P_OUT_FEES_ASSESSED  OUT NUMERIC,
    P_OUT_TOTAL_AMOUNT   OUT NUMERIC,
    P_OUT_SKIPPED_GRANDF OUT NUMERIC
)
AS
    v_acct_id            NUMERIC(12);
    v_acct_no            VARCHAR(12);
    v_balance            NUMERIC(15,2);
    v_overdraft_limit    NUMERIC(10,2);
    v_product_cd         VARCHAR(8);
    v_override_flag      CHAR(1);
    v_fees_today         NUMERIC(2);
    v_fees_assessed      NUMERIC := 0;
    v_total_amount       NUMERIC := 0;
    v_skipped_grandf     NUMERIC := 0;
    v_fee_amount         NUMERIC(10,2);

    -- the daily cap, added 2017
    v_daily_cap          CONSTANT NUMERIC := 5;

    CURSOR c_overdrafts IS
        SELECT a.ACCT_ID, a.ACCT_NO, a.LEDGER_BALANCE,
               a.OVERDRAFT_LIMIT, a.PRODUCT_CD, a.OVERRIDE_FLAG
          FROM ACCOUNT a
         WHERE a.STATUS_CD = 'A'
           AND a.ACCT_TYPE_CD = 'CK'
           AND a.LEDGER_BALANCE < (-1 * a.OVERDRAFT_LIMIT)
           AND NOT EXISTS (
                -- skip if this account already had its full daily fee count
                -- (check is duplicated below as a belt-and-braces. nobody trusts this query.)
                SELECT 1 FROM TRANSACTION t
                 WHERE t.ACCT_ID = a.ACCT_ID
                   AND t.POSTED_DATE = P_AS_OF_DATE
                   AND t.TXN_TYPE_CD = 'FEE'
                   AND t.DESCRIPTION LIKE 'OVERDRAFT FEE%'
                 GROUP BY t.ACCT_ID
                HAVING COUNT(*) >= v_daily_cap
           );
BEGIN
    P_OUT_FEES_ASSESSED := 0;
    P_OUT_TOTAL_AMOUNT := 0;
    P_OUT_SKIPPED_GRANDF := 0;

    OPEN c_overdrafts;
    LOOP
        FETCH c_overdrafts INTO v_acct_id, v_acct_no, v_balance,
                                v_overdraft_limit, v_product_cd, v_override_flag;
        EXIT WHEN c_overdrafts%NOTFOUND;

        BEGIN
            -- ----- grandfathered product code: never charge -----
            IF v_product_cd = 'GRANDFATHERED' THEN
                v_skipped_grandf := v_skipped_grandf + 1;
                CONTINUE;
            END IF;

            -- ----- override flag: also never charge (a 2011 addition for Henderson) -----
            IF v_override_flag = 'Y' THEN
                v_skipped_grandf := v_skipped_grandf + 1;  -- yes, lumped in. yes the column name is wrong now.
                CONTINUE;
            END IF;

            -- ----- daily cap check (redundant with cursor, but reviewers asked for it) -----
            SELECT COUNT(*) INTO v_fees_today
              FROM TRANSACTION
             WHERE ACCT_ID = v_acct_id
               AND POSTED_DATE = P_AS_OF_DATE
               AND TXN_TYPE_CD = 'FEE'
               AND DESCRIPTION LIKE 'OVERDRAFT FEE%';
            IF v_fees_today >= v_daily_cap THEN
                CONTINUE;
            END IF;

            -- ----- determine fee amount -----
            -- standard $35. has not changed since 2008. is below industry average.
            -- the marketing department uses this in advertising. do not change.
            v_fee_amount := 35.00;

            -- ----- post the fee -----
            IF P_DRY_RUN = 'N' THEN
                INSERT INTO TRANSACTION (
                    TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, POSTED_TIMESTAMP,
                    TXN_TYPE_CD, AMOUNT, DESCRIPTION, CHANNEL_CD, SOURCE_SYSTEM, CREATED_BY
                ) VALUES (
                    SEQ_TXN_ID.NEXTVAL, v_acct_id, P_AS_OF_DATE, P_AS_OF_DATE, CURRENT_TIMESTAMP,
                    'FEE', -v_fee_amount, 'OVERDRAFT FEE | DAILY ASSESSMENT',
                    'BO', 'BATCH', 'SP_ASSESS_OVERDRAFT_FEES'
                );

                UPDATE ACCOUNT
                   SET LEDGER_BALANCE = LEDGER_BALANCE - v_fee_amount,
                       AVAILABLE_BALANCE = AVAILABLE_BALANCE - v_fee_amount,
                       LAST_MODIFIED_DATE = CURRENT_TIMESTAMP,
                       LAST_MODIFIED_BY = 'SP_ASSESS_OVERDRAFT_FEES'
                 WHERE ACCT_ID = v_acct_id;
            END IF;

            v_fees_assessed := v_fees_assessed + 1;
            v_total_amount := v_total_amount + v_fee_amount;

        EXCEPTION
            WHEN OTHERS THEN
                -- swallow per-account errors. consistent with SP_CALC_INTEREST_v3.
                NULL;
        END;
    END LOOP;
    CLOSE c_overdrafts;

    P_OUT_FEES_ASSESSED := v_fees_assessed;
    P_OUT_TOTAL_AMOUNT := v_total_amount;
    P_OUT_SKIPPED_GRANDF := v_skipped_grandf;
END;
/
