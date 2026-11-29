# Offline Storage Plan

Fondasi local storage sekarang tersedia melalui STEP 4 Tahap 2. Dokumen ini mempertahankan urutan sinkronisasi tahap berikutnya; API client/outbox sender belum dibuat.

## Kandidat dan kepemilikan data

- SQLite `sqflite` versi 1 menyimpan antrean lokal sementara dan metadata minimum, bukan salinan seluruh server. Implementasi: `.project-manager/LOCAL_DATABASE.md`.
- Outbox generik menyimpan event, payload, status, owner user ID, waktu, dan unique event ID/idempotency key.
- AttachmentStorage menyalin file ke app-private storage; SQLite menyimpan path/metadata, bukan binary.
- Laravel tetap sumber kebenaran dan tujuan sinkronisasi.
- Outbox generik tidak berarti presensi Employee boleh dicatat offline. Check-in/check-out tetap memerlukan koneksi; endpoint backend yang diaudit belum menyediakan kontrak idempotency/receipt untuk resend. Tidak ada implementasi fitur Employee saat ini yang menambahkan presensi ke outbox.
- Developer menetapkan bahwa hanya API GET yang boleh disimpan untuk baca offline; semua metode selain GET harus mencapai server. Cashier mempunyai kebijakan pengecualian tersendiri yang akan ditentukan kemudian.
- Fondasi cache GET Employee kini menyimpan hasil sukses berdasarkan owner akun dan request path/query, termasuk respons kosong; fallback hanya pada network failure/timeout. Profile, schedule, dan attendance GET tersedia melalui `EmployeeReadRepository`. Non-GET tidak menggunakan cache/outbox.
- Cache tidak memvalidasi sesi. Startup offline tetap fail-closed sampai ada expiry/validasi server; data cache tidak boleh dibuka jika akun tidak authenticated atau request mendapat 401/403. Lihat `EMPLOYEE_READ_CACHE.md`.
- Cashier offline POS hanya setelah server mengonfirmasi shift aktif; Flutter belum mempunyai model/kontrak shift tersebut.

## Outbox lifecycle

1. Bentuk aktivitas dan event ID.
2. Simpan sebagai pending secara lokal sebelum mencoba kirim.
3. Kirim ke Laravel dengan kunci idempotensi yang disepakati API. Backend belum terverifikasi mendukung kunci tersebut.
4. Tandai synced hanya setelah konfirmasi server.
5. Kegagalan jaringan tetap pending dan dapat dicoba ulang.
6. Failed harus memiliki klasifikasi dan kebijakan penanganan; jangan dibuang tanpa aturan.

## Retensi dan cleanup

Belum ada retention period. Jangan hapus pending atau attachment. Tidak ada cleanup otomatis. Data synced dan failed hanya dapat dibersihkan setelah kebijakan retensi disetujui; cleanup kelak harus konsisten antara record dan file serta dapat diaudit.
