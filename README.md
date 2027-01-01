## Branch demo-offline

Aplikasi langsung membuka dashboard pemilik. Tekan **Demo** untuk berpindah ke Sari (warung), Bima (showroom), atau kembali ke pemilik. Semua peran berbagi simulasi di perangkat yang sama. Tutup kas hari ini sengaja kosong untuk latihan. Transaksi, foto, dan draf hanya ada dalam memori hingga proses aplikasi berakhir. Berkas PDF atau Excel yang dibagikan tetap ada di tujuan ekspor.

Jalankan `flutter pub get` dan `flutter run` dari `mobile`. Untuk iOS gunakan workflow Codemagic **Bejo Demo Offline - unsigned IPA** di branch ini. Hasilnya `Bejo-Demo.ipa`. Aplikasi tidak membutuhkan server, akun, atau konfigurasi API. Bagian berikut menjelaskan versi utama yang terhubung ke server.

---

# Bejo • Showroom dan warung

Kode sumber MVP untuk satu pemilik, beberapa cabang, dan akun karyawan per cabang. Android membuka Bejo Staff, iOS membuka Bejo Owner. Kedua target dibangun dari satu proyek Flutter. Tidak ada akun atau layanan cloud yang diaktifkan oleh paket ini.

## Menjalankan server

1. Siapkan Docker Compose. Salin `.env.example` menjadi `.env`. Isi DB_PASSWORD dengan nilai acak alfanumerik yang panjang dan OWNER_PASSWORD dengan sandi unik minimal 10 karakter. Jangan memasukkan .env ke Git.
2. Khusus percobaan dengan database kosong, isi DEMO_PASSWORD agar tersedia pengguna `ayam` dan `mobil`. Kosongkan untuk instalasi operasional. Seed hanya berjalan saat tabel Entry kosong. Mengubah variabel sesudahnya tidak mengubah kata sandi akun yang sudah ada.
3. Dari folder utama jalankan `docker compose up -d --build`. Periksa `docker compose logs api`. Swagger ada di http://127.0.0.1:3000/docs. API hanya dipublikasikan di loopback. Gunakan reverse proxy HTTPS dan URL yang dapat dijangkau HP sebelum mencoba dari perangkat. Jangan memakai data sungguhan melalui HTTP.
4. Untuk PostgreSQL terkelola, jalankan image api terpisah dengan HOST=0.0.0.0 dan DATABASE_URL milik server terkelola dengan TLS. Jalankan satu replika untuk seed pertama. Lindungi dokumentasi API dan batasi ukuran serta laju permintaan pada proxy.
5. Alternatif Node 24 dengan PostgreSQL 17 sendiri, di direktori api dengan variabel lingkungan yang sama sudah diekspor, jalankan `npm ci`, `npx prisma generate`, `npx prisma migrate deploy`, dan `npm start`.

## Membuat kedua aplikasi

Gunakan Flutter stable dengan Dart 3.8 atau lebih baru, Node 24, dan Android SDK. Untuk iPhone gunakan Mac dengan Xcode dan CocoaPods. Di folder mobile jalankan perintah berikut.

```sh
node platforms.mjs
flutter analyze
flutter test
flutter build apk --debug --dart-define=API=https://api.example.org/v1
flutter build ios --debug --no-codesign --dart-define=API=https://api.example.org/v1
```

Ganti domain dengan alamat API sendiri. Skrip membuat folder android dan ios dari template Flutter terpasang, menambahkan izin jaringan, menonaktifkan backup Android, menambahkan keterangan akses galeri iOS dan menjalankan pub get. Simpan pubspec.lock yang dihasilkan sesudah build berhasil. APK debug ada di build/app/outputs/flutter-apk. Build tanpa tanda tangan iOS hanya untuk pemeriksaan kompilasi. Untuk TestFlight, pilih Apple Team, sesuaikan bundle ID, siapkan signing dan jalankan flutter build ipa dengan definisi API yang sama. Gunakan signing key sendiri sebelum distribusi Android.

## Memulai operasional

