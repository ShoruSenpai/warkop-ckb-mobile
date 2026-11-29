# Employee Home

Home reads the Employee profile, today's schedules, and today's attendance through `employeeReadRepositoryProvider`. Each successful GET is cached per authenticated server user ID and can be shown after a network error or timeout while the current app session remains authenticated.

Cached sections show their saved timestamp. Failed reads have a safe message and a manual retry action. This page is read-only: it does not start attendance, upload a selfie, or send any non-GET request. Attendance actions are implemented in a later feature step.

Home uses the shared responsive Employee-style shell and lays schedule and attendance sections side by side at expanded widths.

Schedule rows use `shift_name`, `schedule_date`, `start_time`, and `end_time` from `ScheduleResource`. The detail link appears only when the API returns a numeric schedule `id`; it opens the protected `/employee/schedules/{schedule}` GET route and returns to Home with the primary route state intact. Today's attendance comes from the separate `/employee/attendances/today` GET and its status is rendered as supplied by Laravel.
