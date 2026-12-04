## Tahap 1 — Project Initialization

- Membuat project Flutter, dependency awal, struktur folder, theme, konfigurasi, dan bootstrap.
  Fondasi

## Tahap 2 — Core Architecture

- API client, secure storage, database lokal, session manager, state management, dan error handling.

## Tahap 3 — Routing & Workspace

- Authentication flow, role resolver, route guard, workspace resolver, dan navigation registry.

## Tahap 4 — Responsive Framework

- Mobile portrait, tablet portrait, tablet landscape, dan responsive navigation.

## Tahap 5 — Employee Workspace

- Home, Presensi, Profile, serta alur presensi bertahap.

  ### Stage 5.1 — Authentication & Session

- Selesai

  ### Stage 5.2 — Employee Workspace

- Selesai

  ### Stage 5.3 — Offline Handling & Finalization

- Berikutnya

## Tahap 6 — Cashier Workspace

- Standby, input PIN karyawan, dashboard POS, dan navigasi kasir.

Stage 6.0 — API Contract Audit
Langkah pertama

Audit ulang kontrak Laravel, pastikan endpoint yang sudah kamu siapkan terbaca dan terverifikasi. Tidak ada implementasi.

Stage 6.1 — Terminal & Shift

Terminal authorization, logout dengan verifikasi Owner/Admin, Standby, PIN pegawai, start shift, dan close shift.

Stage 6.2 — Online Ordering POS
Prioritas utama

Katalog, kategori, varian, diskon, keranjang, review pesanan, pembayaran, konfirmasi, dan penyimpanan transaksi ke Laravel.

Stage 6.3 — Thermal Printer
Prioritas kedua

Koneksi Algoo AT-58XA, konfigurasi kertas, ESC/POS, cetak struk, cetak ulang, status printer, dan pilihan tanpa printer.

Stage 6.4 — Offline Order & Manual Sync
Dikerjakan terakhir

SQLite order snapshot, pending orders, riwayat lokal, idempotency untuk sync, dan sinkronisasi manual setelah internet tersedia.

## Tahap 7 — Data & Offline

- Cache, draft, local database, dan synchronization.

## Tahap 8 — API Integration

- Integrasi endpoint Laravel, validasi respons, error handling, dan pengujian end-to-end.
