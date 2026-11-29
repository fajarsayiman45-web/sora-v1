<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\PendingService;
use App\Services\QRService;
use App\Services\ReportService;

/** Pantau pemilih yang belum memilih (Super Admin dan Admin/Panitia; diatur di routes/web.php). */
final class PendingController
{
    public function index(): void
    {
        View::render('pending/index', [
            'title' => 'Belum Memilih',
            'rows'  => PendingService::overview(),
        ], 'main');
    }

    public function show(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q   = self::get('q', 100);
        $class = self::get('class', 30);

        $classes = PendingService::classStats($eid);
        if ($class !== '' && !in_array($class, array_column($classes, 'name'), true)) {
            $class = '';
        }

        $batch = bin2hex(random_bytes(16));
        $_SESSION['_qr_batch'] = $batch;

        View::render('pending/show', [
            'title'   => 'Belum Memilih',
            'e'       => $e,
            's'       => PendingService::summary($eid),
            'classes' => $classes,
            'rows'    => PendingService::pendingList($eid, $q, $class, 1000),
            'q'       => $q,
            'class'   => $class,
            'batch'      => $batch,
            'baseUrl'    => QRService::defaultBaseUrl(),
            'canIssueQr' => in_array((string) $e['status'], ['draft', 'scheduled', 'active'], true),
        ], 'main');
    }

    public function csv(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q   = self::get('q', 100);
        $class = self::get('class', 30);

        $out = "\xEF\xBB\xBF" . "NISN/NIP;Nama;Kelas;QR Code\r\n";
        foreach (PendingService::pendingList($eid, $q, $class, 5000) as $r) {
            $out .= self::cell((string) $r['student_number']) . ';' . self::cell((string) $r['full_name']) . ';'
                . self::cell((string) ($r['class_name'] ?? '')) . ';' . ((int) $r['has_qr'] === 1 ? 'Aktif' : 'Belum ada') . "\r\n";
        }

        AuditService::log('pending_exported', 'election', (string) $eid, 'Mengunduh daftar belum memilih ' . $e['election_code']);

        session_write_close();
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('belum-memilih', $e, 'csv') . '"');
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $out;
        exit;
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    /** Sel CSV aman: teks yang diawali = + - @ tidak dijalankan Excel sebagai rumus. */
    private static function cell(string $v): string
    {
        $v = str_replace(["\r", "\n"], ' ', $v);
        if (preg_match('/^[=+\-@\t]/', $v)) {
            $v = "'" . $v;
        }
        if (preg_match('/[;"]/', $v)) {
            $v = '"' . str_replace('"', '""', $v) . '"';
        }
        return $v;
    }
}