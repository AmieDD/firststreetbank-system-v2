# 2. Credential Externalization

Date: 2026-04-30

## Status

Accepted

## Context

All credentials (database passwords, JWT secrets, API keys) have been hardcoded in source control since 2004. This includes:

- DB2 connection credentials in `BankConstants.java`, `applicationContext.xml`, `server.js`, `fraud_score.py`, and `app.py`
- A shared JWT signing secret in `server.js`
- An OpenAI API key in `app.py`

The git history contains every credential ever used in production. Multiple security tickets (INFOSEC-401, INFOSEC-2018-mobile-021) remain open. All services share a single `WEBAPP_RW` database user.

## Decision

Externalize all credentials to environment variables with fail-fast validation at startup.

- Each service reads credentials from environment variables.
- If a required credential is missing, the service refuses to start with a clear error message.
- Credential names follow the convention: `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `JWT_SECRET`, `OPENAI_API_KEY`.
- A `.env.example` file documents required variables without containing real values.

## Consequences

- All deployment environments (dev, staging, production) must have environment variables configured before services will start.
- The git history still contains historical credentials; a full secret rotation is required after externalization.
- Local development requires a `.env` file or equivalent (added to `.gitignore`).
- Each service can independently use different database credentials, enabling least-privilege access in the future.
- Credential rotation no longer requires a code change or deployment.
