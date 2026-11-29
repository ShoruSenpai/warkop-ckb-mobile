# Role dan Workspace

Empat role akun tidak berarti empat kerangka workspace. `RoleResolver` memetakan Employee, Admin, dan Owner ke Employee-style; Cashier memakai Cashier workspace. Registrasi menu per role tetap dapat berbeda di Navigation Registry.

- **Employee:** nantinya Home, Presensi, Profile. Registry contoh tahap ini hanya menunjukkan metadata nav dan placeholder preview; tidak ada data atau alur absensi.
- **Cashier:** setelah login masuk ke Rest/Standby. Employee yang sedang bertugas mengisi PIN dan jadwal/identitasnya diverifikasi server Laravel sebelum POS. Akun Cashier dan employee bertugas adalah entitas berbeda.
- **Admin:** memakai Employee-style shell dengan konfigurasi fitur/menu Admin yang akan ditetapkan pada langkah berikutnya.
- **Owner:** memakai Employee-style shell dengan konfigurasi fitur/menu Owner yang akan ditetapkan pada langkah berikutnya.

Role hanya bersumber dari `users.role`; jabatan `employees.position` tidak mengubah role. Unknown role tidak memperoleh workspace. Client tidak menjadi sumber kebenaran permission. STEP 5 menambahkan route guard Flutter yang memakai resolver dan tidak menggantikan authorization Laravel. Session startup dengan token tersimpan tetap tidak authenticated jika Laravel belum mengonfirmasi identitas.

STEP 6 menyediakan dua shell. Employee, Admin, Owner menggunakan `EmployeeStyleShell`; Admin dan Owner mempunyai landing route terpisah serta registry role masing-masing. Employee tetap memiliki Home, Presensi, Profile. Fitur Admin/Owner belum ditentukan dan tidak dibuka melalui tebakan. Cashier menggunakan `CashierShell` dan landing Rest / Standby; belum ada shift, PIN, atau POS. Rincian konfigurasi tercatat di `WORKSPACE_RESOLUTION.md`.

STEP 8 audit belum dapat mengaktifkan offline workspace: token startup tidak mempunyai expiry server yang dapat diverifikasi, cache GET Employee belum tersedia, dan active shift Cashier belum dikonfirmasi server di Flutter. Aplikasi tetap fail-closed saat startup validator tidak tersedia. Detail `OFFLINE_ACCESS_POLICY.md`.
