# Secure Storage

`SecureStorageService` membungkus `flutter_secure_storage` untuk read/write/delete/deleteAll. Access token memakai key `SecureStorageKeys.accessToken`. Installation UUID memakai `SecureStorageKeys.installationId`; nilainya adalah identifier acak instalasi, bukan kredensial. Password, PIN, refresh token yang tidak disediakan backend, profile, dan payload bisnis tidak disimpan di sini. Provider dapat dioverride untuk test.

Android memakai default cipher plugin, backup aplikasi dinonaktifkan karena Android Auto Backup dapat memulihkan ciphertext tanpa kunci Android Keystore. Opsi Android mempertahankan nilai saat terjadi error (`resetOnError: false`) dan mengaktifkan perlindungan migrasi (`migrateWithBackup: true`). Detail dan dampak backup: `.project-manager/SECURE_STORAGE.md`.
