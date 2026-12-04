## Stage 6.1B — Flutter Cashier Standby, PIN, Shift & Protected Logout (2026-12-03)

- Implemented Cashier operational foundation against Laravel Stage 6.1A contracts (`GET /cashier/store-status`, `GET /cashier/shifts/current`, `POST /cashier/shifts/open`, `POST /cashier/shifts/close`, `POST /cashier/terminal/logout`) via `CashierApi`, `CashierReadRepository`, and Riverpod providers (`cashierStoreStatusProvider`, `cashierCurrentShiftProvider`, `cashierShiftActiveProvider`).
- Updated `CashierStandbyPage` with responsive layout, store operational status, shift state, `Mulai Shift` gating (requires online + store open + standby), and `Logout Terminal`.
- Added `CashierPinDialog` (PIN pad, no local PIN storage/logging, optional `starting_cash`, `AMBIGUOUS_SCHEDULE` selector, `429`/validation/network error mapping), `CashierPosPlaceholderPage` (active shift details + `Tutup Shift` confirmation returning to Standby without Cashier logout or outbox deletion), and `CashierTerminalLogoutDialog` (Owner/Admin verification without storing supervisor credentials/tokens, clearing Cashier session via `SessionManager.markUnauthenticatedAfterLogout()` without calling `/logout` or deleting cache/outbox).
- Updated `NavigationRegistry`, `route_guard.dart`, and `app_router.dart` so `/cashier/standby` and `/cashier/pos` route according to `hasActiveCashierShift` while keeping Employee, Admin, and Owner guards intact.

## Stage 5.4 — Employee Attendance Check-in (2026-12-01)

- Implemented the verified Laravel multipart check-in contract with the existing Dio/session stack: `POST /employee/attendances/check-in`, fields `selfie_image` (WebP), `latitude`, and `longitude`. Laravel does not accept accuracy; client GPS accuracy is shown but not sent.
- Added a secondary check-in route in the Employee shell, connectivity/session preflight, foreground camera/location permission, actual GPS coordinates, front-camera capture, 9:16 WebP processing, explicit confirmation, and temp-file cleanup. Laravel owns geofence decisions, final watermark, and R2 storage.
- Attendance history detail is a modal that shows the server AttendanceResource/photo only. It renders the scoped GET cache when available and syncs `GET /employee/attendances/{attendance}` each time it opens.
- Successful POST invalidates today's attendance and history GET providers used by Presensi and Home. An uncertain result requires a server GET before any manual retry; no check-out or offline queue is implemented.
- Automated verification passed: full `flutter test --no-pub --concurrency=1` (290 tests), `flutter analyze --no-pub` (no issues), format check (21 related Dart files, 0 changed), `git diff --check`, and Android debug APK build. TECNO LJ7 Android 16 camera/GPS click-through remains unverified because the device is not connected. Cashier Workspace remains not started pending review/approval.

## Stage 5.3 — Employee Offline Handling & Finalization (2026-11-30)

- Hardened `GetResponseCacheRepository` with in-flight request deduplication (`_inFlight`) and monotonic `_requestSequence` so concurrent calls share one future and older responses cannot overwrite newer cache entries. Cache fallback remains strictly limited to `NetworkException` and `TimeoutException`; HTTP 401/403 and server errors are never converted to cache success.
- Added `EmployeeForegroundRefresh` and wired it in `lib/app/app.dart` to `networkConnectivityStatusProvider` and `WidgetsBindingObserver`. Offline-to-online transitions are debounced (`500 ms`), deferred while backgrounded (`_pendingRefreshOnResume` checked on resume), and scoped to active Employee sessions (`serverRole == 'employee'`), invalidating `employeeProfileReadProvider`, `employeeTodayScheduleReadProvider`, `employeeTodayAttendanceReadProvider`, and `employeeAttendanceHistoryReadProvider` without resetting navigation or shell state.
- Updated `EmployeeCachedDataNotice` to format `cachedAt` explicitly in `Asia/Jakarta` (`UTC+7` / `WIB`) regardless of device timezone, alongside the unverified server token notice.
- Final Employee Workspace audit confirmed `EmployeeCachedDataNotice` is active across Home, Presensi, Profile, and Schedule Detail, with no check-in POST or mutating offline queue implemented.
- Verification: `flutter analyze --no-pub` reported `No issues found!`; full `flutter test --no-pub --concurrency=1` passed (270 tests, including 14 new connectivity refresh tests and expanded cache/WIB notice tests). No Laravel change, live API request, commit, or push was performed.

## Stage 5.2 — Employee Workspace UI & API Integration (2026-11-30)

- Home, Presensi, and Profile use the existing EmployeeStyleShell, NavigationRegistry, shared Dio/API client, EmployeeReadRepository, and account-scoped SQLite GET cache.
- Employee primary navigation is now a single PageView coordinated with footer/rail destination state and GoRouter routes. Swipes update the URL/selected navigation; taps animate the PageView. Schedule detail is a protected nested route outside the three primary pages.
- Home reads the verified profile, today's schedules, and today's attendance. Presensi reads today's attendance plus the first 15 newest history records. Profile uses only fields returned by the Laravel `employee` and `account` resource groups. Check-in CTA is disabled; this step sends no POST request.
- Current local Laravel source audit verified `GET /api/employee/profile`, `/schedules/today`, `/schedules`, `/schedules/{schedule}`, `/attendances/today`, `/attendances`, and `/attendances/{attendance}`. The Employee routes are inside `auth:sanctum`, `ExtendTokenActivity`, and `api-role:employee`; source references are recorded in `API_READINESS_REPORT.md`.
- Cache read-through and GET account isolation were reused, including schedule detail. Stage 5.2 does not change the cache policy or session cleanup behavior; Stage 5.3 remains responsible for online-reconnect refresh and broader offline behavior.
- Verification complete: `flutter test --no-pub --concurrency=1` passed (237 tests); `flutter analyze --no-pub` reported no issues; `dart format --output=none --set-exit-if-changed lib test integration_test` passed (154 files, 0 changed); `git diff --check` exited 0; `flutter build apk --debug --no-pub` succeeded.
- No Laravel/database/environment edits, live API call/login, attendance POST, dependency change, commit, push, or USB device test was performed. The API contract is verified from local Laravel source only; deployment/authenticated GET behavior and physical click-through remain unverified.
- Next checkpoint: Stage 5.3 for network-reconnect refresh and comprehensive offline/stale-data behavior. Check-in, camera, GPS/geofence, upload, Cashier business flows, and Admin/Owner mobile workspace remain out of scope.

## Stage 5.1 — Authentication, session policy, and role routing (2026-11-30)

- Implemented Employee absolute local expiry at 1,440 minutes from successful login; pointer activity, navigation, and resume no longer extend the deadline. Startup, timer, resume, and route checks enforce it.
- Cashier local session has no expiry and routes to Standby; Laravel may still reject its token after its fixed 1,440-minute server expiry. Admin/Owner/unknown roles receive no local session metadata or token. Admin/Owner token revocation uses the verified `POST /api/logout` contract transiently; failure is reported without local persistence.
- Employee can restore read workspace from valid local Employee metadata while session validation is unavailable or network/timeout fails. The restored state and shell identify that Laravel has not verified the token. Local deadline expiry works offline; GET cache remains scoped and is preserved on session cleanup.
- Existing Dio interceptor now invalidates SessionManager on protected 401, excludes login credential 401 and transient reject-role revoke requests, and coalesces repeat handling. 403 and network/timeout do not log the user out.
- Verification: focused auth/session/router suite passed (104 tests); full `flutter test --no-pub --concurrency=1` passed (230 tests); `flutter analyze --no-pub` clean; format check passed (149 files, 0 changed); `git diff --check` exit 0 (Git reports existing LF-to-CRLF conversion warnings); `flutter build apk --debug --no-pub` succeeded (168.5s). No API live call, Laravel change, dependency change, USB use, commit, or push.
- Remaining: Laravel has no login expiry metadata or generic current-session validator; Cashier server expiry exemption remains pending backend work. Do not implement Home/Attendance/Profile/swipe changes in this checkpoint.

