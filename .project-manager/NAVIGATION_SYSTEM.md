# Navigation System

GoRouter membuat route dari `WorkspaceRouteDefinition` pada `NavigationRegistry`. Definisi itu memuat `NavigationItem` yang menyimpan path, label, icon, urutan, workspace, status tampil, dan permission metadata opsional. Page builder dan nama route tersimpan bersama sehingga route dan nav tidak didaftarkan dua kali.

`NavigationRegistry.visibleFor(workspace)` mengambil dan mengurutkan item untuk satu workspace. `NavigationRenderer` hanya menerima metadata; renderer tidak memiliki daftar halaman. `AdaptiveNavigationPlacement` memilih bottom bar untuk window compact dan navigation rail untuk window medium/expanded. `EmployeeStyleShell` mempertahankan renderer pada route utama. Route dengan `useWorkspaceShell: false` dibuka tanpa shell.

Tahap 1 mengisi registry contoh Employee (Home, Presensi, Profile) untuk membuktikan mekanisme. Item detail tersembunyi menguji bahwa sebuah route tidak harus menjadi navigasi utama. Registry Cashier/Admin/Owner disediakan sebagai batas workspace kosong; navigasi operasional belum ditentukan.

STEP 5 menambahkan route guard yang membatasi route berdasarkan konfigurasi role workspace. STEP 6 menambahkan EmployeeStyleShell bersama untuk Employee/Admin/Owner dan CashierShell terpisah. STEP 7 mengisi registry dengan entry route tersembunyi untuk Admin, Owner, dan Cashier Standby; item tersebut tetap tercatat bersama route tetapi tidak muncul sebagai menu karena fitur operasional belum ditetapkan. Router membangun semua workspace route dari `NavigationRegistry.routesFor`, dan renderer hanya membaca item visible dari registry. Employee tetap memiliki tiga item Home, Presensi, Profile; halaman detail terdaftar tetapi tersembunyi. Cashier tidak memiliki menu POS.

`NavigationItem.requiredPermission` tetap metadata opsional. Belum ada permission server yang terkonfirmasi, sehingga tidak ada requirement permission yang dikarang. Visibility navigasi bukan kontrol akses; Laravel tetap harus melakukan authorization setiap request.

STEP 7 verification: registry, router/widget, resolver, responsive shell, dan route visibility tests lulus sebagai bagian dari 154 test penuh. `flutter analyze`, format check (111 file), dan Android debug APK build lulus. Tidak ada endpoint yang dipanggil.

Tahap 4 STEP 2 mengganti metadata ikon dari `IconData` Material menjadi `FaIconData` Font Awesome. `NavigationRenderer` membangun `FaIcon` pada bottom bar dan rail; path, label, urutan, visibility, role, dan route registry tetap sama. Test shell memverifikasi tiga ikon Employee dirender.

Tahap 4 STEP 5 memakai registry yang sama pada Employee-style shell untuk semua role dengan konfigurasi item masing-masing. Cashier Standby tetap tidak menampilkan Employee navigation. Placeholder order-entry DEMO tidak menambahkan item navigation atau route bisnis.

Tahap 4 STEP 6 menambahkan `/employee/responsive-preview` sebagai `developmentOnly` route pada registry. Route tidak tampil pada menu dan AppRouter mengecualikannya dari release build; pada debug, authentication dan role guard tetap membatasi akses ke Employee. Route tersebut bukan dashboard produksi dan tidak menambah workspace destinations.
