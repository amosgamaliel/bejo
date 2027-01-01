# Aplikasi Manajemen Bisnis Showroom & Warung Ayam

## 1. Konsep aplikasi

Membangun satu ekosistem untuk mengelola dua bisnis melalui **dua aplikasi mobile dengan satu backend dan database terpusat**.

| Aplikasi | Platform | Pengguna | Fungsi |
|---|---|---|---|
| Staff App | Android | Karyawan | Input transaksi dan laporan operasional |
| Owner App | iPhone | Pemilik | Dashboard, monitoring, laba, dan koreksi laporan |
| Backend API | Cloud | Kedua aplikasi | Sinkronisasi, autentikasi, dan perhitungan |

Kedua aplikasi menggunakan Flutter dengan komponen bersama agar pengembangan dan pemeliharaan lebih efisien.

Seluruh antarmuka menggunakan Bahasa Indonesia dan mata uang Rupiah.

## 2. Aplikasi Karyawan — Android

Setelah login, karyawan otomatis mendapatkan akses sesuai bisnis dan cabang tempatnya bekerja.

### A. Modul Showroom Mobil

Mengikuti formulir **Report Sales Bejo Mobilindo** pada gambar pertama.

**Alur kendaraan**

`Pembelian → Perbaikan → Siap Dijual → Terjual`

**Input pembelian**
- Merek, model, tipe, nomor polisi, warna, tahun, dan kilometer.
- Tanggal pembelian, harga beli, dan nama penjual.
- Biaya mediator, akomodasi, dan biaya tambahan.
- Foto kendaraan dan bukti transaksi.

**Deposit dan perbaikan**

Setiap mobil mempunyai buku transaksi perbaikan tersendiri.

| Tanggal | Deskripsi | Debet | Kredit | Saldo |
|---|---|---:|---:|---:|
| 10 Des | Deposit awal | 5.000.000 | — | 5.000.000 |
| 11 Des | Perbaikan AC | — | 750.000 | 4.250.000 |
| 12 Des | Cat bumper | — | 500.000 | 3.750.000 |

Deposit merupakan dana titipan. Hanya biaya perbaikan aktual yang menambah modal kendaraan. Sisa deposit dapat dikembalikan dan dicatat secara terpisah.

**Input penjualan**
- Harga jual dan tanggal terjual.
- Nama pembeli.
- Mediator penjualan, akomodasi, dan biaya lainnya.
- Catatan serta lampiran bukti.

**Perhitungan otomatis**

| Komponen | Rumus |
|---|---|
| Jumlah modal | Harga beli + biaya pembelian + perbaikan aktual |
| Harga jual net | Harga jual − seluruh biaya penjualan |
| Laba kendaraan | Harga jual net − jumlah modal |
| Margin | Laba ÷ harga jual × 100% |
| Lama penyimpanan | Tanggal terjual − tanggal beli |

Pembagian hasil Sales, Management, dan Bejo ditunda sesuai keputusan pemilik.

### B. Modul Warung Ayam

Mengikuti formulir tutup kas pada gambar ketiga. Karyawan mengisi laporan melalui lima langkah.

**Langkah 1 — Stok dan penjualan**

Setiap barang memiliki satuan, stok sebelumnya, stok baru, sisa, jumlah terjual, harga satuan, dan subtotal.

Master barang awal mencakup ayam, bebek, lele, nila, ati ampela, sate usus, sate kulit, tahu, tempe, nasi, terong, kangkung, pete, dan telur. Pemilik dapat menambahkan menu.

Sistem mencatat konsumsi karyawan, barang rusak, dan penyesuaian stok beserta alasannya. Untuk barang dengan satuan stok dan penjualan berbeda, jumlah penjualan diisi terpisah sampai tersedia konversi yang valid.

**Langkah 2 — Pengeluaran**

Menggunakan enam kategori sesuai formulir asli.

- Pengeluaran malam.
- Belanja malam.
- Belanja sayuran.
- Barang lain.
- Belanja gudang.
- Ayam dan sate-satean.

