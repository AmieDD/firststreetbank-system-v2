# FirstStreet Savings & Loan — Core Banking Platform

> **Internal documentation. Not for distribution.**

## Overview

This monorepo contains FirstStreet's core retail banking platform serving online banking, mobile banking, and back-office operations. The system has been in continuous production since 2002 and spans six distinct technology components.

## Components

| Component | Directory | Technology | Era | Runtime |
|-----------|-----------|-----------|-----|---------|
| Core Ledger | `core-cobol/` | COBOL/DB2 | 2002 | IBM Mainframe |
| Online Banking | `web-legacy/` | Java 1.4, Struts 1.x, JSP | 2004 | Tomcat (WAR) |
| Spring Controllers | `web-spring/` | Java 8, Spring MVC | 2009 | Tomcat (WAR) |
| Mobile API | `mobile-api/` | Node.js, Express | 2014 | pm2 |
| Fraud Service | `fraud-service/` | Python 3.6 | 2019 | tmux session |
| AI Categorizer | `ai-categorizer/` | Python 3.11, Flask, OpenAI | 2023 | tmux session |

### Supporting directories

| Directory | Purpose |
|-----------|---------|
| `db/` | Schema definitions, stored procedures, seed data |
| `batch/` | Nightly orchestration shell script |
| `docs/` | Documentation and ADRs |

## Architecture

```
┌─────────────┐     ┌─────────────┐     ┌───────────────────┐
│  Browser    │     │  iOS/Android │     │  Branch Staff     │
└──────┬──────┘     └──────┬──────┘     └────────┬──────────┘
       │ HTTPS             │ HTTPS               │ HTTPS
       ▼                   ▼                     ▼
┌──────────────┐   ┌──────────────┐     ┌──────────────────┐
│ web-legacy   │   │ mobile-api   │     │ web-legacy       │
│ (Struts 1.x) │   │ (Express)    │     │ /admin/ console  │
└──────┬───────┘   └──────┬───────┘     └────────┬─────────┘
       │                   │                      │
       ▼                   ▼                      ▼
┌──────────────┐   ┌──────────────────────────────────────┐
│ web-spring   │   │                                      │
│ (Spring MVC) │──▶│     DB2 Primary Database              │
└──────────────┘   │     (corebank-prd-01)                │
                   └──────────────┬───────────────────────┘
                                  │ replication (15-min delay)
                                  ▼
                   ┌──────────────────────────────────────┐
                   │     DB2 Read Replica                  │
                   │     (corebank-rep-01)                │
                   └──────┬──────────────┬───────────────┘
                          │              │
                          ▼              ▼
                   ┌────────────┐ ┌──────────────┐
                   │fraud-service│ │ai-categorizer│
                   │ (Python)   │ │ (Flask)      │
                   └────────────┘ └──────────────┘

┌─────────────────────────────────────────────────────────┐
│  Nightly Batch (cron, 02:00 Central)                    │
│  1. DLYBAL01 (COBOL) → 2. SP_CALC_INTEREST_v3 (DB2)   │
│  3. fraud_score.py → 4. ai-categorizer → 5. stmt-gen   │
└─────────────────────────────────────────────────────────┘
```

## Database

- **Primary:** `corebank-prd-01.firststreet.local` (DB2 LUW 11.5)
- **Read Replica:** `corebank-rep-01.firststreet.local` (15-minute replication delay)
- **Access:** All services currently share the `WEBAPP_RW` database user (credential externalization in progress per ADR-0002)

## Prerequisites

### web-legacy

- Java 1.4 SDK (will not compile on Java 8+)
- Apache Ant 1.6
- DB2 client libraries

### web-spring

- Java 8 SDK
- Maven 2.2.1
- DB2 client libraries

### mobile-api

- Node.js 18 (production runs Node 8; upgrade tracked)
- npm

### fraud-service

- Python 3.6+
- pip
- DB2 client libraries

### ai-categorizer

- Python 3.11
- pip
- OpenAI API key

### batch

- bash
- DB2 command-line client
- Access to mainframe JCL submit

## Build and run

```bash
# web-legacy (produces WAR)
cd web-legacy && ant deploy

# web-spring (produces WAR)
cd web-spring && mvn package

# mobile-api
cd mobile-api && npm install

# fraud-service
cd fraud-service && pip install -r requirements.txt

# ai-categorizer
cd ai-categorizer && pip install -r requirements.txt
```

## Deployment model

| Component | Method | Host |
|-----------|--------|------|
| web-legacy | WAR deploy to Tomcat | app-srv-01 |
| web-spring | WAR deploy to Tomcat | app-srv-01 |
| mobile-api | `pm2 restart mobile-api` | prod-mob-01 |
| fraud-service | tmux session restart | batch-srv-01 |
| ai-categorizer | tmux session restart | batch-srv-01:5001 |
| batch | cron (02:00 Central) | batch-srv-01 |
| core-cobol | FTP to mainframe, JCL submit | mainframe |

## Known issues

- **JIRA-4471:** Mobile API computes balances differently than web app (24-hour rolling window vs. POSTED_DATE). Diverges for ~5 hours after midnight Central.
- **SimpleDateFormat thread-safety:** `Utils.java` uses a shared SimpleDateFormat instance causing sporadic wrong-year displays on statements under concurrent load.
- **240GB log file:** mobile-api has no log rotation. Production log at `/var/log/firststreet/mobile-api.log` grows unbounded.
- **Connection leaking:** mobile-api can exhaust the 100-connection cap on `WEBAPP_RW`.

## Modernization roadmap

See `docs/adr/0003-strangler-fig-modernization.md` for the overall strategy. Current priorities:

1. Credential externalization (ADR-0002) — in progress
2. Security hardening (SQL injection, XSS, IDOR fixes)
3. Observability and CI pipeline
4. Component-by-component strangler fig replacement
