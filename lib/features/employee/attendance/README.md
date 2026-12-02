# Employee Attendance

The Employee attendance feature uses the existing GoRouter Employee shell, Riverpod, Dio `EmployeeApi`, `EmployeeReadRepository`, `SessionManager`, and account-scoped SQLite GET response cache. The three primary destinations remain Home, Presensi, and Profile.

## Check-in contract

- `POST /api/employee/attendances/check-in` is authenticated by the existing Sanctum bearer token and Employee role middleware.
- Flutter sends multipart fields `selfie_image` (WebP), `latitude`, and `longitude`. The current Laravel `CheckInRequest` does not accept or persist GPS accuracy, so Flutter reads actual accuracy and displays it to the employee but does not send it or apply a client-side threshold.
- Laravel validates the geofence and photo, generates the final watermark with the employee code, server time in WIB, and submitted GPS, encodes the image as WebP, stores it through the configured R2 disk, and only then persists attendance. Flutter does not add a second watermark.
- Successful check-in returns the Laravel attendance resource. The controller displays server fields and invalidates today's attendance and history GET providers; Home reads the same today provider.
- Network or timeout uncertainty never triggers an automatic POST retry. The flow first requests attendance history from Laravel and permits a manual retry only after a successful GET shows no open record. No offline outbox is used.

## Capture and permissions

`EmployeeAttendanceLocationService` checks foreground location permission and GPS service, then requests high-accuracy coordinates with a 25-second technical timeout. `EmployeeAttendanceCameraService` requests camera permission and selects the front-facing camera only. Camera resources are disposed after capture, when the app backgrounds, on route disposal, and on errors.

`EmployeeAttendanceImageProcessor` bakes EXIF orientation, center-crops without stretching to portrait 9:16, resizes to 720x1280, and encodes lossy WebP quality 85 in a temporary file. The photo is uploaded only after explicit confirmation and removed after upload, cancellation, or flow disposal. The pre-submit confirmation intentionally does not display a photo preview. The final watermarked image is shown only in the history detail dialog from `GET /api/employee/attendances/{attendance}`.

The detail dialog displays the server resource, serves the account-scoped cached GET immediately when available, and starts a fresh server GET each time the user opens it. A successful response updates the existing cache; auth and server failures are not hidden by stale data. No selfie is cached separately.

## Verification status

Automated tests and device checks are recorded in `.project-manager/STAGE_5_CHECKLIST.md` and `.project-manager/PROJECT_STATUS.md`. Camera/GPS behavior must not be claimed as device-verified based only on Flutter tests.