Setiap pengeluaran mendukung jumlah barang, harga satuan atau total langsung, sumber pembayaran, keterangan, dan foto nota.

**Langkah 3 — Rekap pembayaran**

- Tunai.
- QRIS.
- Gojek/GoFood.
- Metode pembayaran tambahan.
- Potongan dan biaya platform.

**Langkah 4 — Konsumsi karyawan**

Mencatat nama karyawan, jenis lauk, dan jumlah yang dikonsumsi. Konsumsi mengurangi stok dan dicatat sebagai biaya berdasarkan HPP.

**Langkah 5 — Review dan kirim**

Karyawan melihat hasil perhitungan, memeriksa selisih, memberikan keterangan jika diperlukan, kemudian mengirim laporan.

### C. Contoh hasil perhitungan formulir asli

Dengan asumsi angka pada ringkasan ditulis dalam ribuan rupiah.

| Komponen | Nominal |
|---|---:|
| Omzet | Rp7.411.000 |
| QRIS | Rp4.738.000 |
| Gojek | Rp171.000 |
| Tunai | Rp2.502.000 |
| Pengeluaran malam | Rp529.000 |
| Belanja malam | Rp930.000 |
| Belanja sayuran | Rp1.148.000 |
| Barang lain | Rp505.000 |
| Belanja gudang | Rp1.280.000 |
| Ayam dan sate-satean | Rp1.796.000 |
| **Total pengeluaran** | **Rp6.188.000** |
| **Sisa harian** | **Rp1.223.000** |

Sistem juga mendeteksi dua hal dari contoh tersebut.

- Total penjualan barang Rp6.460.000 memiliki selisih Rp951.000 terhadap omzet.
- Stok ayam 169 dikurangi sisa 30 dan terjual 135 menyisakan empat potong yang perlu dijelaskan.

Kedua kondisi tersebut akan menghasilkan peringatan dan memerlukan keterangan sebelum laporan dikirim.

## 3. Aplikasi Pemilik — iPhone

### Dashboard utama

Desain modern, sederhana, dengan fokus pada angka yang perlu diketahui pemilik setiap hari.

```text
Selamat pagi, Owner
30 Desember 2026             🔔

[Hari ini] [7 Hari] [Bulan ini]

RINGKASAN BISNIS
┌──────────────────────────────┐
│ Total Omzet                  │
│ Rp xxx.xxx.xxx               │
│                              │
│ Total Estimasi Laba          │
│ Rp xx.xxx.xxx                │
└──────────────────────────────┘

SHOWROOM MOBIL             →
Stok Mobil          12 Unit
Dalam Perbaikan      3 Unit
Terjual              2 Unit
Laba                Rp xxx

WARUNG AYAM                →
Omzet               Rp xxx
Pengeluaran         Rp xxx
Sisa Harian         Rp xxx
Estimasi Laba       Rp xxx

Grafik Performa Bisnis

Perlu Diperiksa
• Selisih stok
• Selisih omzet
• Cabang belum tutup kas

Beranda | Showroom | Warung | Laporan | Akun
```

Angka dalam ilustrasi merupakan contoh tampilan.

### Dashboard showroom

- Total nilai modal kendaraan aktif.
- Jumlah mobil berdasarkan status.
- Saldo deposit setiap kendaraan.
- Akumulasi biaya perbaikan.
- Omzet, laba, dan margin penjualan.
- Kendaraan yang terlalu lama tersimpan, dengan batas awal 30 hari.
- Riwayat lengkap setiap kendaraan.

### Dashboard warung

- Omzet harian, mingguan, dan bulanan.
- Perbandingan performa antarcabang.
- Menu terlaris dan menu dengan kontribusi laba terbesar.
- Grafik pengeluaran berdasarkan kategori.
- Rekonsiliasi tunai, QRIS, dan pembayaran online.
- Sisa harian dan estimasi laba.
- Riwayat tutup kas dan laporan yang memiliki selisih.