## Tahap 5 — Employee Attendance read-only final verification (2026-11-29)

- Full test suite: `flutter test --concurrency=1` — 200 tests passed. Focused attendance and workspace widget tests — 11 passed.
- `flutter analyze`: no issues. Format check: 146 files, 0 changed. `flutter build apk --debug`: successful (112.4s). `git diff --check`: exit 0; Git reports existing LF-to-CRLF working-tree warnings.
- Presensi hanya membaca `GET /employee/attendances`, maksimum 15 record pada halaman pertama, memakai cache GET per akun dan menampilkan waktu data cache. Tidak ada request API nyata, write call, kamera/lokasi, Laravel change, device install, commit, atau push.
- USB tidak diperlukan untuk verifikasi fake provider/UI ini. Checkpoint Employee Presensi selesai; presensi write, kamera, lokasi/geofence, serta pemulihan offline session masih belum diimplementasikan.

## Tahap 5 — Presensi read-only selesai (2026-11-29)

- Mengganti placeholder Presensi dengan daftar 15 record terbaru dari `GET /employee/attendances`, mengikuti pagination default endpoint. Field yang ditampilkan sesuai `AttendanceResource`: tanggal, jam masuk/pulang, tipe, dan status.
- History dibaca melalui `EmployeeReadRepository` dengan cache scoped ke `users.id`; cache fallback hanya pada network error/timeout dan menampilkan waktu tersimpan. 401/403/server errors tetap error. Tanpa sesi authenticated dan owner ID, tidak ada request.
- Layar bersifat read-only. Tidak ada check-in/check-out, POST, kamera, lokasi, geofence, upload foto, API request nyata, atau perubahan Laravel. Cache tidak memulihkan sesi saat startup.
- TDD widget tests memverifikasi data, cache, empty, safe error/manual retry, dan no-request session; verifikasi fokus serta suite penuh akan dicatat setelah selesai. USB tidak diperlukan; tidak ada commit/push.
## Tahap 5 — Employee Home/Profile GET integration selesai (2026-11-29)

- Mengganti placeholder Home dan Profile Employee dengan halaman baca yang memakai `EmployeeReadRepository` melalui Riverpod. Home menampilkan profile, jadwal hari ini, dan presensi hari ini; Profile memisahkan informasi `employee` dan `account` sesuai payload Laravel.
- Section dari cache menampilkan label offline dan waktu GET sukses terakhir. Error memakai pesan aman serta retry manual; provider GET tidak mengulang otomatis. Role berasal dari data account, bukan position.
- Cache owner diambil dari `SessionManager` hanya ketika status authenticated. Tanpa server user ID, halaman tidak menjalankan GET. Route guard dan kebijakan startup fail-closed tetap berlaku. Presensi write, kamera, dan endpoint mutasi tidak disentuh.
- Verifikasi: full test suite lulus (196 tests); `flutter analyze` lulus sebelum test fixture startup terakhir diperbarui; format check 144 file, 0 berubah; `git diff --check` exit 0 dengan peringatan line ending CRLF; Android debug build berhasil dalam 241.3 detik. Test memakai fake provider/repository; tidak ada request API/login atau perubahan Laravel.
- USB tidak diperlukan untuk perubahan UI ini. Tidak ada commit atau push. Offline cache hanya tersedia selama sesi aplikasi sudah authenticated; ini bukan pemulihan sesi offline. Tahap berikutnya mengikuti checkpoint Employee Attendance dan kebijakan kamera.
## Superseded implementation history — kebijakan sesi lokal (2026-11-29)

- Implementasi rolling tujuh hari dan update timestamp saat pointer-down merupakan perilaku sementara yang sudah diganti oleh Stage 5.1 expiry absolut 1.440 menit. Angka test dan verifikasi pada catatan ini hanya berlaku untuk versi checkpoint tersebut, bukan implementasi aktif.

## Tahap 5 — Login dan mobile role gate selesai (2026-11-29)

- Login hanya membuat sesi lokal untuk role Employee/Cashier. Admin, Owner, dan unknown role tidak mendapat token di Secure Storage maupun sesi lokal; route resolver/guard juga menolak workspace mereka.
- Token yang diterbitkan untuk role yang ditolak dicoba dicabut memakai `POST /api/logout` Laravel yang telah diaudit, dengan bearer sementara hanya di memori. Jika request revoke gagal, login tetap ditolak tetapi token server mungkin masih aktif. Tidak ada nilai token/password dalam log atau dokumentasi.
- Dialog “Workspace Belum Tersedia” untuk Admin/Owner menutup kembali ke Login; unknown role ditolak dengan pesan generik. Kontrak payload diambil dari source Laravel aktual di sibling `D:/laragon/www/warkop-ckb`; tidak ada payload tebakan.
- Pengujian fake: targeted 46 test lulus; full `flutter test --concurrency=1` 209 test lulus; `flutter analyze` bersih; format check lulus (147 file, 0 berubah); `git diff --check` exit 0 (hanya peringatan line ending).
- `flutter build apk --debug` berhasil (256,4 detik). Tidak ada request API live, perubahan Laravel/dependency, atau pengujian perangkat. USB tidak diperlukan untuk checkpoint ini; tidak ada commit atau push.
- Langkah berikut: kebijakan sesi lokal per role dan fake-clock tests. Tidak memerlukan USB.

# Project Status

## Tahap 5 — Employee GET cache foundation selesai (2026-11-29)

- Mengikuti kebijakan developer: hanya Employee API GET yang boleh dicache untuk tampilan baca offline; semua metode selain GET tetap online-only dan tidak masuk outbox. Kebijakan khusus Cashier belum diterapkan.
- Cache SQLite schema v2 memakai `owner_user_id + request_key` (route dan query) serta timestamp. Migrasi v1 tidak menghapus history/outbox/attachment.
- `EmployeeReadRepository` menyediakan cached read untuk profile, jadwal (today/list/detail), dan presensi (today/list/detail). Hanya network error/timeout yang fallback ke cache. 401/403 dan kesalahan server tetap gagal; respons list kosong dapat dicache.
- Batas sesi: cache tidak memvalidasi token. Data cached hanya dapat dibaca saat session aplikasi masih authenticated; startup tanpa validator/expiry server tetap fail-closed. Tidak ada API request atau login dalam checkpoint ini.
- TDD: cache repository tests 5 lulus; Employee read repository tests 4 lulus; local storage tests 6 lulus termasuk migrasi v1→v2 dan preservasi record. `flutter test --concurrency=1` lulus (186 tests), `flutter analyze` bersih, `dart format --output=none --set-exit-if-changed lib test integration_test` lulus (136 file, 0 berubah), dan `git diff --check` exit 0 dengan warning line-ending CRLF.
- USB tidak diperlukan untuk storage fake/SQLite FFI. Tidak ada dependency baru, perubahan Laravel, commit, atau push. Detail `.project-manager/EMPLOYEE_READ_CACHE.md`.

## Tahap 4 — STEP 0–7 selesai (2026-11-29)

