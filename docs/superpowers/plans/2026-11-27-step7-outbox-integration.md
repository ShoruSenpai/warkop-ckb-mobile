# STEP 7 Outbox Integration Plan

> **For agentic workers:** Execute each task in order using TDD. Do not begin another Tahap 2 step.

**Goal:** Add a safe, foreground-only outbox delivery foundation integrated with Dio, local history, connectivity, Session Manager, and Riverpod.

**Architecture:** A coordinator persists first, then scopes a one-at-a-time delivery pass to the authenticated server user ID and online interface indicator. A configured `DioOutboxTransport` maps an explicit contract to `ApiClient`; the production provider is unconfigured and sends nothing until Laravel contract approval. Valid receipts update owner-scoped history and outbox state. App resume, authenticated state, and restored connectivity trigger at most one in-flight pass.

**Spec:** `docs/superpowers/specs/2026-11-27-step7-outbox-integration-design.md`

## Global Constraints

- No Laravel edits or requests; no assumed endpoint, payload, response, or idempotency guarantee.
- No automatic retry loops, background jobs, retention cleanup, or session policy based on local time.
- Persist before send; keep pending on transient failure; 401 stops the batch and expires only Account Session; 403/422 become needs-review.
- Only a valid server receipt may update history and mark synced.
- Owner scope always comes from an authenticated server user ID; never send another owner's data.
- Preserve stable idempotency keys and pending history rows.
- Do not log URLs, headers, token, payload, raw response, or raw errors.
- Existing developer changes and untracked work stay intact; no Git cleanup, stash, branch change, or commit.
- Keep STEP 4 Android attachment test marked unverified.

## Tasks

### Task 1 — Define delivery contract and test transport

- Add result types and `OutboxTransport` interface.
- Add Dio transport requiring an explicit relative-path/request/receipt contract; reject invalid receipts and avoid exposing request details in logs.
- Add focused fake-adapter tests for serialized payload, stable idempotency header, success receipt, HTTP error mapping, and absent production configuration.

### Task 2 — Implement owner-scoped delivery coordinator

- Add tests first for persist-before-send, no-interface pending, owner isolation, transient pending, 401 halt, 403/422 review, success history plus synced, malformed receipt, stable retry key, and duplicate call lock.
- Implement `enqueueAndSync` and one-pass processing on the existing outbox/history repositories.
- Add any minimal atomic repository operation required so successful history and outbox state cannot disagree after a local write failure.
- Keep network/server exception messages sanitized.

### Task 3 — Connect Account Session and foreground triggers

- Add a Session Manager operation to expire the currently authenticated session on 401; delete only access token.
- Add Riverpod providers for coordinator and unconfigured production transport.
- Wire active-app triggers for session authenticated, connectivity restored, and app resume. Do not run while app is inactive or session unauthenticated.
- Add tests for session expiry/outbox preservation and lifecycle/provider trigger behavior where practical.

### Task 4 — Documentation and verification

- Update core architecture, local database, network connectivity, status, roadmap, and module README; add `.project-manager/STEP7_HANDOFF.md`.
- Record exact tests, limitations, no-Laravel-request boundary, outstanding Laravel contract/idempotency and employee-session policy needs, and STEP 4 attachment-test status.
- Run `dart format --output=none --set-exit-if-changed lib test integration_test`, `flutter analyze`, `flutter test --concurrency=1`, and `flutter build apk --debug`.
- Review diffs and confirm no backend files or secrets were touched.

## Completion Boundary

Stop after STEP 7 results are documented. Do not start another phase or claim the backend-dependent employee seven-day session policy is complete.
