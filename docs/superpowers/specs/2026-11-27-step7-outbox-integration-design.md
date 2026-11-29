# STEP 7 Outbox Integration Design

## Goal

Connect the existing connectivity, Dio, SQLite outbox, local history, and Account Session foundations for a single foreground delivery pass. Persist each activity before trying to send it, keep owner isolation, and make delivery outcomes explicit.

## Decisions

- The authenticated server user ID is the sole owner scope. Do not process rows for another account.
- Enqueue to SQLite before checking connectivity or invoking transport.
- A connectivity interface only allows an attempt; Dio's result decides whether communication succeeded.
- A delivery transport returns an explicit receipt containing a server ID, resource type, and canonical history payload. Only a valid receipt can be written to history and mark the outbox row synced.
- The Dio transport requires an explicit HTTP contract (relative path and receipt decoder). The app's production provider uses an unconfigured transport until an event endpoint and payload contract are audited and approved. No Laravel request is made in STEP 7.
- Keep idempotency key unchanged across attempts. Send only the event data and idempotency key; owner ID remains local scope and is not caller-selectable in transport headers.
- Process one row at a time and perform one pass per trigger. Do not implement automatic retry loops, backoff, background workers, or cleanup.
- Network, timeout, cancellation, storage, parsing, and server errors keep the row pending. HTTP 401 returns the row to pending, stops the pass, and expires the current account session (deleting only its access token). HTTP 403 and 422 move the row to needs-review and retain a sanitized error code.
- Foreground triggers are app resume, authenticated session becoming available, and connectivity becoming available while the app is active. A per-coordinator lock prevents overlapping passes.
- Successful history persistence uses the existing owner-scoped cache and leaves pending history rows untouched. Do not infer server response shape; it is supplied by the explicit transport contract.

## Non-goals

No Laravel edits or endpoint calls, login/refresh flow, role policy, seven-day local session clock, automatic retry policy, WorkManager, attachment upload, history refresh endpoint, or retention cleanup.

## Verification

Use SQLite FFI, in-memory fake transport, and Dio's fake adapter. Cover enqueue-before-send, offline, transient errors, explicit success receipt, 401 halt/session expiry, 403/422 review, owner isolation, stable idempotency, history cache behavior, cancellation, and non-overlapping triggers. Then run formatter, analyzer, complete Flutter test suite, and debug APK build.
