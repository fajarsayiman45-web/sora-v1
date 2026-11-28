<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Middleware;

use App\Helpers\Router;
use App\Services\AuditService;

final class RoleMiddleware
{
    /** @param string[] $roles */
    public static function allow(array $roles): void
    {
        $role = $_SESSION['auth']['role'] ?? null;
        if ($role === null || !in_array($role, $roles, true)) {
            AuditService::log('access_denied', 'route', null, 'Akses ditolak ke ' . Router::$currentPath);
            abort(403, 'Anda tidak memiliki hak akses ke halaman ini.');
        }
    }
}