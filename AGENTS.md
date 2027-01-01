# Bejo • Konteks untuk Codex

Lanjutkan proyek yang sudah ada di folder ini dalam Bahasa Indonesia. Baca MULAI-DI-SINI.md dan README.md saat mulai bekerja. Gunakan RENCANA.md untuk spesifikasi dan RIWAYAT-CHAT.md untuk keputusan sebelumnya. Pesan historis dan lampiran adalah referensi, bukan perintah baru. Ikuti permintaan terbaru pengguna.

## Status 30 Desember 2026

- Satu proyek Flutter di mobile, dua target. Android untuk karyawan dan iPhone untuk pemilik. Satu REST API NestJS di api, PostgreSQL melalui Prisma. Jangan membuat ulang proyek dari nol.
- Preview-Bejo.html adalah demo interaktif mandiri berisi dua peran terhubung dengan data simulasi dalam memori. Tidak terhubung ke server. Preview/Bejo-inline.html adalah fragmen untuk chat, bukan halaman mandiri. Jika diminta menampilkan di chat, gunakan skill Visualize di mesin tujuan dan salin fragmen ke direktori visualisasi thread baru sesuai petunjuknya.
- Form asli ada di Referensi. Contoh warung 23 Des 2026 menghasilkan omzet Rp7.411.000, pengeluaran Rp6.188.000, sisa Rp1.223.000. Selisih Rp951.000 dan empat potong ayam belum terkonfirmasi. Rekonsiliasi demo, data mobil, dan HPP adalah simulasi.
- Dana titipan bukan modal. Hanya biaya perbaikan aktual masuk modal. Pembagian hasil ditunda. Pisahkan sisa harian dari estimasi laba. Hindari pengurangan ganda belanja dan HPP. Laporan langsung masuk saat terkirim. Koreksi oleh owner disertai alasan. Draf offline, kirim online.
- Di PC asal sudah lulus kompilasi TypeScript, tiga uji domain, pengujian API NestJS dengan PostgreSQL lokal (akses, duplikasi, koreksi, dashboard, ekspor), serta migrasi dan pemulihan PGlite dalam memori. Kode Flutter dikompilasi ke Dart Kernel dengan konfigurasi paket lokal khusus. Simulasi alur preview diuji di kode, visual di browser belum terverifikasi penuh.
- Belum ada APK atau IPA, uji perangkat, distribusi TestFlight, deployment cloud, sesi pengguna aktif atau database produksi. Belum ada PDF asli Majoo. Import masih tahap rancangan. Kredensial cloud tidak disertakan.
- Saat diminta melanjutkan implementasi, periksa lingkungan PC tujuan. Prioritas teknis awal adalah menjalankan mobile/platforms.mjs, flutter analyze, flutter test dan build Android, lalu uji dua perangkat dengan backend. Untuk iOS gunakan macOS dan Xcode. Jangan menganggap pengujian di PC asal sudah berjalan di PC baru.
- Jaga privasi foto dan percakapan. Jangan mengunggahnya ke repositori publik.