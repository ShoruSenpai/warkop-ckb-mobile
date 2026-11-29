# Employee Attendance

The Presensi page is read-only. It loads today's status through `GET /employee/attendances/today` and the first 15 newest records through `GET /employee/attendances`, both via the existing `EmployeeReadRepository`.

The screen uses only fields present in Laravel's `AttendanceResource`: attendance date, clock-in/out, attendance type, and status. A cached response is labelled with its last successful GET time; an empty list is shown as empty rather than inferred. Each GET is scoped to the authenticated server user ID and can use the cache after a network error or timeout. Authorization and server errors remain errors.

The `Mulai Presensi Hari Ini` CTA is disabled and explains that check-in will be added later. This screen does not start check-in/check-out, capture or upload an image, request location, or create attendance data. Camera, 9:16 image normalization, watermark, geofence validation, and the check-in flow remain future work under the approved Stage 5 camera policy.