### Sistem perhitungan laba warung

Pemilik mengatur harga jual dan Harga Pokok Penjualan (HPP) per menu.

Contoh simulasi berikut menggunakan HPP ilustratif.

| Menu | Harga jual | HPP | Terjual | Laba kotor |
|---|---:|---:|---:|---:|
| Ayam | Rp17.000 | Rp10.000 | 135 | Rp945.000 |
| Bebek | Rp27.000 | Rp15.000 | 11 | Rp132.000 |
| Lele | Rp12.000 | Rp7.000 | 61 | Rp305.000 |
| **Total contoh** | | | | **Rp1.382.000** |

Dashboard menampilkan tiga indikator terpisah.

| Indikator | Perhitungan |
|---|---|
| Sisa harian | Omzet − seluruh pengeluaran harian |
| Laba kotor | Penjualan bersih − HPP barang terjual |
| Estimasi laba operasional | Laba kotor − biaya operasional − biaya platform − biaya konsumsi dan kehilangan yang belum tercakup |

Pembelian bahan yang sudah diperhitungkan melalui HPP tidak dipotong kembali dalam estimasi laba. Perubahan HPP berlaku berdasarkan tanggal efektif agar laporan lama tetap konsisten.

Jika HPP atau rincian penjualan belum lengkap, dashboard menandai estimasi laba sebagai belum lengkap. Total laba gabungan juga menampilkan status kelengkapan tersebut.

### Kontrol pemilik

- Mengelola akun karyawan, cabang, menu, harga, dan HPP.
- Mengoreksi laporan dengan alasan perubahan.
- Melihat riwayat perubahan beserta pengguna dan waktunya.
- Menerima notifikasi laporan masuk, mobil terjual, dan selisih transaksi.
- Mengekspor laporan PDF dan Excel.

Laporan langsung masuk dashboard setelah dikirim. Persetujuan pemilik tidak menjadi syarat masuk rekap.

## 4. Arsitektur teknis dan integrasi Majoo

### Teknologi

| Komponen | Teknologi |
|---|---|
| Android dan iPhone | Flutter / Dart |
| State management | Riverpod |
| Backend | NestJS / TypeScript |
| Database | PostgreSQL |
| ORM | Prisma |
| Penyimpanan draf offline | SQLite terenkripsi |
| Penyimpanan dokumen | S3-compatible private storage |
| Notifikasi | Firebase Cloud Messaging dan APNs |
| Dokumentasi API | OpenAPI / Swagger |
| Deployment | Docker dan managed cloud database |

```text
 Android Staff App       iPhone Owner App
          │                      │
          └──────────┬───────────┘
                     │
              REST API /v1
                     │
       ┌─────────────┼─────────────┐
       │             │             │
  PostgreSQL    File Storage   Notifications
                     │
              Majoo PDF Import
                (Tahap 2)
```

### Struktur data utama

- Pengguna, hak akses, bisnis, dan cabang.
- Kendaraan, pembelian, deposit, perbaikan, dan penjualan.
- Menu, riwayat harga, dan riwayat HPP.
- Tutup kas, rincian penjualan, stok, pengeluaran, pembayaran, dan konsumsi.
- Lampiran, impor PDF, notifikasi, dan riwayat koreksi.

API menggunakan kelompok endpoint `/auth`, `/users`, `/branches`, `/vehicles`, `/menus`, `/closings`, `/imports`, `/dashboard`, dan `/reports`.

Semua perhitungan resmi dilakukan di backend menggunakan nominal Rupiah tanpa pecahan floating-point.

### Hak akses

| Fitur | Staff Showroom | Staff Warung | Owner |
|---|:---:|:---:|:---:|
| Input kendaraan | ✓ | — | ✓ |
| Input tutup kas | — | ✓ | ✓ |
| Melihat laba bisnis | — | — | ✓ |
| Mengatur HPP | — | — | ✓ |
| Koreksi laporan terkirim | — | — | ✓ |
| Melihat seluruh cabang | — | — | ✓ |

