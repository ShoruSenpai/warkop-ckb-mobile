# STEP 6 — Session Manager Design

## Intent

Add a Riverpod session foundation that treats a stored access token as unverified until a repository confirms it. This supports future authentication flows without inventing a Laravel endpoint or local expiry policy.

## Goals

- Represent `initializing`, `unauthenticated`, `pending_validation`, `authenticated`, `expired`, and `error` explicitly.
- Read and remove the access token through `SecureStorageService`.
- Authenticate only after validation returns a non-empty server user ID.
- Keep session validation behind an interface. Until a backend contract is approved, production validation reports unavailable; tests use an in-memory fake repository.
- Make logout and expiry remove only the access-token key. Do not couple the manager to SQLite or attachment storage.
- Preserve owner scoping by server user ID and prevent an in-flight validation from restoring a session after logout.

## Non-goals and anti-goals

- No Laravel request, mock production endpoint, login flow, refresh token, automatic retry, or credential logging.
- No local token-age or Employee seven-day inactivity calculation.
- No Owner, Admin, Cashier, or Employee-specific policy.
- No clearing, migrating, or merging outbox rows, history, or attachment files on logout or expiry.

## Approaches considered

1. **Riverpod controller with a repository boundary (chosen).** The controller owns state transitions and secure token access. A production unavailable repository reports that validation is not configured; tests inject a fake repository. This keeps the app honest until Laravel provides a contract.
2. **Validate token presence or decode expiry locally.** Rejected because token existence is not proof of a valid session and session lifetime is server-owned.
3. **Call a guessed Laravel route or use a fake endpoint in production.** Rejected because no generic session-validation contract exists and backend changes were explicitly excluded.

## State and transitions

- Startup begins at `initializing`.
- No stored token transitions to `unauthenticated`.
- A stored token transitions to `pending_validation` before repository validation starts.
- A valid repository result with a server user ID transitions to `authenticated` and exposes that ID for owner-scoped data access.
- A server-expired result removes only the access-token key and transitions to `expired`.
- An unavailable validator or other validation/storage failure transitions to `error`; an unvalidated token is not exposed as authenticated.
- Explicit logout invalidates pending validation, deletes only the access-token key, and transitions to `unauthenticated`.

## Interfaces and boundaries

- Provide a Riverpod `AsyncNotifier<SessionState>` (or equivalent Riverpod 3 notifier if its API requires it) with explicit `SessionStatus` values.
- Observe the session provider from the root app so initialization runs at startup; do not add auth routing or gate the foundation preview in this step.
- Define `SessionRepository.validateCurrentSession()` without a token argument. A future implementation can use `ApiClient`'s private secure-token callback; the production provider in this step performs no network request and reports validation unavailable.
- Model repository outcomes as validated with server user ID or expired. Treat malformed IDs and thrown errors as `error` without including token or response text in state/logs.
- Keep `SessionState` free of access-token values. Use an operation generation guard so logout wins over late validation results.
- Keep the manager independent of local database and attachment providers. Existing DAOs remain scoped by `owner_user_id`.

## Verification

Use test-first unit tests with fake secure storage and fake session repository. Cover no-token startup, observable pending validation for a stored token, valid server ID, expired token removal, validator unavailable/error, logout during a pending validation, logout deleting only the token key, and account identity being taken from the server result. Also verify the existing outbox/attachment data is unchanged by logout/expiry. No production endpoint is called.
