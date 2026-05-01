# 1. Record Architecture Decisions

Date: 2026-04-30

## Status

Accepted

## Context

FirstStreet's core banking platform spans 22 years of accumulated technology decisions. No formal record exists of why certain architectural choices were made. New team members (and the remaining team) cannot determine whether a pattern is intentional, accidental, or a temporary workaround that became permanent. This makes change risky and slows onboarding.

We need a lightweight method to capture significant architectural decisions alongside the code they affect.

## Decision

We will use Architecture Decision Records (ADRs), as described by Michael Nygard in his article "Documenting Architecture Decisions."

- ADRs are stored in `docs/adr/` and numbered sequentially.
- Each ADR is a short markdown file with Status, Context, Decision, and Consequences sections.
- A decision is "architecturally significant" if it affects structure, non-functional characteristics, dependencies, interfaces, or construction techniques.
- ADRs are immutable once accepted. If a decision is reversed, a new ADR supersedes it.

## Consequences

- Developers can read the history of decisions and understand rationale.
- The `docs/adr/` folder grows over time but remains browsable.
- New decisions require a brief write-up before implementation.
- Existing undocumented decisions may be retroactively captured as new ADRs when revisited.
