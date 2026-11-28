<!-- NESTA-FASE09 -->
# Mengakses ꠹оᏒ⩜ dari Perangkat Lain

Ada tiga tingkat. Mulai dari yang paling mudah.

## A. Satu Wi-Fi yang sama (uji coba, tanpa internet)

Cocok untuk mencoba dari HP/laptop lain di jaringan yang sama dengan komputer Laragon.

1. Di komputer Laragon: klik **Start All**.
2. Buka Command Prompt, ketik `ipconfig`, catat **IPv4 Address** (contoh `192.168.1.10`).
3. Saat Windows Firewall bertanya tentang Apache (httpd.exe), centang **Private networks** lalu Allow.
   Jika tidak muncul: Windows Defender Firewall > Allow an app > izinkan **Apache HTTP Server** untuk jaringan Private.
4. Di HP/laptop lain (satu Wi-Fi), buka: `http://192.168.1.10/nesta-evoting/public/`
5. Saat membuat QR (menu Pemilih dan QR), isi kolom **Alamat website yang ditulis di QR** dengan
   `http://192.168.1.10/nesta-evoting/public`.

Catatan: alamat `nesta-evoting.test` hanya dikenal komputer ini. Wi-Fi sekolah/hotspot tertentu memblokir antar-perangkat
(client isolation); jika tidak bisa dibuka, coba hotspot dari HP. Komputer harus tetap menyala.

## B. Tautan internet sementara (uji coba dari luar)

Memakai "tunnel" gratis: komputer Laragon Anda tetap menjadi server, tetapi mendapat alamat HTTPS publik.

- Cloudflare: pasang `cloudflared`, lalu jalankan `cloudflared tunnel --url http://localhost:80`
- atau ngrok: `ngrok http 80`

Anda mendapat alamat seperti `https://acak-acak.trycloudflare.com`. Buka
`https://acak-acak.trycloudflare.com/nesta-evoting/public/` dari perangkat mana pun.

Peringatan: alamat berubah setiap tunnel dijalankan ulang, komputer harus menyala, dan jangan dipakai untuk pemilihan
sungguhan. QR yang dicetak dengan alamat tunnel akan mati saat alamatnya berganti.

## C. Hosting online (untuk pemilihan sungguhan)

Yang dibutuhkan: hosting PHP 8.2+ dengan MySQL 8 (atau MariaDB 10.5+), HTTPS, dan akses mengatur folder tujuan domain.
Domain/subdomain, misalnya `evoting.namasekolah.sch.id`, diarahkan ke hosting tersebut.

1. Menu **Backup** > Buat Cadangan > unduh berkasnya.
2. Di panel hosting: buat database kosong (catat nama, user, password), lalu impor cadangan lewat phpMyAdmin.
3. Unggah folder project (tanpa `.env`, `storage/uploads` boleh ikut jika sudah ada foto/logo). Folder `vendor` ikut diunggah.
4. Arahkan **document root** domain ke folder `public`. Jika tidak bisa, ikuti catatan di DEPLOY.md.
5. Salin `.env.production.example` menjadi `.env`, isi data database, `APP_ENV=production`, `APP_DEBUG=false`,
   `SESSION_SECURE=true`, dan `TOKEN_PEPPER` (sama dengan lokal jika QR sudah dicetak).
6. Aktifkan sertifikat SSL (HTTPS) di panel hosting.
7. Login sebagai Super Admin, buka menu **Sistem**: semua item harus hijau. Hapus `public/status.php`.
8. **Cetak QR setelah website online**, dengan alamat resmi (`https://evoting.namasekolah.sch.id`) di kolom alamat QR.
9. Lakukan simulasi satu pemilihan percobaan lengkap (scan, pilih, tutup, buka hasil) sebelum hari pelaksanaan.

Jika menggunakan MariaDB, uji simulasi itu dengan sungguh-sungguh: aplikasi dirancang dan diuji untuk MySQL 8.