- Responsive foundation mencakup window class compact/medium/expanded (600/840 dp), orientation eligibility dari ukuran display fisik, adaptive primitives, Employee-style shell, Cashier order-entry composition DEMO, dan preview debug tersembunyi di `/employee/responsive-preview`.
- Preview debug tetap dilindungi session dan role Employee, tidak masuk navigation, dan tidak didaftarkan pada release build. Tidak melakukan API request. Chart/POS adalah DEMO.
- Dokumentasi Tahap 4 lengkap, termasuk audit warna/style reference, UI library, kebijakan kamera Tahap 5 dan printer Tahap 6. Tidak ada kamera/printer/PDF dependency atau Laravel change.
- Verifikasi final: `dart format --output=none --set-exit-if-changed lib test integration_test` lulus (131 file, 0 berubah); `flutter analyze` lulus (`No issues found!`); `flutter test --concurrency=1` lulus (176 test); `flutter build apk --debug` berhasil; TECNO LJ7 Android 16/API 36 menjalankan `integration_test/responsive_orientation_device_test.dart` (1 test lulus); `git diff --check` exit 0 dengan warning line-ending CRLF pada working tree.
- Foldable diuji melalui simulasi viewport saja, bukan perangkat fisik. Perubahan metrics memicu evaluasi ulang orientasi/layout; pemisahan konten aman dari hinge tetap perlu dilakukan pada komposisi multi-pane workspace bila target perangkat menampilkannya.
- Tidak ada endpoint/API yang dipanggil, perubahan Laravel, dependency baru pada STEP 6/7, commit, atau push. Detail: `STAGE_4_CHECKLIST.md`; Tahap 5 — Employee Workspace menunggu instruksi developer.

## Tahap 4 - STEP 6 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- Menambahkan halaman preview debug di `/employee/responsive-preview`. Route tersembunyi dan terdaftar melalui Navigation Registry; AppRouter tidak memasukkannya pada release build. Route tetap dilindungi guard Employee dan tidak menambahkan akses bagi Cashier/Admin/Owner.
- Preview menunjukkan kelas window dan orientasi saat ini, eligibility orientasi dari display Flutter, Employee-style shell yang sedang digunakan, serta dua sampel Cashier order-entry DEMO pada lebar simulasi 393 dp dan 960 dp. Sampel expanded dapat digeser horizontal pada HP.
- Preview turut menampilkan Font Awesome, input/button/dialog global, dan line chart fl_chart DEMO. Tidak ada API call atau data produksi.
- TDD: widget tests memastikan registry tetap hanya memiliki tiga item Employee yang terlihat, kedua komposisi Cashier tersedia, breakpoint compact/expanded tercermin, serta role Cashier ditolak oleh route guard. USB tidak diperlukan.
- Verifikasi checkpoint: `flutter analyze` bersih; `flutter test --concurrency=1` lulus, 176 test; `dart format --output=none --set-exit-if-changed lib test integration_test` lulus, 131 file tidak berubah; `git diff --check` exit 0 dengan warning line-ending CRLF pada working tree. Android build masuk verifikasi STEP 7.
- Tidak ada dependency, perubahan Laravel, perubahan role/session, commit, atau push. Detail `RESPONSIVE_PREVIEW.md`; berikutnya STEP 7 - Final Testing & Documentation menunggu instruksi developer.

## Tahap 4 — STEP 5 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- `EmployeeStyleShell` tetap satu shell untuk Employee/Admin/Owner. Compact memakai bottom navigation; medium/expanded memakai rail penuh. Konten dicenter dengan batas 1120 dp dan subtree routed child tetap terpasang selama placement berubah.
- `CashierShell` default tetap Standby. Mode order-entry visual DEMO menyediakan compact/medium menu-first layout dengan cart mengambang serta expanded multi-panel layout untuk kategori, menu, detail, cart, dan checkout. Seluruh panel berlabel DEMO; tidak ada action transaksi, data produk, harga, pembayaran, PIN, atau shift.
- Subtree slot menu Cashier dipertahankan saat pergantian layout melalui stable key. State future cart/order tetap harus berada di feature state layer.
- Widget tests mencakup 320, 393, 600, 839, 840, 1024, dan 1280 dp serta memastikan Standby tidak menampilkan POS, tidak ada tombol order-entry aktif, dan Employee/menu child state bertahan saat resize.
- Verifikasi final: full `flutter test --concurrency=1` lulus (173 test); `flutter analyze` bersih (11,8 detik); format check 129 file, 0 berubah; `git diff --check` exit 0 dengan warning line ending dokumen. Tidak menjalankan Android build atau USB karena step ini diverifikasi dengan widget tests.
- Tidak ada dependency, Laravel, API, role, session, kamera, printer, PDF, commit, atau push. Detail `RESPONSIVE_WORKSPACE_SHELL.md`; berikutnya STEP 6 — Responsive Design Preview, menunggu instruksi developer.

## Tahap 4 — STEP 4 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- Fondasi responsive reusable tersedia: `ResponsiveBuilder`, `AdaptiveLayout`, `ResponsiveContainer`, `ResponsiveSpacing`, `ResponsiveGrid`, `AdaptivePanel`, dan `AdaptiveNavigationPlacement`. Preview memakai builder; Employee-style shell memakai resolver placement yang sama. Cashier belum diubah menjadi POS layout.
- Gutter container default 16/24/32 dp, gap 12/16/24 dp, dan grid default 2/3/4 kolom untuk compact/medium/expanded. Composition side-panel menumpuk pada compact dan menjadi row mulai medium.
- TDD responsive widget tests lulus pada 320, 360, 393, 480, 600, 800, 839, 840, 1024, dan 1280 dp. Full `flutter test --concurrency=1`: 170 test lulus; `flutter analyze`: bersih (8,7 detik); format check: 128 file, 0 berubah; `git diff --check`: exit 0 dengan warning line ending dokumen.
- Tidak ada dependency, API, Laravel, business logic, Cashier POS, kamera, printer, atau PDF. Tidak membutuhkan USB untuk step ini.
- Detail: `RESPONSIVE_FRAMEWORK.md` dan `RESPONSIVE_UI.md`. Berikutnya STEP 5 — Responsive Workspace Shell, menunggu instruksi developer.

## Tahap 4 — STEP 3 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- Memisahkan `WindowClass` berbasis lebar jendela (compact `<600 dp`, medium `600–839 dp`, expanded `≥840 dp`) dari `OrientationEligibility` berbasis smallest-side display fisik.
- `OrientationManager` menggantikan host lama yang membaca `MediaQuery.shortestSide`. Manager mendengar metrics changes sehingga perubahan display/fold posture menilai ulang eligibility tanpa restart. Shell memakai lebar window untuk bottom navigation versus rail.
- TECNO LJ7 Android 16/API 36 terhubung melalui USB. Integration test compact portrait lulus; build debug `assembleDebug` juga berhasil. Foldable/tablet landscape disimulasikan melalui widget tests, bukan perangkat fisik.
- Verifikasi: targeted responsive tests lulus; full `flutter test --concurrency=1` lulus (163 test); `flutter analyze` final bersih (91,4 detik); `dart format --output=none --set-exit-if-changed lib test integration_test` lulus (121 file, 0 berubah); `git diff --check` exit 0 dengan warning line ending dokumen. Integration test portrait TECNO lulus dan membangun APK debug (`assembleDebug`, 224 detik).
- Tidak mengubah Android manifest/SDK, dependency, API, Laravel, role, session, atau shell Cashier. Tidak ada commit/push.
- Detail: `DEVICE_CLASSIFICATION.md`, `ORIENTATION_POLICY.md`, `RESPONSIVE_UI.md`. Berikutnya STEP 4 — Responsive Layout Foundation, menunggu instruksi developer.

