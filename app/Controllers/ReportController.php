<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\ReportService;

/** Laporan PDF dan Excel. Hak akses diatur di routes/web.php. */
final class ReportController
{
    public function index(): void
    {
        View::render('reports/index', [
            'title'     => 'Laporan',
            'elections' => ReportService::electionList(),
            'role'      => (string) (auth_user()['role'] ?? ''),
        ], 'main');
    }

    public function participationPdf(string $id): void
    {
        $e = $this->election($id);
        $this->deliver($e, 'partisipasi', 'pdf', static fn() => ReportService::participationPdf($e));
    }

    public function participationXlsx(string $id): void
    {
        $e = $this->election($id);
        $this->deliver($e, 'partisipasi', 'xlsx', static fn() => ReportService::participationXlsx($e));
    }

    public function resultsPdf(string $id): void
    {
        $e = $this->published($this->election($id));
        $this->deliver($e, 'hasil', 'pdf', static fn() => ReportService::resultsPdf($e));
    }

    public function resultsXlsx(string $id): void
    {
        $e = $this->published($this->election($id));
        $this->deliver($e, 'hasil', 'xlsx', static fn() => ReportService::resultsXlsx($e));
    }

    // ------------------------------------------------------------------

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    /** Laporan hasil hanya boleh dibuat setelah Kepala Sekolah membuka hasil. */
    private function published(array $e): array
    {
        if ($e['status'] !== 'published') {
            flash('error', 'Laporan hasil baru tersedia setelah hasil dibuka oleh Kepala Sekolah.');
            redirect('/reports');
        }
        return $e;
    }

    private function deliver(array $e, string $kind, string $ext, callable $make): never
    {
        try {
            $body = (string) $make();
        } catch (\Throwable $ex) {
            error_log('[report] ' . $ex->getMessage());
            flash('error', 'Laporan gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }

        AuditService::log('report_exported', 'election', (string) $e['id'], 'Mengunduh laporan ' . $kind . ' (' . $ext . ') ' . $e['election_code']);

        $mime = $ext === 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
        session_write_close();
        header('Content-Type: ' . $mime);
        header('Content-Disposition: attachment; filename="' . ReportService::filename($kind, $e, $ext) . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }
}