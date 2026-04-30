# FirstStreet Savings & Loan - Core Banking Platform

> **Internal documentation - Not for distribution**
> Last updated: 2026-04-30
> Owner: Unassigned (engineering assigns on P1 escalation)

## Overview

This repository contains FirstStreet's core retail banking platform serving online banking (web), mobile banking (iOS/Android), back-office tooling, and batch processing for approximately 50,000+ customer accounts.

The platform consists of **five** production components:

| Component | Technology | Created | Status |
|-----------|-----------|---------|--------|
| Core Ledger (DLYBAL01) | COBOL/DB2 on IBM z/Series | 1998 | Active - vendor maintained |
| Online Banking Web App | Java/Struts 1 + partial Spring 2.5 | 2004 | Active - no owner |
| Mobile API | Node.js/Express | 2014 | Active - no owner |
| Fraud Detection Service | Python 3.6 | 2019 | Active - owned by Jin Liu |
| AI Transaction Categorizer | Python/Flask + OpenAI | 2023 | Active - no owner |

## Repository Layout

```
firststreetbank-system-v2/
├── core-cobol/          COBOL mainframe source (DLYBAL01 nightly reconciliation)
├── web-legacy/          2004 Struts/JSP web application (Java 1.4 target)
├── web-spring/          2009 Spring 2.5 controllers (partial migration, 12 of ~39 actions)
├── mobile-api/          2014 Node.js REST API for iOS/Android apps
├── fraud-service/       2019 Python nightly batch fraud scoring
├── ai-categorizer/      2023 Flask service for GPT-based transaction categorization
├── db/                  Database schema, stored procedures, seed data
│   ├── schema/          Table definitions (approximate - does not match prod exactly)
│   ├── procs/           Stored procedures (SP_CALC_INTEREST_v3, SP_ASSESS_OVERDRAFT_FEES)
│   └── seed/            Test/QA seed data
├── batch/               Nightly batch orchestrator (run_nightly.sh)
├── docs/                Documentation (this directory)
└── .copilot-tracking/   AI-generated tracking artifacts (not documentation)
```

## Architecture

### Component Topology

```
┌──────────────┐    ┌──────────────┐    ┌──────────────────────────────────┐
│  Customer    │    │  Customer    │    │  Branch Staff                    │
│  (Browser)   │    │  (iOS/Andr)  │    │  (Admin Console, internal)       │
└──────┬───────┘    └──────┬───────┘    └──────┬───────────────────────────┘
       │ HTTPS             │ HTTPS             │ HTTP (no TLS on failover LB)
       │                   │                   │
┌──────▼───────┐    ┌──────▼───────┐    ┌──────▼───────┐
│  Web App     │    │  Mobile API  │    │  Admin        │
│  (Struts+    │    │  (Node.js    │    │  Servlet      │
│   Spring)    │    │   Express)   │    │  (no auth     │
│  Tomcat 5.5  │    │  Node 8/14   │    │   in code)    │
└──────┬───────┘    └──────┬───────┘    └──────┬────────┘
       │                   │                   │
       │         All use WEBAPP_RW             │
       └───────────────────┼───────────────────┘
                           │
                    ┌──────▼───────┐
                    │  DB2 LUW     │
                    │  (Primary)   │
                    │  corebank-   │
                    │  prd-01      │
                    └──────┬───────┘
                           │ 15-min replication
                    ┌──────▼───────┐
                    │  DB2 LUW     │
                    │  (Replica)   │
                    │  corebank-   │
                    │  rep-01      │
                    └──────┬───────┘
                           │ (reads only)
          ┌────────────────┼────────────────┐
          │                │                │
   ┌──────▼──────┐  ┌─────▼──────┐  ┌──────▼──────┐
   │ Fraud Svc   │  │ AI Categ.  │  │ COBOL       │
   │ (Python)    │  │ (Flask)    │  │ (DLYBAL01)  │
   │ batch/night │  │ always-on  │  │ batch/night │
   └─────────────┘  └─────┬──────┘  └─────────────┘
                           │
                    ┌──────▼──────┐
                    │  OpenAI API │
                    │  (external) │
                    └─────────────┘
```

### Data Flow - Nightly Batch (02:00 Central)