## Tahap 4 — STEP 2 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- Dependency langsung ditambahkan: `font_awesome_flutter ^11.0.0` dan `fl_chart ^1.3.2`; lock aktual 11.0.0 dan 1.3.2, dengan `equatable 3.0.0` sebagai dependency transitive.
- `NavigationItem` sekarang memakai `FaIconData`; renderer navigation rail/bottom bar, AppButton, AppEmptyState, status/access, login, cashier standby, dan preview memakai `FaIcon`/FontAwesomeIcons. Tidak ada resolver icon string atau Font Awesome Pro asset.
- Foundation Preview menampilkan line chart statis berlabel DEMO; tidak ada data API/bisnis.
- TDD: test untuk nav/global icons/chart gagal sebelum implementasi dan lulus sesudahnya. Verifikasi: `flutter pub get` berhasil; `dart format lib test` memformat 114 file (2 berubah); `flutter analyze` bersih (271,2 detik); `flutter test --concurrency=1` lulus (158 test). Tidak menjalankan build Android atau test USB pada step ini.
- Tidak ada perubahan Laravel, tidak ada commit/push. Dependency catalog: `UI_LIBRARY_CATALOG.md`.
- Berikutnya STEP 3 — Device Classification & Orientation Management, menunggu instruksi developer.

## Tahap 4 — STEP 1 selesai; menunggu instruksi checkpoint berikutnya (2026-11-29)

- STEP 0 responsive audit read-only selesai; STEP 1 membuat `REFERENCE_UI_AUDIT.md` mengikuti klarifikasi developer bahwa screenshot `reference/` hanya acuan warna/style, bukan layout atau alur.
- Screenshot satu-satunya berukuran 392×802 px. Tidak ada referensi tablet/foldable/Cashier. Design token belum diubah dan screenshot asli tetap utuh.
- Belum ada perubahan source, dependency, konfigurasi Android, atau test. Tidak ada Laravel access, commit, atau push.
- SDK aktual: Flutter 3.47.2 stable, Dart 3.13.2, Android SDK 36.0.0; TECNO LJ7 Android 16/API 36 terdeteksi.
- Gap utama: hanya phone/tablet class 600 dp; orientasi bergantung pada window `MediaQuery.shortestSide`; belum ada display/window class terpisah, fold/hinge adaptation, Cashier compact/expanded layout, Font Awesome, atau fl_chart.
- Checklist per step: `STAGE_4_CHECKLIST.md`.

## Tahap 3 — STEP 9 verifikasi akhir selesai; acceptance masih terbatas backend (2026-11-29)

- STEP 9 memverifikasi konfigurasi dan fondasi lokal di TECNO LJ7 Android 16: Secure Storage write/read/delete lulus; SQLite owner-scoped outbox dan app-private attachment copy lulus; `connectivity_plus` lulus.
- Uji API perangkat memuat `.env`, mengirim GET tanpa token ke `/api/employee/profile`, dan menerima HTTP 401 sesuai kontrak route terlindungi. Ini membuktikan transport dari Flutter dan proteksi endpoint, bukan login atau sesi terautentikasi. Tidak ada kredensial atau token yang dikirim.
- Verifikasi lokal: format lulus (111 file), `flutter analyze` bersih, dan `flutter test --concurrency=1` lulus (155 test) pada checkpoint STEP 8. Di STEP 9, `flutter build apk --debug` lulus (107,6 detik); integration test TECNO lulus: Secure Storage (154,6 detik), SQLite/private attachment (155,5 detik), connectivity (153,5 detik), dan API Base URL (155,1 detik).
- Tidak ada perubahan Laravel, login/API bisnis terautentikasi, commit, atau push.
- STEP 8 tetap terblokir untuk offline session: API tidak menyediakan expiry/validasi session yang diperlukan, Employee offline GET cache belum tersedia, dan Cashier shift belum memiliki konfirmasi server yang tersedia. STEP 9 selesai sebagai verifikasi dan dokumentasi, tetapi acceptance Tahap 3 belum penuh.
- Tahap 3 berikutnya memerlukan persetujuan terpisah untuk perubahan/kontrak Laravel dan keputusan kebijakan offline Admin/Owner. Lihat `OFFLINE_ACCESS_POLICY.md`, `API_READINESS_REPORT.md`, dan `STAGE_3_CHECKLIST.md`.

## Tahap 3 — STEP 8 audit selesai; offline workspace blocked (2026-11-28)

- Audit Flutter menegaskan login response/session validation tidak menyediakan expiry atau server-confirmed validation time. Repository produksi startup masih unavailable.
- `connectivity_plus` hanya menunjukkan interface, bukan keterjangkauan Laravel. Cache GET Employee yang dibutuhkan untuk offline read belum diimplementasikan. Check-in/check-out tidak memakai outbox; tidak ada kontrak backend idempotency untuk resend. Cashier belum memiliki server-confirmed active shift.
- Tes widget startup offline dengan token tersimpan dan tanpa validator memastikan route Employee tidak dibuka; token serta data offline tidak dibersihkan. Tes memakai fake secure storage/network; bukan bukti bahwa expiry atau offline session bekerja.
- Verifikasi: `dart format --output=none --set-exit-if-changed lib test` lulus (111 file); `flutter analyze` lulus (`No issues found!`, 170,1 detik); `flutter test --concurrency=1` lulus (155 test); `git diff --check` tanpa masalah whitespace, dengan warning line ending dokumen yang sudah dimodifikasi. Tidak ada perubahan source produksi Flutter, request API, perubahan Laravel, penggunaan USB, commit, atau push.
- Detail kebutuhan backend dan batas offline: `OFFLINE_ACCESS_POLICY.md`; readiness diperbarui di `API_READINESS_REPORT.md`.
- STEP 8 belum memenuhi acceptance offline dan tidak boleh ditandai implemented. Perlu kontrak/implementasi Laravel yang disetujui untuk validasi session lintas role, expiry/inactivity, Employee cached reads, dan Cashier active-shift state.
- STEP 9 diselesaikan pada 2026-11-29 setelah developer melanjutkan; lihat catatan paling atas.

## Tahap 3 — STEP 7 selesai (2026-11-28)

- `NavigationRegistry` sekarang menjadi sumber deklarasi route/page/navigation untuk Employee, Admin, Owner, dan Cashier. AppRouter membangun seluruh workspace route dengan iterasi registry, tidak mendaftarkan route workspace secara terpisah.
- Employee memiliki tiga item menu Home, Presensi, Profile. Route detail Employee tidak tampil di navigation. Admin/Owner punya entry route tersembunyi masing-masing, tetap tanpa fitur operasional/permission yang ditebak. Cashier registry hanya Standby tersembunyi; tidak ada POS menu.
- `NavigationRenderer` tetap dinamis dan menerima metadata. Shell Employee/Admin/Owner serta Cashier tetap mengikuti konfigurasi WorkspaceResolver.
- Tes registry meliputi route dan item tiap role, menu Employee, detail tersembunyi, Cashier tanpa POS, shell phone/tablet, dan route runtime untuk Admin/Owner/Cashier.
- Verifikasi: `dart format --output=none --set-exit-if-changed lib test` lulus (111 file); `flutter analyze` lulus (`No issues found!`); `flutter test --concurrency=1` lulus (154 test); `flutter build apk --debug` lulus dalam 84,0 detik; `git diff --check` tanpa masalah whitespace (Git hanya memperingatkan line ending dokumen yang sudah dimodifikasi).
- Tidak ada API request, perubahan Laravel, atau USB. Tidak ada commit/push.
- STEP 8 — Offline Session & Workspace Behavior menunggu instruksi developer; metadata expiry dan inactivity Employee tetap blocker Laravel.

