# Architecture

## Pola modul

Struktur yang dituju untuk modul yang memiliki implementasi:

```text
feature_name/
├── data/         # datasources, models, repository implementations
├── domain/       # entities, repository contracts, use cases when needed
└── presentation/ # pages, widgets, viewmodels
```

Lapisan hanya ditambahkan ketika ada tanggung jawab nyata. Halaman mempresentasikan state; ViewModel kelak memegang logika presentasi; repository menjadi batas akses data. Jangan memanggil HTTP/database langsung dari widget.

## Kondisi Tahap 1

- Riverpod dipasang sebagai state management; `ProviderScope` membungkus root.
- `appRouterProvider` adalah provider dependency yang menyediakan GoRouter dan melepas router saat provider ditutup.
- Navigation registry menyatukan path, workspace, label, ikon, urutan, visibility, permission metadata, nama route, dan page builder.
- `WorkspaceShell` mempertahankan navigation renderer pada halaman tingkat utama. Route detail dapat melepas shell melalui metadata route.
- `FoundationPreviewPage` hanyalah halaman development preview dan bukan dashboard operasional.

## Aturan dependency

Provider untuk dependency statis; gunakan Notifier/AsyncNotifier saat suatu fitur benar-benar memiliki state yang berubah. Tidak ada provider state bisnis pada Tahap 1. Repository/use case dibuat per fitur saat dibutuhkan.

## Tahap 2 — Core Configuration & Error Handling

- Environment follow-up: `AppConfig` membaca `.env` yang telah dimuat di startup, memvalidasi URL dan timeout; fitur tidak membaca dotenv langsung.
- `appConfigProvider` dapat dioverride dalam test.
- `AppException` menyediakan pesan pengguna terpisah dari kode/status yang aman untuk log.
- `ApiErrorHandler` memetakan HTTP response tanpa bergantung pada Dio. Integrasi Dio, network connectivity, session, dan storage tetap mengikuti checkpoint masing-masing.

## Tahap 2 — Secure Storage

- `SecureStorageService` membungkus `flutter_secure_storage` 11.2.0; `SecureStorageKeys` saat ini hanya mendefinisikan access token.
- Plugin dan service disediakan melalui Riverpod provider yang dapat dioverride.
- Android Auto Backup dimatikan untuk menghindari ciphertext pulih tanpa key Keystore. Android options juga menonaktifkan silent reset dan mengaktifkan backup migrasi cipher.
- Unit test memakai in-memory fake; integration test write/read/delete sudah lulus pada TECNO LJ7 Android 16.

## Tahap 2 — Local Database

- `sqflite` menyediakan schema versi 1 dan jalur migrasi tanpa reset database. Unit test memakai `sqflite_common_ffi` dengan database temporary terisolasi.
- Outbox dan cache history memerlukan `owner_user_id` pada setiap query; pending lokal dipertahankan saat refresh server.
- Attachment disalin ke application support directory privat; SQLite hanya menyimpan metadata/path dan foreign key owner-aware ke outbox.
- Tidak ada API sync, retry worker, retention, atau cleanup otomatis pada STEP 4. Backend idempotency belum diverifikasi.
- `flutter test` mencakup seluruh suite; SQLite native lulus pada TECNO LJ7. Path-provider attachment runtime test masih perlu verifikasi ulang.

## Tahap 2 — API Client & Connectivity

- `ApiClient` memakai Dio; Base URL dan timeout berasal dari `AppConfig`, production memerlukan HTTPS, dan path absolut ditolak agar token tidak bocor ke host lain.
- Access token ditambahkan dari Secure Storage pada request. Tidak ada retry otomatis; request GET/POST/PUT/PATCH/DELETE dan multipart mendukung cancellation.
- Dio error dipetakan ke `AppException`; log sink hanya mendapat method, status, dan jenis error.
- `connectivity_plus` menandai ketersediaan interface, bukan keberhasilan akses internet. Hasil Dio menentukan konektivitas server.
- Fake adapter dan fake connectivity source dipakai dalam test. Belum ada request Laravel.

## Tahap 3 — Authentication dan route guard (STEP 5)

- `AuthenticationRepository` menangani kontrak login/logout Laravel dan Secure Storage; `LoginController` menghubungkan hasil login ke `SessionManager` setelah repository sukses.
- `SessionManager` satu-satunya pemilik Account Session. Router mendengarkan state session dan mengevaluasi ulang route guard, tanpa menaruh token di router atau widget.
- `RoleResolver` menjadi sumber pemetaan role ke workspace. Guard melindungi route yang tersedia; permission API tetap harus divalidasi Laravel.
- Session validator produksi belum tersedia. Token startup yang tersimpan tidak membuka workspace sampai sesi dikonfirmasi server. Metadata expiry/inactivity juga belum tersedia untuk offline policy.

## Tahap 3 — Workspace Resolver dan Shell (STEP 6)

