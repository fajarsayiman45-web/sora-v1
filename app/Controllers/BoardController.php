<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\BoardService;
use App\Services\PendingService;

/** Dashboard Pemilihan layar penuh. Hanya Kepala Sekolah (diatur di routes/web.php). */
final class BoardController
{
    public function index(): void
    {
        View::render('board/index', [
            'title' => 'Dashboard Pemilihan',
            'rows'  => PendingService::overview(),
        ], 'main');
    }

    public function show(string $id): void
    {
        $e = $this->election($id);
        if ((string) $e['status'] === 'draft') {
            flash('error', 'Dashboard tersedia setelah pemilihan dijadwalkan oleh panitia.');
            redirect('/board');
        }
        $eid = (int) $e['id'];
        View::render('board/show', [
            'title'   => (string) $e['election_name'],
            'e'       => $e,
            'cats'    => BoardService::categories($eid),
            'live'    => BoardService::live($e),
            'dataUrl' => url('/board/' . $eid . '/data'),
        ], 'board');
    }

    public function data(string $id): void
    {
        $e = $this->election($id);
        $d = BoardService::live($e);

        session_write_close();
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        echo json_encode($d, JSON_UNESCAPED_UNICODE);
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
}