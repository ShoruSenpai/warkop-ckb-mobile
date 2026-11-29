# Employee Schedule

Employee Home exposes a schedule detail link only when the verified schedule resource includes its `id`. The protected nested route calls `GET /employee/schedules/{schedule}` through `EmployeeReadRepository`, so successful detail responses use the existing per-account GET cache. The detail page is outside the Home/Presensi/Profile PageView and returns to the previous primary page. Laravel remains responsible for schedule data and rules.