```
Step 1: DLYBAL01 (COBOL)     → Reconciles ledger balances, writes BAL-EXCEPT report
Step 2: SP_CALC_INTEREST_v3   → Accrues daily interest on SV/MM/CD/IR accounts
Step 3: fraud_score.py        → Scores recent transactions, flags for review
Step 4: AI categorizer        → Categorizes uncategorized transactions via GPT
Step 5: statement-gen         → Generates monthly/quarterly statements
```

Each step runs sequentially. Failures do NOT stop subsequent steps (intentional design).

## Building and Running

### Prerequisites

| Component | Required Runtime | Notes |
|-----------|-----------------|-------|
| web-legacy | Java 1.4 target, built on JDK 8 | JDK 9+ cannot target 1.4 |
| web-legacy | Apache Ant 1.6+ | |
| web-spring | Java 8 | Maven 2.2.1 |
| mobile-api | Node.js 8 (prod) | package.json says >=0.12 |
| fraud-service | Python 3.6 | System python, no virtualenv |
| ai-categorizer | Python 3.x + Flask | Runs in tmux session |

### Build Commands

```bash
# Web legacy (requires signed keystore from build-srv-01)
cd web-legacy && ant war

# Web Spring module
cd web-spring && mvn package

# Mobile API
cd mobile-api && npm install

# Fraud service
cd fraud-service && pip install -r requirements.txt
```

> **Production deploy note:** The `ant deploy` target requires a code-signing keystore that exists only on `build-srv-01`. Production currently runs a WAR last built in 2022 (v2.4.7), located at `\\fileshare\releases\firststreet-web-2.4.7-LAST_GOOD.war`.

### No CI/CD Pipeline

There is no continuous integration or deployment pipeline. Builds are manual. Deployments are manual file copies.

## Configuration

All configuration is hardcoded in source files:

| Config Item | Location | Notes |
|-------------|----------|-------|
| DB credentials | `BankConstants.java`, `applicationContext.xml`, `server.js`, `fraud_score.py`, `app.py` | All use same user: `WEBAPP_RW` |
| JWT secret | `mobile-api/server.js` | Static string, tokens never expire |
| OpenAI API key | `ai-categorizer/app.py` | In source control |
| Fraud bridge API key | `applicationContext.xml` | Labeled "dev-key-not-real" but is prod |

Environment-variable-based configuration has been on the roadmap since 2017.

## Database

- **Primary:** `corebank-prd-01.firststreet.local` (DB2 LUW 11.5)
- **Replica:** `corebank-rep-01.firststreet.local` (15-minute replication delay)
- **Credentials:** `WEBAPP_RW` / see `BankConstants.java` (shared across all services)
- **DBA:** Vacant since 2017

See [database-schema.md](database-schema.md) for table documentation.

## Known Long-Standing Issues

| ID | Summary | Open Since | Impact |
|----|---------|-----------|--------|
| JIRA-4471 | Mobile and web compute balances differently | 2018 | Customers see stale balance on mobile for ~5 hours after midnight |
| JIRA-1247 | Interest rate ambiguity for accounts opened in 2005 | 2009 | ~80 accounts may receive incorrect interest |
| JIRA-2014 | SimpleDateFormat thread-safety bug | 2014 | ~200 spurious sub-cent exceptions per week |
| INFOSEC-401 | DB credentials in source code | 2017 | All services share one DB user |
| INFOSEC-201 | Admin console reachable from internet on LB failover | 2017 | Exposes customer data, arbitrary SQL |

## Contacts

| Area | Contact | Status |
|------|---------|--------|
| Mainframe (COBOL/JCL) | DataCorp Mainframe Services | External vendor, $400/hr |
| Database (DB2) | Vacant | #help-database on Slack |
| Web app (Struts/Spring) | Vacant | Engineering assigns on P1 |
| Mobile API (Node.js) | Vacant | Engineering assigns on P1 |
| Fraud service (Python) | Jin Liu | Slack DM |
| AI categorizer (Flask) | Vacant | No owner since Aug 2023 |
| Compliance | Patricia Yoon | Always available |
| Network/LB | Network team | ServiceNow ticket |

## Related Documentation

- [Architecture details](architecture.md)
- [Component reference](component-reference.md)
- [Database schema](database-schema.md)
- [Operations runbook](runbook.md)
- [Security concerns](security-concerns.md)
- [Changelog](../CHANGELOG.md)
