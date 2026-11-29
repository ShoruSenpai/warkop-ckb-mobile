# Employee Read Pages Implementation Plan

> **For agentic workers:** Implement inline with test-first changes. Do not commit.

**Goal:** Replace Employee Home and Profile placeholders with read-only screens backed by the account-scoped GET cache.

**Architecture:** Presentation providers call `EmployeeReadRepository` with the server user ID from `SessionManager`. Home and Profile render the audited Laravel payload shape, distinguish cached results with their timestamp, and never call write endpoints. Existing navigation, session guard, design system, and responsive shell remain in place.

**Tech Stack:** Flutter, Riverpod, GoRouter, existing Dio/SQLite cache, Flutter Material and Font Awesome.

**Spec:** `.project-manager/EMPLOYEE_READ_CACHE.md`, `.project-manager/API_READINESS_REPORT.md`, and this conversation's Employee GET-only offline policy.

## Global Constraints

- Cache only successful Employee GET responses; never cache or queue POST or other write methods.
- Keep cache ownership tied to authenticated Laravel `users.id`; never bypass session validation.
- Use the audited profile payload (`employee` and `account`) and Employee resource fields; do not infer role from position.
- Do not change Laravel, environment configuration, auth/session policy, or Cashier behavior.
- Preserve the Employee navigation registry and responsive shell.
- Do not log credentials, tokens, or API payloads; do not commit or push.

## Review Focus

- Session has no authenticated user ID: render a safe unavailable state and make no request.
- GET fallback data: visibly identify cached data and show its saved time.
- 401/403 or server error: show a safe error state, never stale cached data.
- Partial/malformed resource fields: avoid crashes and present a clear empty value.
- Narrow viewport: preserve scrolling and avoid horizontal overflow.

---

### Task 1: Employee Read Providers and Profile Mapping

**Files:**
- Create: `lib/features/employee/presentation/employee_read_providers.dart`
- Create: `lib/features/employee/profile/data/employee_profile_view_data.dart`
- Test: `test/features/employee/employee_read_providers_test.dart`
- Test: `test/features/employee/employee_profile_view_data_test.dart`

**Interfaces:**
- Consumes: `SessionManager`, `EmployeeReadRepository`, `EmployeeReadResult<T>`.
- Produces: authenticated owner ID provider and auto-dispose family GET providers for profile, today's schedules, and today's attendance; a safe typed profile view mapper.

- [x] Write tests for account scoping, authenticated session ID, missing fields, and nested employee/account mapping; verify RED.
- [x] Implement minimal providers and mapper; verify GREEN.

### Task 2: Home/Profile Screens and Cache Notice

**Files:**
- Create: `lib/features/employee/presentation/employee_cached_data_notice.dart`
- Create: `lib/features/employee/home/presentation/employee_home_page.dart`
- Create: `lib/features/employee/profile/presentation/employee_profile_page.dart`
- Modify: `lib/app/navigation/navigation_registry.dart`
- Test: `test/features/employee/employee_read_pages_test.dart`

**Interfaces:**
- Consumes: Task 1 providers and profile view model; existing `AppErrorView`, spacing/theme tokens, Font Awesome icons.
- Produces: responsive read-only Home with schedule/attendance summaries, Profile with employee and account identity, independent cached-data labels, retry behavior.

- [x] Write widget tests for online data, cache timestamp/source, loading/error/empty states, and no-request behavior without authenticated owner; verify RED.
- [x] Implement screens and registry wiring; verify GREEN and no write call paths.

### Task 3: Documentation and Verification

**Files:**
- Modify: `lib/features/employee/home/README.md`
- Modify: `lib/features/employee/profile/README.md`
- Modify: `.project-manager/EMPLOYEE_READ_CACHE.md`
- Modify: `.project-manager/PROJECT_STATUS.md`

- [x] Record read-only screen behavior and session boundary.
- [x] Run focused tests, full test suite, format, analyze, and diff check; record exact results.
- [x] Self-review the changed files. No API request or Android device test is required for this fake-repository UI slice; no commit or push was made.

## Execution record

- RED confirmed missing profile mapper, read providers, and Employee pages before their implementations existed.
- GREEN: profile mapper/provider/widget and existing workspace integration tests pass.
- Riverpod 3 represents some FutureProvider failures as loading-with-error while its default retry is scheduled. The read providers now disable automatic retry (`retry: (_, _) => null`); UI prefers a retained value, otherwise renders a safe error. A widget test verifies manual retry.
- Focused Employee, widget, and startup tests pass. Full suite: 196 passed. `flutter analyze`: clean. Format check: 144 files, 0 changed. `git diff --check`: exit 0; existing CRLF warnings only.
- No live login, API request, Laravel change, device install, commit, or push.

### Task 4: Read-only Attendance History

**Files:**
- Modify: `lib/features/employee/presentation/employee_read_providers.dart`
- Create: `lib/features/employee/attendance/presentation/employee_attendance_page.dart`
- Modify: `lib/app/navigation/navigation_registry.dart`
- Test: `test/features/employee/employee_attendance_page_test.dart`

**Interfaces:**
- Consumes: `EmployeeReadRepository.getAttendances(ownerUserId:, perPage: 15)`, existing authenticated owner provider, cache notice, responsive shell.
- Produces: read-only paged history summary that labels cached response time and does not invoke POST/check-in/check-out.

- [x] Add widget tests for server-ordered attendance rows, cache notice, empty collection, safe error/manual retry, and no request without authenticated owner; confirm RED.
- [x] Add a no-auto-retry attendance history provider and implement the responsive page with only fields present in Laravel `AttendanceResource`.
- [x] Replace the navigation placeholder and update Employee Attendance documentation.
- [x] Run full tests, format/analyze/build checks and record exact results in status.
- [x] No API request, camera/location permission, POST, device install, commit, or push in this checkpoint.

- Attendance checkpoint final verification: `flutter test --concurrency=1` — 200 passed; focused attendance/widget run — 11 passed; `flutter analyze` — no issues; format check — 146 files/0 changed; `flutter build apk --debug` — success (112.4s); `git diff --check` — exit 0 with LF-to-CRLF warnings.
- No API request, write endpoint, device install/test, commit, or push. USB is not needed for this read-only UI checkpoint.
