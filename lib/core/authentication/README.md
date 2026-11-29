# Authentication Core

Authentication repository contract dan model identity berada di `features/auth/`, karena kontrak tersebut khusus alur auth. `SessionManager` yang sudah ada tetap menjadi satu-satunya pemilik Account Session lintas aplikasi.

STEP 2 belum menghubungkan login ke API, Secure Storage, atau SessionManager. Jangan membuat session manager kedua. Route guard dan pemulihan sesi menunggu checkpoint berikutnya dan dukungan validasi server.
