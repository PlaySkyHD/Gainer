---
name: tdd
description: Test-driven development. Use when the user wants to build features or fix bugs test-first, mentions "red-green-refactor", or wants integration tests.
metadata:
  layer: "2"
  direct_skills: ["codebase-design", "gainer-review"]
  direct_scripts: []
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Test-Driven Development

TDD is the red → green loop. This skill is the reference that makes that loop produce tests worth keeping: what a good test is, where tests go, the anti-patterns, and the rules of the loop. Every section applies on every cycle — consult them before and during the loop, not after.

When exploring the codebase, read `CONTEXT.md` (if it exists) so test names and interface vocabulary match the project's domain language, and respect ADRs in the area you're touching.

## What a good test is

Tests verify behavior through public interfaces, not implementation details. Code can change entirely; tests shouldn't. A good test reads like a specification — "user can checkout with valid cart" tells you exactly what capability exists — and survives refactors because it doesn't care about internal structure.

See [tests.md](tests.md) for examples and [mocking.md](mocking.md) for mocking guidelines.

## Seams — where tests go

A **seam** is the public boundary you test at: the interface where you observe behavior without reaching inside. Tests live at seams, never against internals.

Derive seams from the refined acceptance criteria, public interfaces, existing tests and agreed scope. Record the chosen observable boundary and why it exercises the requested behaviour. Existing authorization and a complete refinement do not require another confirmation before ordinary tests.

Honor the inherited mode (default hybrid). In hybrid, ask only when selecting a seam reveals an unresolved material product/scope decision. In agentic, return blocked-needs-refinement with the concrete decision and evidence; do not ask interactively or guess. Technical test placement and routine fixture choices are implementation decisions. If the user explicitly requires prior agreement on particular seams, preserve that constraint in both modes.

When the interface itself needs design, use [codebase-design](../codebase-design/SKILL.md) as the declared L1 design capability. Stay within the agreed behaviour; do not turn a test task into an unrelated redesign.

## Anti-patterns

- **Implementation-coupled** — mocks internal collaborators, tests private methods, or verifies through a side channel (querying the database instead of using the interface). The tell: the test breaks when you refactor but behavior hasn't changed.
- **Tautological** — the assertion recomputes the expected value the way the code does (`expect(add(a, b)).toBe(a + b)`, a snapshot derived by hand the same way, a constant asserted equal to itself), so it passes by construction and can never disagree with the code. Expected values must come from an independent source of truth — a known-good literal, a worked example, the spec.
- **Horizontal slicing** — writing all tests first, then all implementation. Bulk tests verify _imagined_ behavior: you test the _shape_ of things rather than user-facing behavior, the tests go insensitive to real changes, and you commit to test structure before understanding the implementation. Work in **vertical slices** instead — one test → one implementation → repeat, each test a **tracer bullet** that responds to what the last cycle taught you.

## Rules of the loop

- **Red before green.** Write the failing test first, then only enough code to pass it. Don't anticipate future tests or add speculative features.
- **One slice at a time.** One seam, one test, one minimal implementation per cycle.
- **Refactor with green tests.** After a working slice, improve only what the observed change requires, preserving behaviour and rerunning affected tests. Do not mix independent refactoring into the task. Use [gainer-review](../gainer-review/SKILL.md) for a requested final code review; no unavailable generic code-review skill is required.

Report the failing regression evidence, passing checks, boundaries covered and remaining limitations to the caller. The whole TDD task is one domain completion for the [retro contract](../domain-completion.md), not a new retro after every red/green iteration.
