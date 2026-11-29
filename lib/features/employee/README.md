# Employee API

## Stage 5.2 workspace

`EmployeeStyleShell` from Stage 4 owns the Home, Presensi, and Profile primary destinations. The shell uses a single route-aware `PageView`: footer/rail taps animate to a page; horizontal swipes update the GoRouter location and selected destination. Deep links select the matching initial page. Schedule detail uses a protected nested route and remains outside this three-page pager.

The pages make only GET calls through `EmployeeReadRepository`. They reuse the existing per-user GET cache, Dio client, Secure Storage token provider, and Riverpod providers. Stage 5.2 does not implement offline reconnect refresh or broader stale-data policy; those remain Stage 5.3 work.

Home uses profile, today's schedule, and today's attendance. It opens schedule detail only when a returned schedule record has an `id`. Presensi reads both `/employee/attendances/today` and the first 15 records of `/employee/attendances`; its `Mulai Presensi Hari Ini` CTA is disabled. Profile separates the Laravel `employee` and `account` payload groups. No Employee page sends a POST request.

`EmployeeApi` connects Flutter to the authenticated Laravel `/api/employee` routes. It is provided by Riverpod through `employeeApiProvider` and uses the shared `ApiClient`, so the configured Secure Storage access token is sent as a Bearer token.

## Connected endpoints

- `GET /employee/profile`
- `GET /employee/schedules/today`
- `GET /employee/schedules`, with optional `from`, `to`, and `per_page`
- `GET /employee/schedules/{id}`
- `GET /employee/attendances/today`
- `GET /employee/attendances`, with optional `from`, `to`, and `per_page`
- `GET /employee/attendances/{id}`
- `POST /employee/attendances/check-in`, multipart `selfie_image`, `latitude`, `longitude`
- `POST /employee/attendances/check-out`, no request body

Resource methods unwrap Laravel's `data` envelope. Paged list methods also retain the server `links` and `meta` maps. Query and route identifiers follow the Laravel source constraints.

## Request behavior

- API base URL comes from the root `.env` through `AppConfig`; run the app without `--dart-define`. This feature uses relative API paths and does not read dotenv directly.
- All routes require an Employee Bearer token and Laravel `api-role:employee` authorization. The app must first obtain and store a valid token through an approved sign-in flow; this module does not invent one.
- Dio maps HTTP errors to the shared exception types. Request/response bodies and credentials are not logged.
- Check-in and check-out are foreground calls with no automatic retry. They are not connected to the outbox because Laravel has not provided idempotency or an offline event-time contract.
- No Laravel source was changed. Endpoint behavior is covered with fake Dio adapter tests; a successful authenticated call against a deployed Laravel instance remains unverified until an API URL and valid Employee session are configured.

## GET cache

Employee Home, Presensi, and Profile read through `employeeReadRepositoryProvider`, not raw `EmployeeApi` GET methods. Home reads profile, today's schedules, and today's attendance; Presensi reads the first 15 newest attendance records; Profile reads the profile resource. Successful GET responses are cached per authenticated server user ID and request/query; cached sections show the last successful GET time after a network failure or timeout. HTTP authorization/server errors remain errors. Check-in and check-out stay as direct POST calls and are never cached or queued offline. See `.project-manager/EMPLOYEE_READ_CACHE.md`.