- Masuk sebagai `owner` di iPhone. Di Akun, atur cabang, akun staf, menu, satuan, harga jual, HPP dan tanggal efektif. Daftar 14 menu pertama ada di Warung Ayam. Harga dan HPP sengaja belum diisi. Cabang baru memerlukan menu sendiri.
- Android menampilkan transaksi sesuai cabang akun. Masuk online sekali dan tunggu data tersinkron. Simpan draf sebelum menutup atau keluar dari formulir. Draf lokal disimpan per akun dan transaksi, satu draf baru per jenis per cabang. Untuk melanjutkan, buka lagi formulir yang sama. Keluar tidak menghapus draf. Sesi berlaku tujuh hari. Perangkat sebaiknya memiliki kunci layar dan dipakai satu orang.
- Gunakan Rupiah penuh dan jumlah satuan bulat. Bahan pecahan dapat dicatat dalam gram atau mililiter. Sisa terakhir mengisi stok sebelumnya sebagai nilai awal. Periksa stok awal bila tanggal diganti. Penyesuaian bertanda positif menambah persediaan. Stok dengan satuan berbeda dari penjualan diperiksa manual.
- Masukkan penjualan kotor per menu. Masukkan diskon terpisah dan pembayaran setelah diskon sebelum biaya platform. Biaya platform masuk pengeluaran satu kali. Tandai pengeluaran operasional hanya untuk biaya di luar HPP. Konsumsi dan kerusakan dibebankan sesuai HPP. Selisih yang belum dapat dipetakan ke penjualan menyebabkan estimasi laba belum lengkap. Penyesuaian stok manual tidak otomatis dinilai sebagai kerugian.
- Catat pembelian kendaraan dulu, lalu buka kendaraan untuk menambah deposit dan perbaikan. Gunakan Pengembalian untuk sisa titipan. Staf mengikuti urutan status dan mengosongkan saldo sebelum terjual. Pemilik dapat mengoreksi transaksi dengan alasan. Nilai stok dan deposit di dashboard adalah kondisi sekarang. Filter periode berlaku untuk transaksi terjual dan tutup kas.
- Laporan langsung masuk rekap. Tarik layar untuk memuat ulang. Beranda pemilik memeriksa data tiap 30 detik saat terbuka. Di tab Laporan, ekspor rekap periode atau tinjau aktivitas. Pilih periode sesuai tanggal contoh. Periode gabungan memakai WIB, filter cabang menggunakan zona cabang.
- Untuk memperbaiki HPP laporan lama, ubah harga efektif, lalu buka laporan dan centang hitung ulang HPP dengan alasan. Tanpa opsi itu HPP lama dipertahankan.

## Layanan opsional

- Foto dari galeri memerlukan bucket privat S3. Atur S3_BUCKET, AWS_REGION dan kredensial terbatas atau role server. Isi S3_ENDPOINT untuk layanan kompatibel. URL unduhan berlaku 120 detik. Tanpa konfigurasi gunakan formulir tanpa lampiran. Sebelum produksi tambahkan pemindaian berkas, kebijakan retensi dan backup objek.
- Untuk push iPhone, tambahkan GoogleService-Info.plist ke target Runner, aktifkan Push Notifications dan Remote notifications, hubungkan kunci APNs ke Firebase. Mount kredensial Firebase Admin ke kontainer secara read-only dan isi GOOGLE_APPLICATION_CREDENTIALS dengan path di kontainer. Tambahkan --dart-define=PUSH=true saat build. Untuk sesi aktif pemilik, notifikasi dikirim saat transaksi tersimpan. Tanpa kredensial gunakan penyegaran dashboard.
- Impor Majoo belum aktif. GET /v1/imports/majoo hanya mengembalikan status dan daftar kolom. Tahap berikutnya membutuhkan PDF asli, pengujian ekstraksi tabel/OCR, pemetaan nama menu, pratinjau dan deteksi duplikasi berkas. Saat ini isi secara manual.

## Pengujian dan rilis

- Di api jalankan npm test. Jalankan node verify-db.cjs untuk menguji migrasi dan pemulihan di PGlite dalam memori. Uji formulir memakai satu baris ayam serta subtotal gabungan menu lain sebagai fixture. Uji terpisah memeriksa HPP, konsumsi, deposit, penjualan dan pengembalian.
- Workflow .github/workflows/check.yml menyiapkan database *uji kosong*, menjalankan api/smoke.mjs, memeriksa dump/restore di database pembanding, serta menjalankan pengecekan Flutter di Linux dan macOS. Jangan menjalankan smoke terhadap data operasional karena skrip menulis transaksi.
- Sebelum pilot, uji silang dua perangkat dan dua cabang. Simpan draf dalam mode pesawat, tutup paksa, buka kembali, kirim setelah tersambung. Ulangi kirim saat respons terputus. Pastikan hanya satu transaksi tersimpan. Uji dua koreksi bersamaan, salah satu harus menerima HTTP 409. Periksa versi dan aktor di riwayat.
- Sebelum produksi wajib verifikasi pemulihan PostgreSQL dan objek S3 di lingkungan terpisah, aktifkan backup terjadwal dan pemantauan kegagalan, tinjau akses perangkat dan server serta uji beban. API saat ini memuat daftar lengkap tanpa paginasi. Cocok untuk uji awal dengan volume terbatas.
