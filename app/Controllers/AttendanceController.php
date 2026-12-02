<?php
// NESTA-FASE41
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AttendanceService;
use App\Services\AuditService;
use App\Services\ReportService;

/** Daftar Hadir (cetak) dan Rekap hasil. Hak akses diatur di routes/web.php. */
final class AttendanceController
{
    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    /** Daftar hadir bentuk formulir, siap cetak / simpan PDF dari dialog cetak browser. */
    public function sheet(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];

        $classes = AttendanceService::classes($eid);
        $class   = trim((string) ($_GET['kelas'] ?? ''));
        if ($class !== '' && !in_array($class, $classes, true)) {
            $class = '';
        }
        $rows = AttendanceService::voters($eid, $class);
        $lay  = AttendanceService::paginate($rows);

        AuditService::log('attendance_viewed', 'election', (string) $eid, 'Membuka daftar hadir ' . $e['election_code']);

        View::render('attendance/sheet', [
            'title'   => 'Daftar Hadir - ' . Election::displayName($e),
            'e'       => $e,
            'school'  => AttendanceService::school(),
            'classes' => $classes,
            'class'   => $class,
            'total'   => count($rows),
            'allTotal' => $class === '' ? count($rows) : count(AttendanceService::voters($eid)),
            'pages'   => $lay['pages'],
            'extra'   => $lay['extra'],
            'css'     => 'doc-land.css',
            'back'    => url($this->backPath()),
        ], 'doc');
    }

    /** Rekap kehadiran + hasil (hasil hanya setelah dibuka Kepala Sekolah). */
    public function recap(string $id): void
    {
        $e = $this->election($id);
        View::render('attendance/recap', [
            'title'  => 'Rekap - ' . Election::displayName($e),
            'e'      => $e,
            'school' => AttendanceService::school(),
            'recap'  => AttendanceService::recap($e),
            'css'    => 'doc-port.css',
            'back'   => url($this->backPath()),
        ], 'doc');
    }

    public function recapPdf(string $id): void
    {
        $e = $this->election($id);
        try {
            $body = ReportService::recapPdf($e);
        } catch (\Throwable $ex) {
            error_log('[recap] ' . $ex->getMessage());
            flash('error', 'Rekap PDF gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }
        AuditService::log('recap_exported', 'election', (string) $e['id'], 'Mengunduh rekap ' . $e['election_code']);

        session_write_close();
        header('Content-Type: application/pdf');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('rekap', $e, 'pdf') . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }

    private function backPath(): string
    {
        return in_array((string) (auth_user()['role'] ?? ''), ['super_admin', 'admin', 'kepala_sekolah'], true) ? '/reports' : '/dashboard';
    }
}
