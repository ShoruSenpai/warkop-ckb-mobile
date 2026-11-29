# Auth Feature

STEP 2 menyediakan model identity, Employee profile, role representation, login DTO, dan `AuthenticationRepository` contract di `data/` dan `domain/`. STEP 3 menambahkan `ApiAuthenticationRepository`, provider Riverpod, `LoginController`, serta status submit dan error.

Request mengikuti kontrak Laravel yang diaudit: login memakai email/password dan `device_name`; mobile memakai installation UUID stabil. Repository menggunakan `ApiClient`, menyimpan access token di Secure Storage, dan menghapusnya setelah logout server sukses. Unit test memakai fake adapter; endpoint tidak dipanggil dalam test.

Login UI dan pemulihan sesi belum diimplementasikan. Jangan membuat fake login sebagai production behavior.

Laravel belum mengirim permission list atau metadata session expiry di login response. Role harus dibaca dari akun user; `EmployeeProfile.position` tidak menggantikan role.
