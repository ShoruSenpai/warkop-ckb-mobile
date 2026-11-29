# Session Manager Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Riverpod session manager that validates stored credentials through an interface, accepts identity only from a successful server validation, and never clears offline data on logout or expiry.

**Architecture:** `SessionManager` is an `AsyncNotifier` exposing explicit session statuses. It reads the access token using `SecureStorageService`, calls `SessionRepository.validateCurrentSession()` without passing the token, and only creates an authenticated state from a repository result carrying a server user ID. The production repository reports validation unavailable until Laravel provides a contract; tests override it with a fake. The root app watches the provider to start initialization without gating existing navigation.

**Tech Stack:** Flutter, Riverpod 3, `flutter_secure_storage` through `SecureStorageService`, `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-27-session-manager-design.md`

## Global Constraints

- Startup token presence is not proof of a valid session; validation must return a non-empty server user ID before `authenticated`.
- Session statuses are `initializing`, `unauthenticated`, `pending_validation`, `authenticated`, `expired`, and `error`.
- Do not add a production fake endpoint, Laravel request, automatic retry, local expiry clock, or Employee seven-day policy.
- Logout and expiry delete only `SecureStorageKeys.accessToken`; they do not clear outbox, history, or attachment records/files.
- Keep local data scoped by server `owner_user_id`; never merge account data.
- Do not apply Employee session policy to Owner, Admin, or Cashier.
- Do not log or place tokens, URLs, headers, payloads, or raw server details in session state.
- Use the current shared checkout; existing STEP 1–5 project files are untracked and not present in a worktree made from HEAD.

## Review Focus

- Missing or blank stored token: transition to unauthenticated without repository validation.
- Storage/repository unavailable or throwing: transition to error and never authenticate from token presence.
- Validation result with an empty server ID: transition to error without exposing an authenticated state.
- Logout while validation is pending: late success must not restore the old account.
- Logout and expiry: preserve unrelated secure values and existing outbox/attachment data.

---

### Task 1: Session State and Validation Contract

**Files:**
- Create: `lib/core/session/session_state.dart`
- Create: `lib/core/session/session_repository.dart`
- Test: `test/core/session/session_contract_test.dart`

**Interfaces:**
- Produces: `SessionStatus`, `SessionState(status, {serverUserId})`, `SessionValidationResult.validated(serverUserId)` / `.expired()`, `SessionRepository.validateCurrentSession()`, and `SessionValidationUnavailableException`.
- `SessionState.serverUserId` is populated only for `authenticated`; no token value is part of the state.

- [x] **Step 1: Write failing contract tests** for the required statuses, authenticated server identity, and expired versus validated repository results.
- [x] **Step 2: Run `flutter test test/core/session/session_contract_test.dart --concurrency=1`.** Expected: FAIL because the session contract is not implemented.
- [x] **Step 3: Implement the state and repository result types** in the two production files.
- [x] **Step 4: Re-run the focused test.** Expected: all contract tests pass.

### Task 2: Session Manager, Storage Rules, and Race Safety

**Files:**
- Create: `lib/core/session/session_manager.dart`
- Modify: `lib/core/session/README.md`
- Test: `test/core/session/session_manager_test.dart`
- Reuse: `lib/core/storage/secure/secure_storage_provider.dart`, `lib/core/storage/secure/secure_storage_keys.dart`

**Interfaces:**
- Consumes Task 1's `SessionState`, `SessionRepository.validateCurrentSession()`, and validation result types.
- Produces: `sessionRepositoryProvider`, `sessionManagerProvider` (`AsyncNotifierProvider<SessionManager, SessionState>`), `SessionManager.build()`, and `SessionManager.logout()`.
- Production repository implementation is unavailable and throws `SessionValidationUnavailableException`; it performs no network request.

- [x] **Step 1: Write failing behavior tests** for no/blank token, observable pending validation, valid server ID, expired token cleanup, unavailable/error retention, selective logout, empty server ID, and logout racing a pending validation.
- [x] **Step 2: Run `flutter test test/core/session/session_manager_test.dart --concurrency=1`.** Expected: FAIL because the manager and providers are not implemented.
- [x] **Step 3: Implement the AsyncNotifier and unavailable production repository.** Set `pending_validation` before awaiting validation; use an operation generation guard so logout invalidates late results. Delete only the access-token key on expiry/logout; map failures to `error` without logging their details.
- [x] **Step 4: Re-run the focused session tests.** Expected: every transition and side effect matches the assertions; unrelated secure values remain.
- [x] **Step 5: Add a persistence regression test** that seeds local outbox and attachment metadata/file data, performs logout and expiry, and confirms those records/files remain and stay owner-scoped.
- [x] **Step 6: Re-run the focused test file.** Expected: all session and local-data-preservation tests pass.

### Task 3: Start Session Initialization from the Root App

**Files:**
- Modify: `lib/app/app.dart`
- Test: `test/core/session/session_startup_test.dart`

**Interfaces:**
- Consumes Task 2's `sessionManagerProvider`; existing app routing and preview remain unchanged.

- [x] **Step 1: Write a failing app-startup test** that overrides secure storage and repository, pumps `WarkopCakKeboApp`, and verifies the repository is asked to validate a stored token.
- [x] **Step 2: Run `flutter test test/core/session/session_startup_test.dart --concurrency=1`.** Expected: FAIL because the root app does not yet observe the session provider.
- [x] **Step 3: Watch the session provider from `WarkopCakKeboApp.build`.** Do not gate routes or change the preview UI.
- [x] **Step 4: Re-run the startup test.** Expected: validation starts exactly once and the current route remains available.

### Task 4: STEP 6 Documentation and Full Verification

**Files:**
- Modify: `.project-manager/PROJECT_STATUS.md`
- Modify: `.project-manager/ROADMAP.md`
- Modify: `.project-manager/CORE_ARCHITECTURE.md`
- Modify: `lib/core/session/README.md`
- Create: `.project-manager/STEP6_HANDOFF.md`

- [x] **Step 1: Record the implemented boundaries, tests, and backend limitation**; state explicitly that no endpoint was called and no seven-day local policy was implemented.
- [x] **Step 2: Run formatting:** `dart format --output=none --set-exit-if-changed lib test integration_test`. Expected: exit 0 and no changed files.
- [x] **Step 3: Run analysis:** `flutter analyze`. Expected: `No issues found!`.
- [x] **Step 4: Run the focused and full tests:** `flutter test test/core/session --concurrency=1`, then `flutter test --concurrency=1`. Expected: both exit 0.
- [x] **Step 5: Review the final diff and status documents.** Expected: STEP 6 is marked complete at its checkpoint, STEP 7 is not started, and the STEP 4 attachment test remains marked unverified.

## Completion Boundary

After STEP 6 verification and documentation, stop at the checkpoint. Do not begin STEP 7 or connect Laravel without a later developer instruction and backend contract.
