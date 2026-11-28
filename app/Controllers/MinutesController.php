<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Controllers;

use App\Models\Election;
use App\Services\AuditService;
use App\Services\MinutesService;
use App\Services\ReportService;

/** Unduh Berita Acara (PDF). Hak akses diatur di routes/web.php. */
final class MinutesController
{
    public function pdf(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if (!in_array((string) $e['status'], ['closed', 'published'], true)) {
            flash('error', 'Berita acara tersedia setelah pemilihan ditutup.');
            redirect('/reports');
        }

        try {
            $body = MinutesService::pdf($e);
        } catch (\Throwable $ex) {
            error_log('[minutes] ' . $ex->getMessage());
            flash('error', 'Berita acara gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }

        AuditService::log('minutes_exported', 'election', (string) $e['id'], 'Mengunduh berita acara ' . $e['election_code']);

        session_write_close();
        header('Content-Type: application/pdf');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('berita-acara', $e, 'pdf') . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }
}