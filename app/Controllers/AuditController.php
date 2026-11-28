<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\AuditLog;

final class AuditController
{
    private const PER_PAGE = 25;

    public function index(): void
    {
        $q     = mb_substr(trim((string) ($_GET['q'] ?? '')), 0, 100);
        $total = AuditLog::count($q);
        $pages = max(1, (int) ceil($total / self::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        View::render('audit/index', [
            'title' => 'Riwayat Aktivitas',
            'rows'  => AuditLog::search($q, self::PER_PAGE, ($page - 1) * self::PER_PAGE),
            'q'     => $q,
            'total' => $total,
            'page'  => $page,
            'pages' => $pages,
        ], 'main');
    }
}