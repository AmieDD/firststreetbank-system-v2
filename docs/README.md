# FirstStreet Savings & Loan — Core Banking Platform

> **Internal documentation. Not for distribution.**
> Last meaningfully updated: 2019-08-14
> Owner: ~~Mike Donnelly~~ ~~Sarah Park~~ Currently unassigned

## Overview

This repository contains FirstStreet's core retail banking platform. It
serves online banking (web), mobile, and the back-office tooling used by
branch staff.

The platform consists of **four** components:

1. **Core Ledger** — COBOL/DB2 mainframe component. Source of truth for
   all balances and transaction posting.
2. **Online Banking Web App** — Java/Struts web application.
3. **Mobile API** — Node.js REST service for the iOS/Android apps.
4. **Fraud Detection Service** — Python service for transaction scoring.

> *(Editor's note 2024: there is a fifth component, the AI categorizer
> Flask app, added in 2023. It is not officially documented because it
> was not officially approved. It is in production.)*

## Architecture

```
                  ┌──────────────┐
                  │  Customer    │
                  │  (browser)   │
                  └──────┬───────┘
                         │ HTTPS
                  ┌──────▼───────┐         ┌──────────────┐
                  │  Web App     │────────▶│  Core Ledger │
                  │  (Java)      │         │  (COBOL)     │
                  └──────┬───────┘         └──────▲───────┘
                         │                        │
                  ┌──────▼───────┐                │
                  │  DB2 Database├────────────────┘
                  └──────▲───────┘
                         │
                  ┌──────┴───────┐
                  │  Mobile API  │
                  │  (Node.js)   │
                  └──────────────┘

(Diagram is from 2014. Does not show: Spring controller layer (2009),
Python fraud service (2019), AI categorizer (2023), the read-replica
the fraud service uses, or the SOAP gateway (decommissioned 2018 but
still wired up). For the actual current architecture, see the visio
file in /docs/architecture.vsd. The visio file is also from 2014.)
```

## Repository layout

```
firststreet-bank/
├── core-cobol/          # Mainframe COBOL (read-only - changes via JCL submit)
├── web-legacy/          # 2004 Struts/JSP web app
├── web-spring/          # 2009 Spring controllers (partial migration)
├── mobile-api/          # 2014 Node.js mobile REST API
├── fraud-service/       # 2019 Python fraud scoring batch
├── ai-categorizer/      # (undocumented - see source)
├── db/                  # Schema, stored procs, seed data
├── batch/               # Cron-driven nightly orchestration
└── docs/                # This stuff. Mostly out of date.
```

## Building

### Prerequisites

- Java 1.4 (yes, really; the legacy module won't compile on 8+ without
  modifications we have not made)
- Java 8 (for the Spring module)
- Apache Ant 1.6 (for legacy)
- Maven 2.2.1 (for spring)
- Node.js 0.12+ (for mobile-api; we run 8 in prod)
- Python 3.6 (for fraud-service)
- DB2 client libraries

> *No, we do not have a single build tool. No, we do not have CI.*

### Build steps

```bash
cd web-legacy && ant deploy
cd web-spring && mvn package
cd mobile-api && npm install
cd fraud-service && pip install -r requirements.txt
```

> *(Editor: as of late 2023, the `ant deploy` step requires a signed
> jar from a build server that no longer exists. Production deploys
> reuse the WAR last built by Mike in 2022. Source-of-truth WAR is at
> `\\fileshare\releases\firststreet-web-2.4.7-LAST_GOOD.war`.)*

## Configuration

Most configuration lives in code:

- `BankConstants.java` — DB credentials, routing numbers, feature flags
- `applicationContext.xml` — Spring beans (also has DB credentials,
  drift from BankConstants periodically)
- `mobile-api/server.js` — JWT secret, DB connection (top of file)
- `fraud-service/fraud_score.py` — DB connection at top
- `ai-categorizer/app.py` — OpenAI key + DB connection at top

> Configuration via environment variables / external config files is
> on the roadmap. (Has been since 2017.)

## Database access

Production DB: `corebank-prd-01.firststreet.local` (DB2 LUW 11.5)
Replica:       `corebank-rep-01.firststreet.local` (DB2 LUW, 15-min delay)

Credentials: see `BankConstants.java`.
> *Yes, in source. Yes, all four services use the same `WEBAPP_RW` user.*
> *INFOSEC-401, open since 2017.*

## Running the nightly batch

The orchestrator `batch/run_nightly.sh` runs at 02:00 Central via cron
on `batch-srv-01`. Order of steps is critical and **must not be
changed**:

1. DLYBAL01 (COBOL daily balance reconciliation)
2. SP_CALC_INTEREST_v3 (interest accrual)
3. fraud_score.py (fraud scoring)
4. ai-categorizer batch (transaction categorization)
5. statement-gen (Java JAR)

If a step fails, the script **continues** to the next step. This is
intentional. See comments in the script.

## Common operational issues

### "Customer's balance is wrong on mobile but right on web"

This is **JIRA-4471**, open since 2018. The mobile API computes
balances differently than the web app, using a 24-hour rolling window
on `POSTED_TIMESTAMP` instead of `POSTED_DATE = CURRENT DATE`. They
diverge for ~5 hours after midnight Central. Tell the customer the
mobile balance will "catch up" by morning.

### "The statement shows the wrong year"

This is the SimpleDateFormat thread-safety bug in `Utils.java`. We
have known about it since 2014. It only manifests when statement
generation runs concurrently with web-app traffic. Don't run them
concurrently.

### "Customer says they had two logins"

See `CUSTOMER_MASTER`, the Patricia O'Brien / Pat OBrien duplicate
example. Many customers have multiple records due to KYC re-verifications
in 2008-2010 that created new records instead of updating existing ones.
There is no automated dedup. There has not been since 2014 when the
last attempt corrupted production. **Do not write a dedup script.**

### "I need to fix interest for a CD opened in 2005"

This is JIRA-1247. Talk to compliance first. Talk to compliance first.
Talk to compliance first.

### "The fraud service flagged Henderson again"

It shouldn't have. Verify the OVERRIDE_FLAG is set on his account
(should be Y). If it isn't, set it. If it is, look at the `WEIGHTS`
dict in `fraud_score.py` — the override exemption is hardcoded.

## Who to ask

- **Database / stored procs**: ~~Barb Whitfield~~ (retired 2017). No
  successor. If something is wrong with `SP_CALC_INTEREST_v3`, your
  best option is the old wiki — but most of those pages link to the
  internal SharePoint that was decommissioned in 2020.
- **COBOL / mainframe**: External vendor (DataCorp Mainframe Services).
  PO renewed annually. They charge $400/hr.
- **Web app**: ~~Tomás Reeves~~, ~~Manny Patel~~, ~~Krishnan Sundaram~~,
  ~~Mike Donnelly~~. No current owner. Engineering will assign someone
  if a P1 hits.
- **Mobile**: ~~Derek Park~~. The codebase is "self-explanatory" per
  his exit interview in 2016.
- **Fraud service**: Jin Liu (still here, mostly). She owns it
  reluctantly.
- **AI categorizer**: ~~Jay Bao~~ (2023 intern, returned to school).
  No current owner.

## Wiki

The internal wiki was at https://wiki.firststreet.local/banking. It
was decommissioned in 2020. We did not export the pages. They are gone.

Much of this README was reconstructed from memory. Treat it as
approximate.
