# Local Storage

STEP 4 menyediakan SQLite versi 1, repository outbox, cache history lokal, serta penyimpanan attachment di direktori privat aplikasi.

- `database/`: membuka satu database aplikasi dan migrasi versi.
- `outbox/`: payload sementara yang terikat ke `owner_user_id` dan menyimpan idempotency key stabil.
- `history/`: cache lokal berdasarkan pemilik dan jenis resource; server refresh tidak menghapus data pending.
- `attachments/`: salinan file privat dan metadata SQLite yang terhubung ke outbox.
- `providers/`: dependency Riverpod untuk database dan repository.

Belum ada pengiriman, retry, sinkronisasi, retensi, atau cleanup otomatis. Baca `.project-manager/LOCAL_DATABASE.md` sebelum menambah tabel atau migrasi.
