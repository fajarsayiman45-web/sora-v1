# ꠹оᏒ⩜ - STATUS (terakhir: Fase 30)
Stack: PHP 8.3, MySQL 8, Bootstrap 5, Laragon (Windows). Folder: C:\laragon\www\nesta-evoting
Peran: super_admin, admin (panitia), kepala_sekolah, pemilih (QR)

## Aturan kerja
- Tiap fase = 1 skrip .ps1 di folder yang sama; file PHP/JS/CSS diberi penanda `NESTA-FASExx`
- Ubahan kecil memakai Patch-File (teks lama harus ada tepat 1 kali); file besar diganti utuh dengan cadangan ke storage\cache\backup-faseXX
- CSP: DILARANG atribut style="" di HTML (atur lewat CSS atau JS). Script/CSS hanya dari self + cdn.jsdelivr.net
- Setelah ubah CSS/JS: naikkan nomor ?v= di tag-nya
- JANGAN jalankan ulang skrip fase lama
- Suara tidak boleh punya identitas pemilih (tabel votes tanpa voter_id)

## Fase
00 installer: struktur, 17 tabel, superadmin | 02 login, router, CSRF, audit | 03 akun, audit, PIN
04 pemilihan+calon | 04B kategori | 04C desain kartu | 05 pemilih, impor CSV, QR | 06 voting, monitoring
07 ceremony PIN & hasil | 08 laporan PDF/Excel, backup, sistem | 09 tampilan, berita acara
10 login scan QR, latar per halaman | 11 surat suara foto | 12 belum memilih, board | 13 board satu layar
14 dashboard ikon | 15 keterbacaan | 16 tipografi | 17 surat suara satu layar | 18-21 perbaikan surat suara/HP
19 reset pemilihan | 22 ulangi hasil + hitung dramatis | 23-28 scan (hologram, tahan, finger) + suara
29 ringkasan pemenang foto emas | 30 monitoring panitia, 1 akun 1 perangkat, reset login

## Perubahan DB di luar Fase 00
04B election_categories + ballot_options.category_id | 04C card_designs | 30 users.session_token, session_seen_at

## Masalah/To-do terbuka
- (tulis di sini)