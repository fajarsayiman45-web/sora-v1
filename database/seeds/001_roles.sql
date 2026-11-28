USE nesta_evoting;
INSERT IGNORE INTO roles (id, role_code, role_name, description) VALUES
 (1, 'super_admin',    'Super Admin',     'Kontrol sistem, administrator, konfigurasi, backup'),
 (2, 'admin',          'Admin / Panitia', 'Mengelola pemilihan, calon, pemilih, QR, desain, monitoring'),
 (3, 'kepala_sekolah', 'Kepala Sekolah',  'Otorisasi pembukaan hasil dengan PIN'),
 (4, 'pemilih',        'Pemilih',         'Login QR Code dan memberikan satu suara');