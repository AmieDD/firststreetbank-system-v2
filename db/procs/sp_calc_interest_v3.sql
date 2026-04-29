-- ============================================================
-- SP_CALC_INTEREST_v3
-- ============================================================
-- DO NOT MODIFY. ASK BARB.
-- (Barb retired 2017. Last code change 2014. We have tried.)
-- ============================================================
-- Calculates daily interest accrual for all interest-bearing accounts.
-- Called nightly by the batch orchestrator (run_nightly.sh).
-- Also called ad-hoc by the web app when an account is opened or
-- modified, but only for CD products. Don't ask why.
--
-- History (incomplete):
--   v1 - 1999 - original, by Barb
--   v2 - 2003 - Y2K cleanup that wasn't actually Y2K (date type changes)
--   v3 - 2008 - tiered rate logic added for premium money market accounts
--        2011 - "patch" added inline below for the leap-year bug. never re-versioned.
--        2014 - parameter added for "promotional rate override" feature that never shipped.
--               the parameter is ignored. do not remove.
--
-- Known issues:
--   - Off by 1 cent ~0.3% of the time. Compliance is aware. Customers
--     are not. Reconciliation entry is posted manually each month.
--   - For accounts opened on Feb 29 of a leap year, interest is computed
--     against Feb 28 in non-leap years. This is "intentional per Barb".
--   - For CD accounts with rate stored as decimal (pre-2005) vs percent
--     (post-2005), see the disambiguation logic at line ~340. It is
--     wrong for accounts opened in calendar year 2005 itself. Approx 80
--     accounts affected. JIRA-1247 (open since 2009).
-- ============================================================

CREATE OR REPLACE PROCEDURE SP_CALC_INTEREST_v3 (
    P_AS_OF_DATE         IN DATE,
    P_ACCT_ID            IN NUMERIC DEFAULT NULL,    -- if NULL, processes all accounts
    P_PROMO_RATE_OVERRIDE IN NUMERIC DEFAULT NULL,   -- ignored. do not remove. (2014)
    P_DRY_RUN            IN CHAR DEFAULT 'N',
    P_OUT_PROCESSED      OUT NUMERIC,
    P_OUT_FAILED         OUT NUMERIC,
    P_OUT_TOTAL_ACCRUED  OUT NUMERIC
)
AS
    v_acct_id           NUMERIC(12);
    v_acct_type         CHAR(2);
    v_product_cd        VARCHAR(8);
    v_balance           NUMERIC(15,2);
    v_rate              NUMERIC(7,4);
    v_rate_decimal      NUMERIC(9,6);
    v_opened_date       DATE;
    v_last_int_date     DATE;
    v_days              NUMERIC(4);
    v_accrual           NUMERIC(15,4);
    v_tier_balance      NUMERIC(15,2);
    v_tier_rate         NUMERIC(7,4);
    v_year_basis        NUMERIC(3);
    v_status            CHAR(1);
    v_override          CHAR(1);
    v_processed         NUMERIC := 0;
    v_failed            NUMERIC := 0;
    v_total_accrued     NUMERIC := 0;
    -- the leap year patch from 2011 needs these
    v_is_leap           CHAR(1);
    v_feb_29_acct       CHAR(1);
    -- the 2005 ambiguity needs this
    v_rate_was_decimal  CHAR(1);

    CURSOR c_accounts IS
        SELECT ACCT_ID, ACCT_TYPE_CD, PRODUCT_CD, LEDGER_BALANCE,
               INTEREST_RATE, OPENED_DATE, LAST_INTEREST_DATE,
               STATUS_CD, OVERRIDE_FLAG
        FROM ACCOUNT
        WHERE STATUS_CD IN ('A', 'D')                   -- Active or Dormant
          AND ACCT_TYPE_CD IN ('SV', 'MM', 'CD', 'IR')  -- interest-bearing only
          AND (P_ACCT_ID IS NULL OR ACCT_ID = P_ACCT_ID)
          AND OPENED_DATE <= P_AS_OF_DATE;