## Tahap 3 — STEP 6 selesai (2026-11-28)

- `WorkspaceResolver` sekarang menghasilkan konfigurasi shell, landing route, route prefix, navigation role, fitur, dan permission requirement untuk masing-masing role. Unknown/missing role tidak memiliki workspace.
- Employee menuju `/employee/home` dengan fitur Home, Presensi, Profile. Admin dan Owner menuju `/admin/home` dan `/owner/home` dengan EmployeeStyleShell yang sama; daftar fitur operasional mereka dibiarkan kosong. Cashier menuju `/cashier/standby` dalam CashierShell tersendiri.
- EmployeeStyleShell memakai responsive NavigationRenderer yang tersedia dan mendukung offline indicator. CashierShell tidak menampilkan navigasi Employee; Standby tidak berisi PIN, aktivasi shift, atau POS.
- Verifikasi: format bersih untuk 110 file; `flutter analyze` lulus (`No issues found!`); `flutter test --concurrency=1` lulus, 151 test. Tidak diperlukan USB; STEP 6 memakai resolver dan widget tests. Tidak ada API request, perubahan Laravel, commit, atau push.
- Dokumen: `WORKSPACE_RESOLUTION.md`, `ROLE_AND_WORKSPACE.md`, `NAVIGATION_SYSTEM.md`, `ARCHITECTURE.md`, blueprint, roadmap, dan checklist.
- Catatan checkpoint: saat STEP 6 ditutup, STEP 7 menunggu instruksi developer; status penyelesaiannya tercatat pada bagian paling atas dokumen ini.

## Tahap 3 — STEP 5 selesai (2026-11-28)

- Router melindungi login, loading, session-unavailable, unsupported-access, route Employee, dan Cashier standby placeholder. Redirect mengikuti `SessionManager` melalui refresh notifier; `RoleResolver` menjadi satu sumber pemetaan role/workspace.
- LoginPage memakai email/password, validasi kosong, show/hide password, loading, dan pesan aman. Login sukses meneruskan user ID serta role server ke SessionManager; remote-first logout memperbarui state setelah repository selesai.
- Guard mengarahkan Employee/Admin/Owner ke Employee-style; Cashier hanya ke Standby; unknown/missing role ditolak. POS route kembali ke Standby. Permission Admin/Owner tidak dikarang.
- Startup token tetap masuk pending validation dan tidak membuka workspace saat validator Laravel belum tersedia. Tidak ada validasi sesi backend baru, metadata expiry, kebijakan offline, atau request API live pada step ini.
- Tes route/session/widget memakai fake storage/repository, termasuk transisi login, logout, redirect, dan tidak dapat kembali ke workspace setelah logout. USB tidak dibutuhkan; tidak ada commit/push.
- Verifikasi akhir: `dart format --output=none --set-exit-if-changed lib test` lulus (106 file); `flutter analyze` lulus (`No issues found!`); `flutter test --concurrency=1` lulus (139 test); `flutter build apk --debug` lulus (APK `build/app/outputs/flutter-apk/app-debug.apk`, 291,1 detik; warning Java restricted native access tidak menggagalkan build).
- Rincian: `ROUTE_GUARD.md` dan `AUTHENTICATION_FLOW.md`. Tidak ada request API live atau perubahan Laravel.
- STEP 6 — Workspace Resolver & Shell menunggu instruksi developer.

## Tahap 3 — STEP 1 selesai (2026-11-28)

- Audit read-only Laravel mengonfirmasi kontrak login `POST /api/login` memakai `email`, `password`, `device_name`, serta `device_id` UUID untuk Employee mobile. Respons memberi user id, role, token, dan `employee_info`; jabatan Employee tetap bukan role.
- `POST /api/logout` tersedia. Endpoint current-user/session validation lintas role dan metadata expiry tidak tersedia; Sanctum memakai expiry tetap 1.440 menit, sementara middleware hanya mencatat `last_used_at`. Kebijakan offline tujuh hari pada checkpoint tersebut telah digantikan Stage 5.1 Employee local absolute expiry 1.440 menit.
- `flutter test integration_test/api_base_url_device_test.dart -d 144042555V001563`: lulus di TECNO LJ7. App memuat `.env` dan GET tanpa token ke `/api/employee/profile` menerima HTTP 401 yang diharapkan. Ini menguji transport dan proteksi route, bukan login atau sesi terautentikasi.
- Flutter debug transport ke server LAN terverifikasi. Tidak ada request login, perubahan source Laravel, database, atau konfigurasi backend.
- Pada saat STEP 1 ditutup, perubahan Flutter Tahap 3 belum dimulai. STEP 2 kemudian disetujui dan diselesaikan di checkpoint berikut; persetujuan integrasi diberikan sebelum STEP 3 dimulai.

## Tahap 3 — STEP 2 selesai (2026-11-28)

- Ditambahkan model `AuthenticatedUser`, `EmployeeProfile`, dan `AccountRole`; model user memisahkan role akun dari jabatan Employee. Role server yang tak dikenal dipertahankan sebagai unsupported.
- Ditambahkan login request/response DTO dan `AuthenticationRepository` contract. Request mengikuti field Laravel (`email`, `password`, `device_name`, optional `device_id` dan `replace_session`). DTO tidak menyimpan PIN atau permission yang tidak disediakan response.
- `LoginResponseDto` memvalidasi envelope sukses dan field identitas wajib; token hanya berada pada DTO data untuk diserahkan repository pada STEP 3. Belum ada request login, secure token write, logout integration, session wiring, atau UI.
- `flutter test test/features/auth/authentication_contract_test.dart --concurrency=1`: 7 test lulus dengan fake response. Red run sebelumnya gagal pada tipe/file yang belum ada sesuai TDD.
- `flutter analyze`: `No issues found!`. `flutter test --concurrency=1`: 105 test lulus.
- Tahap 3 STEP 0–2 selesai pada checkpoint tersebut. Persetujuan integrasi diberikan pada instruksi berikutnya dan STEP 3 dicatat di bawah. Metadata expiry lintas role tidak tersedia dari Laravel; kebijakan Flutter berikutnya ditetapkan pada Stage 5.1.

## Tahap 3 — STEP 3 selesai (2026-11-28)

- `ApiAuthenticationRepository` mengirim `POST /login`, memetakan response audit ke `AuthenticatedUser`, lalu menyimpan access token melalui `SecureStorageService`. Invalid response tidak menyimpan token; kegagalan secure write tidak mengembalikan user.
- Login mobile memakai installation UUID stabil yang dibuat dengan secure random dan disimpan di Secure Storage. UUID ini bukan password, PIN, atau token.
- Logout mengirim `POST /logout` dengan Bearer dari Secure Storage. HTTP 200 atau 401 di konteks logout menghapus hanya token lokal; kegagalan koneksi/server mempertahankannya sampai kebijakan logout offline ditetapkan.
- `LoginController` mengelola state submit dan pesan error aman. `SessionManager` tidak digandakan atau diubah; integrasi session dan routing masuk STEP 5.
- Test repository/controller memakai fake Dio adapter dan fake secure storage. 15 test auth baru lulus; `flutter analyze` bersih dan suite penuh lulus dengan 120 test.
- Tidak ada kredensial nyata, request login live, perubahan Laravel, atau penggunaan USB pada STEP 3. Tidak ada commit/push.
- Pada penutupan STEP 3, STEP 4 masih menunggu instruksi developer.

