# Network

Fondasi Dio dan connectivity berada di sini. `ApiClient` menerima path relatif terhadap `API_BASE_URL`, mengambil Bearer token dari secure storage melalui Riverpod, memetakan error, menyediakan cancellation dan multipart, serta tidak mengulang request otomatis.

Connectivity hanya menandai interface jaringan. Hasil request Dio menentukan apakah server benar-benar bisa dijangkau. Tidak ada endpoint Laravel yang dipanggil di STEP 5.

Dokumentasi: `.project-manager/API_CLIENT.md` dan `.project-manager/NETWORK_CONNECTIVITY.md`.
