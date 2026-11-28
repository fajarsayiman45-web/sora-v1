<!-- NESTA-FASE08 -->
# Panduan Memindahkan ꠹оᏒ⩜ ke Server Online

Panduan ini untuk pemilihan sungguhan yang diakses siswa lewat internet.

## 1. Syarat hosting

- PHP 8.2 atau lebih baru, dengan ekstensi: pdo_mysql, mbstring, gd, zip, openssl, fileinfo, dom, curl, xml, xmlwriter, simplexml.
- **MySQL 8.0 atau lebih baru (disarankan).** MariaDB 10.5+ kini ditangani (kunci baris memakai `FOR UPDATE` biasa), tetapi uji dulu dengan simulasi pemilihan lengkap sebelum hari pelaksanaan. Lihat juga PANDUAN-AKSES-ONLINE.md.
- HTTPS aktif (sertifikat gratis Let's Encrypt biasanya tersedia di panel hosting).
- Bisa mengarahkan **document root ke folder `public`**. Jika tidak bisa, letakkan seluruh folder project di luar `public_html`, lalu salin isi folder `public` ke `public_html` dan ubah dua baris `require dirname(__DIR__)` di `index.php` agar menunjuk ke folder project.

## 2. Langkah pemindahan

1. Di komputer lokal, buka menu **Backup > Buat Cadangan**, lalu unduh berkasnya.
2. Di hosting, buat database MySQL kosong (catat nama, user, dan passwordnya).
3. Impor cadangan: ekstrak `.sql.gz` lalu impor lewat phpMyAdmin, atau `gunzip -c berkas.sql.gz | mysql -u USER -p NAMA_DB`.
4. Unggah folder project **tanpa** `.env`, `storage/uploads/*`, `storage/backups/*`, `storage/cache/*`, `storage/logs/*`, dan `public/status.php`. Folder `vendor` ikut diunggah (atau jalankan `composer install --no-dev` di server jika ada akses terminal).
5. Salin `.env.production.example` menjadi `.env` di server dan isi nilainya (lihat bagian 3).
6. Unggah juga isi `storage/uploads` (foto calon dan gambar kartu) bila pemilihan sudah dibuat di lokal.
7. Pastikan folder `storage` dan isinya dapat ditulisi oleh PHP.
8. Buka website, login sebagai Super Admin, lalu buka menu **Sistem**. Semua item harus hijau.

## 3. Nilai penting di .env server

| Kunci | Nilai |
| --- | --- |
| APP_ENV | production |
| APP_DEBUG | false |
| SESSION_SECURE | true (setelah HTTPS aktif) |
| TOKEN_PEPPER | **sama dengan .env lokal jika QR sudah dicetak** |

## 4. QR Code dan alamat website

QR berisi alamat lengkap website. Karena itu:

- **Paling aman: terbitkan dan cetak QR SETELAH website online**, dengan alamat website resmi di kolom "Alamat website yang ditulis di QR".
- QR yang dicetak saat masih di Laragon berisi alamat lokal dan tidak bisa dibuka siswa.
- Jangan mengubah `TOKEN_PEPPER` setelah QR dicetak: semua QR akan tidak berlaku.

## 5. Daftar periksa hari pelaksanaan

1. Buat cadangan database.
2. Pastikan menu Sistem tidak punya item merah.
3. Uji satu siswa percobaan dari HP: scan QR, pilih, kirim. Setelah itu hapus pemilihan percobaan (status Draf) atau gunakan pemilihan terpisah.
4. Mulai pemilihan. Pantau lewat Monitoring.
5. Tutup pemilihan, lalu buat cadangan lagi.
6. Pastikan pemeriksaan konsistensi di Monitoring hijau.
7. Kepala Sekolah membuka hasil lewat menu Pembukaan Hasil.
8. Unduh Laporan Hasil (PDF dan Excel) dan simpan bersama cadangan terakhir.

## 6. Cadangan otomatis

- Windows (Task Scheduler): jalankan `php C:\laragon\www\nesta-evoting\bin\backup.php 14` tiap hari atau tiap jam selama pemilihan.
- Linux/hosting (cron): `0 * * * * php /home/USER/nesta-evoting/bin/backup.php 14`

## 7. Memulihkan cadangan (manual)

1. Ekstrak berkas `.sql.gz`.
2. Impor ke database kosong lewat phpMyAdmin atau `mysql -u USER -p NAMA_DB < berkas.sql`.
3. Berkas cadangan memuat perintah `DROP TABLE`, jadi tabel yang ada akan ditimpa.

## 8. Setelah pemilihan selesai

- Simpan cadangan terakhir dan laporan hasil di tempat aman (hanya orang berwenang).
- Hapus berkas cadangan lama dari server, karena berisi data suara dan hash password.
- Tonaktifkan atau hapus akun yang tidak dipakai lagi.