# 3. Strangler Fig Modernization Strategy

Date: 2026-04-30

## Status

Accepted

## Context

The FirstStreet banking platform is a 6-component monorepo spanning 22 years of technology:

- COBOL batch processing (2002)
- Java/Struts 1.x web application targeting Java 1.4 (2004)
- Spring MVC partial migration targeting Java 8 (2009)
- Node.js mobile API (2014)
- Python fraud scoring service (2019)
- Python/Flask AI categorizer (2023)

A full rewrite is too risky for a production banking system with active customers and regulatory obligations. The components are coupled through shared database access, hardcoded credentials, and overlapping business logic. Individual components cannot be replaced in isolation without understanding their integration points.

## Decision

Adopt the Strangler Fig pattern: wrap existing functionality and replace it incrementally.

- Modernize shared concerns first (credentials, security, observability).
- Each component is modernized or replaced independently on its own timeline.
- New functionality is built in modern components; legacy components are frozen to maintenance-only.
- Integration points are documented and tested before any component is replaced.
- The web-legacy (Struts) component is the primary strangler target, with web-spring absorbing its responsibilities over time.

## Consequences

- Components are modernized at different rates; the system will be heterogeneous for an extended period.
- Shared patterns (authentication, fraud detection, credential management) are centralized before component-level modernization begins.
- Each modernization step must preserve existing behavior for customers.
- The monorepo structure is retained during modernization to keep integration visible.
- Progress is tracked through ADRs and the implementation plan rather than a single "big bang" migration.
