# Project Blueprint

## Arsitektur

Gunakan Feature-First + MVVM + Repository Pattern. Presentation menampung halaman, widget fitur, dan ViewModel; Domain menampung entity, kontrak repository, serta use case saat dibutuhkan; Data menampung model, datasource, dan implementasi repository. Layer dibuat saat ada fitur yang memerlukannya, bukan sebagai file kosong.

Riverpod adalah satu-satunya state-management standar. `ProviderScope` berada di root; provider ditempatkan sesuai tanggung jawab. GoRouter membuat route dari `WorkspaceRouteDefinition` pada navigation registry. Metadata workspace dan navigasi berada di satu definisi route.

Fondasi Tahap 2 dibangun bertahap. Sebagai tindak lanjut konfigurasi, satu asset `.env` dibaca oleh `AppConfig` sebelum Riverpod dibuat. `AppException` memisahkan pesan pengguna dari metadata diagnosis yang aman.

Local storage STEP 4 memakai `sqflite` untuk outbox dan history cache terikat ke server `owner_user_id`; attachment binary berada di application support directory privat dan metadata terkait dengan outbox. Detail schema/migration ada di `LOCAL_DATABASE.md`. Tidak ada sync worker, cleanup, atau retention policy; backend idempotency belum dikonfirmasi.

STEP 5 menyediakan Dio client dengan Base URL dan timeout dari `AppConfig`, token dari Secure Storage, error mapping dan sanitized logging. `connectivity_plus` hanya mengindikasi interface; tidak membuktikan internet/server tersedia.

## Tahap 3 — status routing

STEP 0–6 telah dikerjakan bertahap. SessionManager tetap menjadi pemilik session; WorkspaceResolver memakai RoleResolver lalu menghasilkan Employee-style atau Cashier configuration. Router memproteksi route dan shell memisahkan Cashier dari Employee/Admin/Owner. Login baru memerlukan respons Laravel; token startup tanpa endpoint validasi tidak membuka workspace. Admin/Owner permission serta offline expiry belum tersedia dari backend dan tidak diasumsikan.

Token sesi disimpan melalui `SecureStorageService` dan `flutter_secure_storage`, bukan file preferences atau SQLite. Secure storage tidak menyimpan password, PIN, profile, maupun payload bisnis.

## Workspace

- Employee: contoh registry Home, Presensi, Profile. Tahap 1 hanya menampilkan preview navigasi generik.
- Cashier: ruang modul disiapkan; akun kasir dan employee bertugas akan dipisahkan pada tahap fitur.
- Admin dan Owner: ruang modul terpisah dengan kerangka yang dapat berbagi UI, tanpa fitur akses atau pemantauan pada Tahap 1.

## Responsive

Klasifikasi layout memakai lebar window aktual: compact `<600 dp`, medium `600–839 dp`, expanded `≥840 dp`. Eligibility orientasi dipisah dan dihitung dari smallest physical display side dalam logical dp; display di bawah 600 dp meminta portrait, display lebih lebar mengizinkan portrait/landscape sesuai dukungan platform. Navigation placement menggunakan bottom bar pada compact dan rail pada medium/expanded. Metrics changes memicu evaluasi ulang; jangan mengklasifikasikan device dari merek/model atau window width untuk menetapkan orientation eligibility.

## Design

Referensi yang tersedia: `reference/Screenshot 2026-11-25 192449.png`. Referensi menonjolkan cobalt, permukaan putih, latar biru pucat, hierarki judul tegas, dan kartu dengan radius bertingkat. Tema tahap awal mengambil isyarat warna dan hierarki tersebut, tanpa membawa konten atau alur Employee ke halaman preview.

Keputusan yang belum diberikan developer: font brand khusus dan spesifikasi visual tablet lengkap. Tahap 1 memakai font sistem Flutter dan menetapkan token minimum yang mudah disesuaikan.

## Integrasi dan data

Tidak ada request HTTP atau konfigurasi endpoint. Tahap API menunggu audit Laravel read-only dan persetujuan developer sebagaimana dirinci di `API_INTEGRATION_GATE.md`. Desain outbox, retensi, dan file privat dicatat di `OFFLINE_STORAGE_PLAN.md`; tidak ada dependency penyimpanan offline diinstal pada Tahap 1.

## Tahap 4 — checkpoint aktual

STEP 0–7 selesai. Screenshot reference hanya acuan warna/style. Font Awesome digunakan melalui `FaIconData`/`FaIcon`; fl_chart hanya digunakan di chart preview berlabel DEMO. Window class, orientation manager, shared responsive primitives, Employee-style/Cashier DEMO shells, dan debug-only responsive preview sudah diverifikasi. Final check: 176 Flutter tests, analyze bersih, format 131 file, Android debug build, dan TECNO LJ7 Android 16 compact portrait integration test lulus. Foldable hanya diuji melalui simulasi; hinge-safe composition dicatat untuk workspace multi-pane. Lihat `STAGE_4_CHECKLIST.md` dan `RESPONSIVE_PREVIEW.md`.