## Tahap 3 — STEP 4 selesai (2026-11-28)

- Ditambahkan `WorkspaceType` dengan dua tipe: Employee-style dan Cashier.
- `RoleResolver` memetakan Employee/Admin/Owner ke Employee-style dan Cashier ke Cashier. Role unknown tidak mendapat workspace.
- Identitas null/tidak lengkap ditolak; role kosong ditolak oleh parser role. Resolver tidak menggunakan Employee position untuk menentukan role.
- `flutter test test/app/workspace/role_resolver_test.dart --concurrency=1`: 7 test lulus. `flutter analyze`: bersih. Suite penuh: 127 test lulus.
- Tidak ada route guard, shell, atau navigation registry yang diubah pada step ini. Tidak ada request API, perubahan Laravel, atau penggunaan USB.
- STEP 5 — Route Guard & Session Integration belum dimulai. Validasi sesi lintas role masih memerlukan endpoint Laravel yang belum tersedia.

## Tahap saat ini

Tahap 1 - Project Initialization selesai dan terverifikasi. Tahap 2 - Core Architecture: STEP 0 sampai STEP 7 selesai pada batas fondasi lokal. Atas persetujuan developer 2026-11-27, Flutter menambahkan client langsung untuk route Employee Laravel yang sudah diaudit. Integrasi tersebut hanya menyentuh Flutter, memakai fake adapter untuk verifikasi, dan tidak mengaktifkan pengiriman outbox ke attendance. Tidak ada source Laravel atau endpoint produksi yang diubah/dipanggil. Inactivity timeout Employee tujuh hari dan validasi sesi generik tetap belum didukung backend. Verifikasi authenticated live call masih menunggu sesi Employee valid.

Configuration migration follow-up (separate from Tahap 2): STEP 0–7 audit is recorded. `.env` loads before Riverpod startup; Dio receives the configured URL and timeouts; `INTERNET` is declared in main, and cleartext is enabled only in the debug manifest. The TECNO debug smoke test now receives the expected HTTP 401 for an unauthenticated GET. Production release readiness remains blocked because the current `.env` is development HTTP. Detail: `.project-manager/ENVIRONMENT_CONFIGURATION.md`.

### STEP 1 — Environment File Setup (2026-11-27)

- Dependency `flutter_dotenv 6.0.2` ditambahkan; dependency lain tidak diperbarui.
- Root `.env` provides `APP_ENV`, `API_BASE_URL`, and the three API timeout values; it is registered as a Flutter asset and ignored by Git.
- `flutter test test/core/config/dotenv_asset_test.dart --concurrency=1`: lulus; file asset aktual berhasil dimuat dan key yang diwajibkan terbaca.
- `AppConfig.load()` loads and validates the asset before `ProviderScope`; runtime configuration no longer uses compile-time defines.
- Android network policy was not changed in this migration step; HTTP debug/release separation remains for STEP 4.

### STEP 2 — AppConfig & startup migration (reviewed)

- Actual code already loads `flutter_dotenv` through `AppConfig`; `main()` awaits it before constructing Riverpod.
- AppConfig validates environment, absolute URL, production HTTPS, and positive timeout values. The root `.env` has all five required keys.

### STEP 3 — Consumer migration (2026-11-27)

- `ApiConfig.fromAppConfig` now forwards connect, send, and receive timeouts instead of silently using its local defaults.
- `ApiClient` continues to use a single configured Base URL, relative feature paths, token Secure Storage, and sanitized opt-in logs.
- A fake Dio adapter test verifies the development URL joins `/api/` and `/employee/profile` once and verifies the configured timeout values.
- No Laravel request or Android policy change was made.

### STEP 4 — Android debug network configuration (2026-11-27)

- Added `android:usesCleartextTraffic="true"` only to `android/app/src/debug/AndroidManifest.xml` and declared `INTERNET` in the main manifest for release HTTPS.
- `flutter build apk --debug` and `flutter build apk --release`: both lulus. Manifest merge confirms cleartext enabled only in debug; both variants have `INTERNET`, and release has no cleartext opt-in.
- Both APKs contain the `.env` asset. No request to Laravel was made.
- `flutter devices` found no Android device; runtime device launch was unavailable.

### STEP 5 — Configuration cleanup audit (2026-11-27)

- Final search found no compile-time environment reads or `--dart-define` consumers in application code; dotenv is read only in AppConfig.
- No runtime URL fallback or duplicate Base URL remains. `ApiConfig` no longer carries duplicate timeout defaults; it requires values forwarded from `AppConfig`. Test-only example hosts and relative endpoint paths are retained.
- `.env` is the only runtime environment file, ignored and untracked by Git. Historical handoff wording was clarified to distinguish the old compile-time state from current configuration.
- Removed the unused timeout defaults from `ApiConfig`; all constructors now require configured timeout values. Detailed findings are recorded in `ENVIRONMENT_CONFIGURATION.md`.

### STEP 6 — Testing and verification (2026-11-27)

- `dart format --output=none --set-exit-if-changed lib test integration_test`: lulus; 85 file, tanpa perubahan.
- `flutter analyze`: lulus, `No issues found!`.
- `flutter test --concurrency=1`: lulus, seluruh 98 test.
- `flutter build apk --debug`: lulus dalam 71,6 detik; APK final memuat asset `.env` dan lima key konfigurasi.
- Manifest merge debug mengonfirmasi `INTERNET`, target SDK 36, dan cleartext hanya pada debug. Tidak ada request Laravel.
- `flutter devices` tidak menemukan perangkat Android; uji runtime perangkat tidak tersedia.

## Update 2026-11-27 — Employee API calls

- Implementasi: `EmployeeApi` dan `employeeApiProvider` untuk profile, jadwal, riwayat presensi, check-in multipart, dan check-out.
- Test baru: `test/features/employee/employee_api_test.dart`; empat test fake adapter memeriksa route, Bearer header, query pagination/filter, resource envelope, multipart field, dan tidak ada retry.
- Endpoint check-in/check-out adalah panggilan langsung tanpa retry dan belum terhubung ke outbox karena kontrak idempotency/timestamp kejadian belum ada.
- Saat integrasi Employee dicatat, konfigurasi masih compile-time; itu adalah kondisi sebelum migrasi `.env` pada follow-up konfigurasi ini. Belum ada sesi Employee valid untuk test live authenticated.
- Smoke check baca-saja terdahulu ke route Employee profile menghasilkan HTTP 401 tanpa token. Ini mengonfirmasi route dan middleware terjangkau, bukan keberhasilan authenticated call; host terdahulu bukan konfigurasi runtime saat ini.
- Android terdeteksi pada pemeriksaan terakhir; connectivity integration test berhasil dijalankan pada TECNO LJ7 dengan akses ADB di luar sandbox. Test attachment STEP 4 masih belum diverifikasi.
- Backend tidak diubah. Working tree Laravel tetap harus diperlakukan sebagai perubahan developer yang sudah ada.

## Subtask

