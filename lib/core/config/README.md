# Config

Konfigurasi runtime non-secret lintas fitur. `main()` memuat root `.env` melalui `AppConfig.load()` sebelum `ProviderScope` dibuat; `appConfigProvider` menyediakan konfigurasi tervalidasi. URL development saat ini adalah `http://192.168.0.7:8000/api/`. Jangan membaca dotenv di luar AppConfig atau menaruh credential di `.env`; asset tersebut dapat dibaca dari aplikasi terpasang. Detail: `.project-manager/ENVIRONMENT_CONFIGURATION.md`.
