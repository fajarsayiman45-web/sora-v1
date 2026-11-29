<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\MonitorService;

final class MonitorController
{
    public function active(): void
    {
        $id = Election::firstActiveId();
        if ($id === null) {
            redirect('/dashboard');
        }
        redirect('/elections/' . $id . '/monitor');
    }

    public function show(string $id): void
    {
        $e = $this->election($id);
        View::render('monitor/show', [
            'title' => 'Monitoring',
            'e'     => $e,
            'd'     => MonitorService::overview((int) $e['id']),
        ], 'main');
    }

    public function data(string $id): void
    {
        $e = $this->election($id);
        $d = MonitorService::overview((int) $e['id']);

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