# API Integration Gate

Tahap 1 tidak mengirim request dan tidak menghubungkan endpoint Laravel. Flutter hanya klien; Laravel tetap sumber kebenaran autentikasi, role, permission, PIN, jadwal, presensi/geofence, harga/diskon, stok, transaksi, dan pembayaran.

Sebelum menulis integrasi API pada tahap berikutnya:

1. Identifikasi fitur Flutter dan kebutuhan endpoint.
2. Temukan direktori Laravel yang diberikan developer. Jika tidak diketahui/akses tidak ada, laporkan dan jangan menebak lokasi.
3. Audit read-only route, controller, FormRequest, API Resource, middleware, autentikasi/permission, dan dependency database.
4. Catat method, parameter, format request/response aktual, auth/permission, readiness, dan gap.
5. Sampaikan laporan API readiness untuk ditinjau.
6. Berhenti sebelum mengubah atau menulis integrasi sampai developer menyetujui.

Jangan membuat login produksi, mock endpoint yang dianggap nyata, respons yang diasumsikan, atau mengubah proyek Laravel.
# Stage 5.4 attendance contract

Read-only Laravel audit verified `POST /api/employee/attendances/check-in` and `GET /api/employee/attendances/{attendance}` in `routes/api/v1/employee.php`. Both are inside the existing Sanctum and Employee-role route middleware.

Check-in multipart fields are `selfie_image`, `latitude`, and `longitude`. GPS accuracy is not accepted by the current Laravel Form Request. Laravel validates geofence and photo, watermarks server-side, writes the final WebP to R2, persists attendance, and returns the attendance resource. Flutter uses the existing Dio client and token interceptor; it does not contain R2 credentials. No idempotency support was found, so uncertain POST outcomes require a GET status check and never trigger automatic retry.
