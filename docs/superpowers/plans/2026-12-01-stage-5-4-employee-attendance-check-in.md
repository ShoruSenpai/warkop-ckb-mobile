# Stage 5.4 — Employee Attendance Check-in

## Contract and design

- Use Laravel's verified `POST /api/employee/attendances/check-in` multipart contract: `selfie_image`, `latitude`, and `longitude`. Do not send `accuracy`; Laravel does not accept or persist it.
- Laravel owns the final watermark and R2 object. Flutter captures, normalizes to portrait 9:16 WebP, and shows a capture-ready confirmation state without a pre-submit photo preview. After success, show the server result and refresh Employee attendance reads.
- The history row opens an in-app dialog. It reads `GET /api/employee/attendances/{attendance}`, displays the server resource and watermark image URL, serves a scoped cached resource immediately when available, and synchronizes the resource from Laravel on each open.
- Keep the existing GoRouter shell, Dio/Secure Storage client, Riverpod providers, GET cache, and primary three-tab workspace. Do not add check-out or alter Laravel.

## Implementation sequence

1. Add failing tests for check-in multipart contract, response/error mapping, guarded state transitions, media/location adapters, cached attendance details, and detail dialog behavior.
2. Implement camera, permission/location, image normalization, check-in orchestration, secondary route, and server-backed detail dialog in the Attendance feature.
3. Invalidate/refresh today's attendance, attendance history, and Home's shared attendance provider after server success; handle uncertain POST outcomes without retry.
4. Update attendance architecture/API/permission docs, Stage 5 checklist, project status, and roadmap.
5. Run requested attendance tests, full Flutter suite, analyze, format check, diff check, and Android debug build. Report physical-device verification separately.

## Constraints

- No Laravel writes, check-out, offline queue, automatic POST retry, R2 credentials in Flutter, or persistent selfie image cache.
- Backend validation remains authoritative for geofence and accuracy; Flutter uses the real coordinates and accuracy returned by the location provider.
- Watermark preview is shown only from Laravel's saved attendance detail resource, per the revised flow.