| Subtask                                | Status               | Catatan                                                                                                                                                                                                                                                             |
| -------------------------------------- | -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Audit environment dan scaffold         | Selesai              | Scaffold Flutter diperiksa dan dipertahankan.                                                                                                                                                                                                                       |
| Struktur folder                        | Selesai              | Modul mendatang memiliki README tanggung jawab; tidak ada file Dart kosong.                                                                                                                                                                                         |
| Dependency awal                        | Selesai              | `flutter_riverpod ^3.5.0`, `go_router ^18.1.4`, `flutter_lints ^6.0.0`.                                                                                                                                                                                             |
| Riverpod root dan dependency injection | Selesai              | `ProviderScope` di `main.dart`; router dan theme mode memakai provider sesuai tanggung jawab.                                                                                                                                                                       |
| Navigation registry dan shell          | Selesai              | Definisi route/nav terhubung; registry sample Employee terpisah dari workspace lain.                                                                                                                                                                                |
| Responsive dan orientation             | Selesai              | 600 dp shortest-side; phone portrait, tablet portrait/landscape.                                                                                                                                                                                                    |
| Design system dan preview              | Selesai              | Token, komponen dasar, theme terang/gelap, dan preview sementara tersedia.                                                                                                                                                                                          |
| Dokumentasi                            | Selesai              | Dokumen inti, local database, dan README ruang modul tersedia.                                                                                                                                                                                                      |
| Format/analyze/test/build              | Selesai untuk STEP 5 | Formatter bersih, analyze bersih setelah perbaikan tiga lint, 49 test lulus, connectivity integration test lulus pada TECNO LJ7, dan APK debug berhasil dibuat. Test attachment STEP 4 tetap belum terverifikasi.                                                   |
| Account Session                        | Selesai untuk STEP 6 | Riverpod SessionManager, validasi melalui repository abstraction, status pending sebelum validasi server, server user ID untuk authenticated, error saat validator belum tersedia, dan logout/expiry yang hanya menghapus access token. Tidak ada endpoint Laravel. |
| Outbox foreground integration          | Selesai untuk STEP 7 | Coordinator menyimpan event/outbox dan history pending sebelum pengiriman; menolak sesi stale dan memeriksa owner terkini per row; menangani receipt valid secara transaksi, 401/403/422, konektivitas dan app lifecycle. Dio transport produksi tetap unconfigured hingga kontrak backend dan pengikatan token ke owner diaudit/disetujui. |

## File utama

- `lib/main.dart`, `lib/app/app.dart`
- `lib/app/router/app_router.dart`
- `lib/app/navigation/`
- `lib/app/responsive/`
- `lib/shared/theme/`, `lib/shared/widgets/`
- `lib/features/foundation_preview/`
- `test/app/`, `test/widget_test.dart`
- STEP 7 menambah `lib/core/sync/` (transport, coordinator, atomic completion, foreground trigger, providers) dan `test/core/sync/`; mengubah SessionManager, outbox DAO/repository, app root, session/widget tests, serta dokumen `.project-manager/`.

## Environment

- Flutter 3.47.2 stable; Dart 3.13.2.
- Android SDK 36.0.0; platform android-35, android-36, android-36.1, android-37.0; build-tools 36.0.0.
- JDK 25.0.2 dari Android Studio; Gradle wrapper 9.3.1.
- Flutter Doctor: sebagian lisensi Android SDK belum diterima.
- TECNO LJ7 (serial `144042555V001563`), Android 16/API 36 terdeteksi dan digunakan untuk test Secure Storage dan SQLite.
- Flutter CLI memerlukan akses tulis ke SDK di luar workspace; perintah Flutter dijalankan dengan izin yang diberikan.

## Dependency dan batasan

Riverpod 3.5.0, GoRouter 18.1.4, Flutter Lints 6.0.0, `flutter_secure_storage 11.2.0`, `sqflite 2.4.6`, `path 1.9.1`, `path_provider 2.1.6`, `dio 5.11.1`, `connectivity_plus 7.3.2`, dan test-only `sqflite_common_ffi 2.4.7`.

STEP 7 tidak menambah atau mengubah dependency.

## Verifikasi

- RED awal: test responsive dan registry gagal karena modul belum dibuat, sebagaimana diharapkan.
- `dart format --output=none --set-exit-if-changed lib test`: lulus, 29 file, tidak ada perubahan format.
- `flutter analyze`: lulus, `No issues found!` (100 detik pada pemeriksaan terakhir).
- `flutter test`: lulus, seluruh 9 test. Mencakup mode theme terang/gelap, dialog, input, semua destination phone, klasifikasi, registry, phone 320 dp, dan tablet portrait/landscape.
- `flutter build apk --debug`: lulus; APK final berada di `build/app/outputs/flutter-apk/app-debug.apk` (51,2 detik setelah perubahan theme).
- Setelah STEP 2/3: seluruh 29 test lulus; `flutter analyze` tanpa issue; Android debug build lulus dengan secure storage. Secure Storage write/read/delete lulus pada TECNO LJ7.
- `dart format --output=none --set-exit-if-changed lib test`: lulus, 36 file, 0 berubah setelah format STEP 3.
- STEP 4: `flutter test test/core/storage/local/local_storage_test.dart` lulus (5 test); `flutter test` lulus (34 total); `flutter analyze` lulus (No issues found).
- `flutter test integration_test/local_storage_device_test.dart -d 144042555V001563`: test SQLite native lulus di TECNO LJ7; outbox bertahan setelah close/reopen dan terisolasi dari owner lain.
- Test tambahan attachment private path_provider di device belum terkonfirmasi: runner build/install berhasil, tetapi test terisolasi gagal dimulai karena Flutter VM Service connection timeout. `path_provider` belum benar-benar dipanggil; jangan anggap test ini lulus.
- Android APK debug dibangun dan dipasang oleh integration test runner. Gradle menampilkan warning native-access Java, tetapi build tidak gagal. Widget test merender phone dan tablet.
- STEP 5 (27 November 2026): `dart format --output=none --set-exit-if-changed lib test integration_test` lulus, 66 file diperiksa dan tidak berubah.
- `flutter analyze` awal menemukan tiga info `prefer_initializing_formals`; constructor `ApiInterceptor` diubah ke initializing formal dengan field tetap private. Run berikutnya lulus: `No issues found!`.
- `flutter test --concurrency=1` lulus, 49 test; output `All tests passed!`.
- `flutter test integration_test/network_connectivity_device_test.dart -d 144042555V001563` lulus pada TECNO LJ7: `connectivity_plus reads Android network interfaces`. Percobaan sandbox tanpa akses perangkat berhenti setelah lebih dari 10 menit tanpa output; pengulangan dengan akses perangkat berizin lulus.
- `flutter build apk --debug` lulus: `build/app/outputs/flutter-apk/app-debug.apk`. Build dengan akses Gradle berizin menyelesaikan `assembleDebug` dalam 137,6 detik.
- Tidak ada request ke Laravel dan tidak ada retry otomatis yang ditambahkan. URL, header, payload, dan token tidak dicatat ke log.
- Test attachment Android STEP 4 tetap belum terverifikasi karena VM Service timeout pada percobaan terdahulu; jangan anggap lulus.
- STEP 6 (27 November 2026): `dart format --output=none --set-exit-if-changed lib test integration_test` lulus, 72 file diperiksa dan tidak berubah; `flutter analyze` lulus tanpa issue.
- `flutter test test/core/session --concurrency=1` lulus, 20 test. `flutter test --concurrency=1` lulus, 69 test total.
- Test session memakai fake repository. Production `UnavailableSessionRepository` tidak mengirim request; token tersimpan tetap `error` sampai kontrak validasi backend tersedia. Tidak ada automatic retry atau aturan masa berlaku lokal.
- Test memastikan logout/expiry menghapus key access token saja dan mempertahankan outbox, attachment metadata, file, serta owner scoping.
- STEP 7: `flutter test test/core/sync --concurrency=1` lulus, 14 test. `flutter test --concurrency=1` lulus, 85 test total.
- `dart format --output=none --set-exit-if-changed lib test integration_test` lulus; 81 file diperiksa, 0 berubah. `flutter analyze` lulus (`No issues found!`).
- `flutter build apk --debug` final lulus; `build/app/outputs/flutter-apk/app-debug.apk` dibuat. Run final setelah owner/session guard selesai dalam 57,8 detik; Java memberi warning restricted native access tetapi build berhasil.
- Test STEP 7 memakai SQLite FFI, fake transport/repository, dan Dio fake adapter; tidak ada request Laravel. Android tidak terdeteksi (`flutter devices` hanya Windows/Chrome/Edge). Percobaan connectivity test di Chrome gagal dimulai karena Flutter belum mendukung web devices untuk integration tests; tidak ada test device yang diklaim lulus. Test Android ditunda.
- Tidak ada endpoint Laravel yang dipanggil atau file backend diubah. `outboxTransportProvider` production memakai `UnconfiguredOutboxTransport`; satu-satunya request test memakai fake Dio adapter.

