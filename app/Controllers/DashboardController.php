<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\StatsService;

final class DashboardController
{
    public function index(): void
    {
        $user = auth_user();
        View::render('dashboard/index', [
            'title' => 'Dashboard',
            'user'  => $user,
            'stats' => StatsService::summary((string) $user['role'], (int) $user['id']),
        ], 'main');
    }
}