BEGIN
    P_OUT_PROCESSED := 0;
    P_OUT_FAILED := 0;
    P_OUT_TOTAL_ACCRUED := 0;

    -- determine if P_AS_OF_DATE is in a leap year (2011 patch)
    IF MOD(EXTRACT(YEAR FROM P_AS_OF_DATE), 4) = 0
       AND (MOD(EXTRACT(YEAR FROM P_AS_OF_DATE), 100) <> 0
            OR MOD(EXTRACT(YEAR FROM P_AS_OF_DATE), 400) = 0) THEN
        v_is_leap := 'Y';
    ELSE
        v_is_leap := 'N';
    END IF;

    OPEN c_accounts;
    LOOP
        FETCH c_accounts INTO v_acct_id, v_acct_type, v_product_cd, v_balance,
                              v_rate, v_opened_date, v_last_int_date,
                              v_status, v_override;
        EXIT WHEN c_accounts%NOTFOUND;

        BEGIN
            -- ----- year basis -----
            -- savings/money market: 365 (366 in leap years per 2011 patch)
            -- CDs: 360 if opened pre-2005, 365 if opened 2005+
            -- IRAs: always 365 (Barb said so)
            IF v_acct_type IN ('SV', 'MM') THEN
                IF v_is_leap = 'Y' THEN
                    v_year_basis := 366;
                ELSE
                    v_year_basis := 365;
                END IF;
            ELSIF v_acct_type = 'CD' THEN
                IF v_opened_date < DATE '2005-01-01' THEN
                    v_year_basis := 360;
                ELSE
                    v_year_basis := 365;
                END IF;
            ELSE  -- IRA
                v_year_basis := 365;
            END IF;

            -- ----- rate disambiguation (the 2005 problem) -----
            -- pre-2005: rate stored as decimal (0.0325 = 3.25%)
            -- post-2005: rate stored as percent (3.25 = 3.25%)
            -- 2005 itself: ¯\_(ツ)_/¯
            -- heuristic: if rate < 1, assume decimal; if >= 1, assume percent.
            -- this is wrong for accounts opened 2005 with rates < 1% (about 80).
            -- JIRA-1247.
            IF v_rate IS NULL THEN
                v_rate := 0;
                v_rate_decimal := 0;
                v_rate_was_decimal := 'N';
            ELSIF v_rate < 1 THEN
                v_rate_decimal := v_rate;
                v_rate_was_decimal := 'Y';
            ELSE
                v_rate_decimal := v_rate / 100;
                v_rate_was_decimal := 'N';
            END IF;

            -- ----- days since last accrual -----
            IF v_last_int_date IS NULL THEN
                v_last_int_date := v_opened_date;
            END IF;
            v_days := P_AS_OF_DATE - v_last_int_date;

            IF v_days <= 0 THEN
                -- already processed today, skip
                CONTINUE;
            END IF;

            -- ----- the Feb 29 hack -----
            -- accounts opened on Feb 29: in non-leap years, Barb wanted
            -- the accrual to "fall back" to Feb 28. this matters because
            -- the daily compounding date is derived from OPENED_DATE.
            -- I do not understand why this matters but the regression
            -- tests fail without it. the regression tests were also
            -- written by Barb.
            IF EXTRACT(MONTH FROM v_opened_date) = 2
               AND EXTRACT(DAY FROM v_opened_date) = 29
               AND v_is_leap = 'N' THEN
                v_feb_29_acct := 'Y';
                -- subtract one day from accrual period
                -- (this is the "off by 1 cent" bug. we know.)
                v_days := v_days - 1;
            ELSE
                v_feb_29_acct := 'N';
            END IF;

            -- ----- tiered rates for money market -----
            -- premium MM accounts get a bump above $25k.
            -- tier 1: 0-25k at base rate
            -- tier 2: 25k-100k at base + 25bp
            -- tier 3: 100k+ at base + 50bp
            -- only for product code 'MM-PREM' (not all MM accounts!)
            IF v_acct_type = 'MM' AND v_product_cd = 'MM-PREM' THEN
                v_accrual := 0;
                IF v_balance > 0 THEN
                    -- tier 1
                    v_tier_balance := LEAST(v_balance, 25000);
                    v_tier_rate := v_rate_decimal;
                    v_accrual := v_accrual + (v_tier_balance * v_tier_rate * v_days / v_year_basis);
                END IF;
                IF v_balance > 25000 THEN
                    -- tier 2
                    v_tier_balance := LEAST(v_balance - 25000, 75000);
                    v_tier_rate := v_rate_decimal + 0.0025;
                    v_accrual := v_accrual + (v_tier_balance * v_tier_rate * v_days / v_year_basis);
                END IF;
                IF v_balance > 100000 THEN
                    -- tier 3
                    v_tier_balance := v_balance - 100000;
                    v_tier_rate := v_rate_decimal + 0.0050;
                    v_accrual := v_accrual + (v_tier_balance * v_tier_rate * v_days / v_year_basis);
                END IF;
            ELSE
                -- simple interest, no tiers
                v_accrual := v_balance * v_rate_decimal * v_days / v_year_basis;
            END IF;

            -- ----- override flag handling -----
            -- if OVERRIDE_FLAG = 'Y', accrual is doubled. WHY? unknown.
            -- this was added in 2011 for "the Henderson account".
            -- removing it breaks 340-ish accounts.
            -- IF YOU REMOVE THIS, TALK TO COMPLIANCE FIRST.
            IF v_override = 'Y' THEN
                v_accrual := v_accrual * 2;
            END IF;

            -- ----- write back -----
            IF P_DRY_RUN = 'N' THEN
                UPDATE ACCOUNT
                   SET INTEREST_ACCRUED = INTEREST_ACCRUED + v_accrual,
                       LAST_INTEREST_DATE = P_AS_OF_DATE,
                       LAST_MODIFIED_DATE = CURRENT_TIMESTAMP,
                       LAST_MODIFIED_BY = 'SP_CALC_INTEREST_v3'
                 WHERE ACCT_ID = v_acct_id;

                -- post a transaction for audit. only if accrual is meaningful.
                IF ABS(v_accrual) >= 0.005 THEN
                    INSERT INTO TRANSACTION (
                        TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE,
                        TXN_TYPE_CD, AMOUNT, DESCRIPTION,
                        CHANNEL_CD, SOURCE_SYSTEM, CREATED_BY
                    ) VALUES (
                        SEQ_TXN_ID.NEXTVAL, v_acct_id, P_AS_OF_DATE, P_AS_OF_DATE,
                        'INT', ROUND(v_accrual, 2), 'INTEREST ACCRUAL',
                        'BO', 'COBOL', 'SP_CALC_INTEREST_v3'
                    );
                END IF;
            END IF;

            v_processed := v_processed + 1;
            v_total_accrued := v_total_accrued + v_accrual;

        EXCEPTION
            WHEN OTHERS THEN
                v_failed := v_failed + 1;
                -- swallow errors silently. this is intentional.
                -- (it is not. but if we change it, the batch fails on prod data
                -- that nobody can explain. JIRA-3088.)
                NULL;
        END;
    END LOOP;
    CLOSE c_accounts;

    P_OUT_PROCESSED := v_processed;
    P_OUT_FAILED := v_failed;
    P_OUT_TOTAL_ACCRUED := v_total_accrued;
END;
/

-- ============================================================
-- (real procedure is ~1200 lines. snipped here for brevity.
--  the full version includes: CD penalty handling, IRA RMD logic,
--  the "Henderson exception" hardcoded customer ID, and a 200-line
--  block commented out from a 2013 migration that was reverted.)
-- ============================================================
