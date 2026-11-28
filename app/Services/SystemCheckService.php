<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/** Daftar periksa kesiapan sebelum website dibuka untuk umum. */
final class SystemCheckService
{
    /** @return array{items:array<int,array<string,string>>,ok:int,warn:int,bad:int} */
    public static function run(): array
    {
        $items = [];
        $add = static function (string $g, string $label, string $status, string $detail = '') use (&$items): void {
            $items[] = ['group' => $g, 'label' => $label, 'status' => $status, 'detail' => $detail];
        };

        // ---- Server ----
        $add('Server', 'PHP 8.2 atau lebih baru', version_compare(PHP_VERSION, '8.2.0', '>=') ? 'ok' : 'bad', 'PHP ' . PHP_VERSION);

        $need = ['pdo_mysql', 'mbstring', 'gd', 'zip', 'openssl', 'fileinfo', 'dom', 'curl', 'xml', 'xmlreader', 'xmlwriter', 'simplexml', 'libxml'];
        $missing = array_values(array_filter($need, static fn($x) => !extension_loaded($x)));
        $add('Server', 'Ekstensi PHP yang dibutuhkan aktif', $missing ? 'bad' : 'ok', $missing ? 'Belum aktif: ' . implode(', ', $missing) : 'lengkap');
        $add('Server', 'Ekstensi zlib (cadangan terkompresi)', extension_loaded('zlib') ? 'ok' : 'warn', extension_loaded('zlib') ? '' : 'Cadangan tetap jalan tetapi tidak terkompresi');

        $vendor = is_file(base_path('vendor/autoload.php'));
        $add('Server', 'Library Composer (vendor)', $vendor ? 'ok' : 'bad', $vendor ? '' : 'Jalankan composer install');
        foreach ([
            'Dompdf (PDF)'              => \Dompdf\Dompdf::class,
            'PhpSpreadsheet (Excel)'    => \PhpOffice\PhpSpreadsheet\Spreadsheet::class,
            'Endroid QR Code'           => \Endroid\QrCode\Builder\Builder::class,
        ] as $label => $cls) {
            $add('Server', 'Library ' . $label, class_exists($cls) ? 'ok' : 'bad', class_exists($cls) ? '' : 'Tidak ditemukan di vendor');
        }

        // ---- Konfigurasi ----
        $env = (string) config('app.env', 'production');
        $add('Konfigurasi', 'APP_ENV = production', $env === 'production' ? 'ok' : 'warn', 'Saat ini: ' . $env . ($env === 'production' ? '' : '. Wajar selama masih di Laragon; ubah saat online.'));

        $debug = (bool) config('app.debug');
        $add('Konfigurasi', 'APP_DEBUG = false', !$debug ? 'ok' : ($env === 'production' ? 'bad' : 'warn'), $debug ? 'Debug menampilkan detail kesalahan. Matikan saat online.' : '');

        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
            || (string) ($_SERVER['SERVER_PORT'] ?? '') === '443'
            || strtolower((string) ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https';
        $add('Konfigurasi', 'Halaman ini dibuka lewat HTTPS', $https ? 'ok' : 'warn', $https ? '' : 'Website online wajib HTTPS.');

        $secure = (bool) config('security.session_secure', false);
        if ($secure && !$https) {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', 'bad', 'SESSION_SECURE=true tetapi situs belum HTTPS: login akan gagal.');
        } elseif (!$secure && $https) {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', 'warn', 'Situs sudah HTTPS: ubah SESSION_SECURE=true di .env.');
        } else {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', $secure ? 'ok' : 'warn', $secure ? '' : 'Masih false (wajar di Laragon). Ubah ke true saat online.');
        }

        $pepper = (string) config('security.token_pepper', '');
        $add('Konfigurasi', 'TOKEN_PEPPER terisi (min. 32 karakter)', strlen($pepper) >= 32 ? 'ok' : 'bad', 'Jangan diubah setelah QR dicetak.');

        // ---- Folder dan berkas ----
        $dr  = realpath((string) ($_SERVER['DOCUMENT_ROOT'] ?? ''));
        $pub = realpath(base_path('public'));
        $rootOk = $dr !== false && $pub !== false && $dr === $pub;
        $add('Folder', 'Document root server = folder public', $rootOk ? 'ok' : 'warn', $rootOk ? '' : 'Belum. Di server online arahkan document root ke folder public.');

        $bad = [];
        foreach (['uploads', 'qr', 'reports', 'logs', 'backups', 'cache'] as $d) {
            $p = base_path('storage/' . $d);
            if (!is_dir($p) || !is_writable($p)) {
                $bad[] = $d;
            }
        }
        $add('Folder', 'Folder storage dapat ditulisi', $bad ? 'bad' : 'ok', $bad ? 'Bermasalah: ' . implode(', ', $bad) : '');

        $hasStatus = is_file(base_path('public/status.php'));
        $add('Folder', 'Halaman status instalasi dihapus', $hasStatus ? 'warn' : 'ok', $hasStatus ? 'Hapus public/status.php di server online.' : '');

        // ---- Data ----
        try {
            $r = db()->query("SELECT must_change_password FROM users WHERE username = 'superadmin' LIMIT 1")->fetchColumn();
            if ($r === false) {
                $add('Data', 'Password awal superadmin sudah diganti', 'ok', 'Akun "superadmin" tidak ada (sudah diganti nama atau dihapus).');
            } else {
                $add('Data', 'Password awal superadmin sudah diganti', (int) $r === 0 ? 'ok' : 'bad', (int) $r === 0 ? '' : 'Masih memakai password awal.');
            }

            $n = (int) db()->query(
                "SELECT COUNT(*) FROM users u JOIN roles r ON r.id = u.role_id
                 WHERE r.role_code = 'kepala_sekolah' AND u.is_active = 1 AND u.pin_hash IS NOT NULL"
            )->fetchColumn();
            $add('Data', 'Kepala Sekolah sudah membuat PIN', $n >= 1 ? 'ok' : 'warn', $n >= 1 ? '' : 'Belum ada Kepala Sekolah aktif dengan PIN.');

            $last = db()->query("SELECT MAX(created_at) FROM backup_logs WHERE status = 'success'")->fetchColumn();
            if (!$last) {
                $add('Data', 'Cadangan database tersedia', 'warn', 'Belum pernah membuat cadangan.');
            } else {
                $old = time() - (int) strtotime((string) $last) > 86400;
                $add('Data', 'Cadangan database tersedia', $old ? 'warn' : 'ok', 'Terakhir: ' . $last . ($old ? ' (lebih dari 24 jam lalu)' : ''));
            }
        } catch (\Throwable $e) {
            $add('Data', 'Pemeriksaan data', 'bad', 'Database tidak dapat dibaca.');
        }

        $count = ['ok' => 0, 'warn' => 0, 'bad' => 0];
        foreach ($items as $it) {
            $count[$it['status']]++;
        }
        return ['items' => $items, 'ok' => $count['ok'], 'warn' => $count['warn'], 'bad' => $count['bad']];
    }
}