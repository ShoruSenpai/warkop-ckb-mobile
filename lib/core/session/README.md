# Session

`SessionManager` menyediakan status sesi melalui Riverpod. Saat startup, manager membaca access token dari secure storage. Token yang tidak kosong mengubah status ke `pendingValidation`; hanya `SessionRepository` yang dapat memvalidasi sesi dan memberi server user ID.

## Batas validasi

Laravel belum menyediakan kontrak validasi sesi generik. Karena itu repository produksi menyatakan validasi belum tersedia dan tidak mengirim request. Test dapat mengganti repository dengan fake. Jangan menganggap token valid dari keberadaannya, mendekode masa berlaku lokal, atau membuat endpoint tiruan untuk produksi.

## Status dan data lokal

Status yang tersedia: `initializing`, `unauthenticated`, `pendingValidation`, `authenticated`, `expired`, dan `error`. Hanya sesi authenticated yang menyimpan server user ID; state tidak menyimpan access token. Jika validasi gagal, token tetap tersimpan tetapi sesi tidak dianggap authenticated.

Logout dan expiry dari server hanya menghapus `SecureStorageKeys.accessToken`. Proses ini tidak menghapus SQLite, outbox, history, metadata attachment, atau file attachment. Data lokal tetap scoped dengan `owner_user_id` dari server; data akun tidak digabungkan.

Tidak ada kebijakan sesi per role, masa berlaku tujuh hari lokal, perpanjangan saat offline, refresh token, retry otomatis, atau endpoint login/logout. Inactivity timeout Employee tetap keputusan server.