- `WorkspaceResolver` mengubah role akun ke konfigurasi `WorkspaceConfiguration`: tipe shell, landing route, prefix route, registry role, fitur yang diketahui, dan permissions yang dibutuhkan bila kontraknya tersedia.
- `EmployeeStyleShell` mempertahankan NavigationRenderer responsive yang ada dan mendukung status offline. Employee, Admin, Owner menggunakan class shell yang sama; Admin/Owner memiliki landing entry tersendiri.
- `CashierShell` adalah kerangka terpisah dan hanya memiliki entry Standby. PIN shift serta POS tidak termasuk STEP 6.
- Navigation Registry untuk Admin, Owner, dan Cashier akan diintegrasikan pada STEP 7. Permission dan offline session tetap menunggu kontrak backend.

## Tahap 3 — Navigation Registry Integration (STEP 7)

- Router mengiterasi `NavigationRegistry.routesFor` untuk semua `WorkspaceRole`; nama route, lokasi, metadata navigation, shell usage, dan page builder berada dalam satu deklarasi route.
- Employee menu tetap tiga tujuan; detail page tersembunyi tidak ikut renderer. Admin/Owner memiliki entry route hidden tanpa daftar fitur buatan. Cashier registry hanya memiliki Standby route hidden dan tidak memiliki POS menu.
- `NavigationRenderer` tetap generik; visibilitas menu berasal dari metadata. Permission tidak ditebak atau dianggap telah ditegakkan oleh Flutter.

## Tahap 4 — UI libraries (STEP 2)

- `NavigationItem.icon` menyimpan `FaIconData`, sedangkan `NavigationRenderer` merender `FaIcon`; registrasi route/navigation tidak berubah.
- Komponen ikon bersama memakai Font Awesome. Foundation Preview memuat satu `fl_chart` line chart statis dengan label DEMO.
- Dependency tambahan tidak membuat state/data bisnis atau API dependency. Versi dan batas penggunaannya dicatat di `UI_LIBRARY_CATALOG.md`.

## Tahap 4 — Device/window classification (STEP 3)

- `WindowClass` memakai lebar window aktual dan memiliki compact/medium/expanded breakpoints pada 600/840 dp. Employee navigation renderer memakai bottom bar pada compact, rail selebihnya.
- `DeviceClassifier` menghitung orientation eligibility dari ukuran fisik display dan device pixel ratio. `OrientationManager` menerapkan policy pada Android/iOS serta menilai ulang setelah metrics changes.
- `FlutterView.displayFeatures`/`MediaQuery.displayFeatures` tetap menjadi sumber hinge/fold/cutout untuk adaptive layout STEP 4; komposisi hinge-safe belum termasuk STEP 3.

## Tahap 4 — Responsive layout primitives (STEP 4)

- `ResponsiveBuilder` memberi `WindowClass` untuk width terdekat yang bounded, dengan fallback ke view width ketika parent unbounded.
- `ResponsiveContainer`, `ResponsiveSpacing`, `ResponsiveGrid`, `AdaptivePanel`, dan `AdaptiveLayout` berbagi breakpoint yang sama. `AdaptiveLayout` stack di compact dan menjadi primary/side-panel row pada medium/expanded.
- `AdaptiveNavigationPlacement` menentukan bentuk navigasi dari window class; Navigation Registry tetap satu-satunya sumber destination. Responsive widgets tidak memiliki data bisnis atau API dependency.

## Tahap 4 — Responsive workspace shells (STEP 5)

- `EmployeeStyleShell` tetap satu untuk Employee/Admin/Owner. Navigation Registry memilih item per role; placement berubah dari bottom bar ke rail tanpa mengganti subtree halaman.
- `CashierShell` tetap Standby secara default. `CashierOrderEntryLayout` merupakan mode visual DEMO: compact/medium menu-first dengan cart overlay, expanded multi-panel. Tidak ada route bisnis, produk, transaksi, pembayaran, PIN, atau shift.
- Slot menu dipertahankan lintas perubahan kelas window. Cart dan data transaksi kelak harus hidup di Riverpod feature state, bukan di shell layout.

## Tahap 4 — Preview dan verifikasi akhir (STEP 6–7)

- `/employee/responsive-preview` didaftarkan sebagai development-only route pada Navigation Registry, tersembunyi dari menu, dan tidak dimasukkan AppRouter pada release build. Authentication dan role guard tetap aktif.
- Halaman menampilkan status window/display, Employee-style shell yang aktif, komposisi Cashier compact/expanded DEMO, Font Awesome, komponen global, dan chart DEMO. Tidak ada API call atau state operasional.
- Verifikasi akhir: 176 test lulus, analyze/format bersih, APK Android debug berhasil dibangun, dan integration orientation test lulus pada TECNO LJ7 Android 16/API 36. Foldable hanya simulasi; geometri hinge belum digunakan untuk membagi multi-pane workspace.