## Catatan terbuka

- Sebagian lisensi Android SDK belum diterima. Build debug berhasil; lisensi tidak diubah atau diterima.
- Gradle/JDK menampilkan peringatan native-access saat build; build tetap berhasil.
- Application ID scaffold `com.example.warkop_ckb_mobile` dipertahankan dan memerlukan keputusan sebelum rilis.
- Build plugin memasang CMake 3.22.1 ke Android SDK lokal. `android:allowBackup="false"` menonaktifkan backup Android untuk semua app data; outbox/file lokal tidak dipulihkan. Detail di `.project-manager/SECURE_STORAGE.md` dan `.project-manager/LOCAL_DATABASE.md`.
- Laravel belum menyediakan kontrak event/receipt generik yang diaudit dan idempotency belum diverifikasi; UUID client saja tidak mencegah event ganda. Production outbox transport belum dikonfigurasi.
- Audit tambahan menemukan endpoint check-in/check-out Employee di working tree Laravel, tetapi keduanya tidak menerima idempotency key/client event ID maupun occurred_at, dan check-in mensyaratkan selfie multipart. Detail ada di `API_READINESS_REPORT.md`; endpoint belum aman untuk outbox resend.
- Sebelum transport event diaktifkan, kontrak harus mengikat request token dengan owner dan membuat account switch/logout aman terhadap request yang sedang berjalan. Saat ini provider production unconfigured, sehingga gap dispatch yang bergantung pada transport aktif tidak terjadi.
- Pada checkpoint Tahap 3 ini, inactivity Employee tujuh hari belum memiliki dukungan Laravel. Stage 5.1 kemudian mengganti kebijakan lokal menjadi expiry absolut 1.440 menit; jangan menganggap timestamp lokal sebagai validasi server.
- Belum ada coordinator kompensasi jika copy attachment berhasil tetapi pencatatan metadata gagal; workflow fitur perlu menangani skenario ini.

## Review akhir

Review STEP 7 menemukan expiry 401 stale dan caller unauthenticated yang bisa melihat pass aktif; keduanya diperbaiki dan regresi dites. Owner kini diverifikasi sebelum enqueue dan setiap row. Provider production tetap unconfigured. Sebelum endpoint diaktifkan, pembacaan token harus diikat/diserialisasi terhadap owner sampai request memakai Bearer token.

## Tahap berikutnya

### Tahap 2 - Core Architecture

| Step                                         | Status                             | Catatan                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| -------------------------------------------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| STEP 0 - Project & Git Audit                 | Audit selesai                      | Tidak ada source code yang diubah. Mayoritas file Flutter belum dilacak Git; Laravel memiliki perubahan lokal dan file Employee API untracked yang harus dipertahankan. `flutter --version` kemudian berhasil dijalankan di luar sandbox: Flutter 3.47.2, Dart 3.13.2.                                                                                                                                                                                                   |
| STEP 1 - Laravel API Readiness Audit         | Audit selesai; integrasi disetujui | Kontrak login/logout ada di Laravel working tree yang belum di-commit dan belum diverifikasi di deployment. Login expiry metadata dan endpoint validasi sesi generik belum ditemukan. Laporan: `.project-manager/API_READINESS_REPORT.md`.                                                                                                                                                                                                      |
| STEP 2 - Core Configuration & Error Handling | Selesai                            | Environment compile-time config, Riverpod config provider, exception hierarchy, HTTP error mapper, dan safe diagnostic fields dibuat. Tidak ada API request atau dependency baru. Seluruh 20 test lulus; `flutter analyze` tanpa issue.                                                                                                                                                                                                                                  |
| STEP 3 - Secure Storage                      | Selesai                            | Service/key/provider dan test CRUD dibuat. `flutter_secure_storage 11.2.0`; Android Auto Backup dinonaktifkan. 29 test lulus; runtime write/read/delete lulus pada TECNO LJ7. Detail: `.project-manager/SECURE_STORAGE.md`.                                                                                                                                                                                                                                              |
| STEP 4 - Local Database Foundation           | Selesai                            | SQLite v1, outbox/history, metadata attachment/private copy dan migration; 5 local test lulus, seluruh 34 test lulus, analyze bersih, native SQLite lulus di TECNO LJ7. Test path-provider attachment perlu verifikasi ulang. Detail: `.project-manager/LOCAL_DATABASE.md`.                                                                                                                                                                                              |
| STEP 5 - API Client & Network Connectivity   | Selesai; checkpoint                | Dio, token interceptor, error mapping, cancellation, multipart, no-retry, sanitized log, connectivity status/provider tersedia. Format, analyze, 49 test, connectivity integration test TECNO LJ7, dan Android debug build lulus. Tidak ada request Laravel. Test attachment STEP 4 belum terverifikasi. Handoff: `STEP5_HANDOFF.md`.                                                                                                                                    |
| STEP 6 - Session Manager                     | Selesai; checkpoint                | Riverpod AsyncNotifier dengan enam status, token startup hanya menuju pending validation, repository interface tanpa endpoint produksi tiruan, server user ID sebagai identitas authenticated. Validator produksi melaporkan unavailable; fake hanya untuk test. Logout/expiry tidak menghapus data offline. Format dan analyze bersih, 20 focused test dan 69 test total lulus. Tidak ada request Laravel atau kebijakan tujuh hari lokal. Handoff: `STEP6_HANDOFF.md`. |
| STEP 7 - Outbox Foundation Integration       | Selesai; checkpoint lokal          | Coordinator foreground, transport Dio berbasis kontrak eksplisit, provider production unconfigured, transaksi sukses history/outbox, 401/session expiry, 403/422 needs_review, retry pass hanya karena trigger foreground. Tidak ada request Laravel dan tidak ada retry background. Detail serta verification final: `STEP7_HANDOFF.md`. Backend contract dan inactivity timeout Employee tetap belum tersedia. |

STEP 5 mengubah `pubspec.yaml`, `pubspec.lock`, `lib/core/errors/app_exception.dart`, `lib/core/network/`, `test/core/network/`, dan menambah `integration_test/network_connectivity_device_test.dart`. Dokumentasi STEP 5: `.project-manager/API_CLIENT.md`, `.project-manager/NETWORK_CONNECTIVITY.md`, `.project-manager/STEP5_HANDOFF.md`, serta update `ERROR_HANDLING.md`, `CORE_ARCHITECTURE.md`, `ARCHITECTURE.md`, `PROJECT_BLUEPRINT.md`, `PROJECT_STATUS.md`, `ROADMAP.md`, `AGENT_RULES.md`, dan README network. Laravel tidak diubah; tidak ada request API.