Karyawan hanya dapat mengakses data cabang yang ditugaskan kepadanya. API menerapkan pembatasan tersebut di server.

### Mode offline

- Karyawan dapat membuat dan menyimpan draf tanpa internet setelah pernah login.
- Draf tetap tersedia setelah aplikasi ditutup.
- Pengiriman memerlukan koneksi internet.
- Sistem mencegah pengiriman ganda dan mendeteksi konflik perubahan.
- Koreksi pemilik memerlukan koneksi internet.

### Integrasi PDF Majoo — Tahap 2

Karena contoh PDF asli belum tersedia, versi pertama menyediakan input manual dan struktur impor yang dapat dikembangkan.

Alur impor yang direncanakan:

1. Karyawan memilih PDF rekap Majoo.
2. Backend mengekstrak teks dan tabel.
3. OCR digunakan apabila PDF berupa hasil pemindaian.
4. Sistem mengenali tanggal, cabang, menu, kuantitas, harga, dan pembayaran yang tersedia.
5. Nama menu dicocokkan dengan master menu dan HPP.
6. Karyawan memeriksa hasil ekstraksi serta memperbaiki data yang meragukan.
7. Data yang telah dikonfirmasi dimasukkan ke formulir tutup kas.

PDF yang sama dicegah agar tidak diimpor dua kali. Format parser dan akurasi ekstraksi baru dapat divalidasi setelah tersedia PDF asli Majoo.

## 5. Tahapan pengembangan dan pengujian

| Tahap | Hasil |
|---|---|
| 1. Desain | Desain layar Android dan iPhone, navigasi, database, serta kontrak API |
| 2. Fondasi | Login, hak akses, cabang, backend, dan penyimpanan draf |
| 3. Showroom | Siklus kendaraan lengkap, deposit, biaya, dan laba |
| 4. Warung | Tutup kas manual, stok, pengeluaran, HPP, dan estimasi laba |
| 5. Owner | Dashboard gabungan, grafik, koreksi, notifikasi, dan ekspor |
| 6. Pilot | Pengujian Android dan iPhone menggunakan data operasional nyata |
| 7. Majoo | Pengembangan dan validasi impor PDF setelah contoh tersedia |

### Kriteria penerimaan

- Contoh formulir warung menghasilkan sisa Rp1.223.000 dan mendeteksi selisih Rp951.000.
- Deposit Rp5.000.000 dengan pengeluaran Rp1.250.000 menghasilkan saldo Rp3.750.000 dan tambahan modal Rp1.250.000.
- Perubahan HPP tidak mengubah laporan historis tanpa koreksi eksplisit.
- Laporan langsung muncul pada dashboard pemilik setelah berhasil dikirim.
- Karyawan tidak dapat mengakses data bisnis lain maupun informasi laba pemilik.
- Draf offline dapat dipulihkan dan dikirim tanpa duplikasi.
- Koreksi menghasilkan jejak audit dan memperbarui seluruh rekap terkait.
- Backup database dan pemulihan data diuji sebelum penggunaan produksi.

### Asumsi awal

- Aplikasi mendukung banyak cabang sejak awal.
- Satu laporan tutup kas per cabang per tanggal operasional.
- Zona waktu default WIB, dapat disesuaikan per cabang.
- Showroom menghitung laba saat kendaraan terjual.
- Versi pertama belum mencakup pembagian hasil showroom, akuntansi lengkap, penggajian, maupun pengelolaan resep bahan baku.
- Pengembangan dimulai dari proyek baru karena folder kerja belum berisi aplikasi. Build iPhone menggunakan lingkungan macOS/Xcode dan distribusi pilot melalui TestFlight.

**Target MVP adalah menggantikan kedua formulir manual dengan aplikasi Android yang mudah digunakan karyawan serta memberikan pemilik akses langsung dari iPhone terhadap omzet, modal, pengeluaran, stok, dan estimasi laba kedua bisnis.**
