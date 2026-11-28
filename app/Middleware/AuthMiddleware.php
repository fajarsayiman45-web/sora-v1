<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Middleware;

use App\Helpers\Router;
use App\Models\User;
use App\Services\AuthService;
use App\Services\SessionGuard;

final class AuthMiddleware
{
    public static function requireLogin(): void
    {
        $user = $_SESSION['auth'] ?? null;
        if (!$user) {
            flash('error', 'Silakan login terlebih dahulu.');
            redirect('/login');
        }

        $idleLimit = (int) config('security.session_lifetime', 120) * 60;
        if (time() - (int) ($_SESSION['last_activity'] ?? 0) > $idleLimit) {
            AuthService::logout();
            flash('error', 'Sesi berakhir karena tidak ada aktivitas. Silakan login kembali.');
            redirect('/login');
        }

        if (!User::stillValid((int) $user['id'])) {
            AuthService::logout();
            flash('error', 'Akun Anda sudah tidak aktif.');
            redirect('/login');
        }

        // Fase 30: 1 akun = 1 perangkat. Jika penanda perangkat di database sudah berganti
        // (login di perangkat lain, atau direset Super Admin), perangkat ini dikeluarkan.
        $dev = (string) ($user['dev'] ?? '');
        if ($dev !== '' && SessionGuard::enabled()) {
            if (!SessionGuard::matches((int) $user['id'], $dev)) {
                AuthService::logout();
                flash('error', 'Login Anda diakhiri karena akun ini dipakai di perangkat lain atau direset oleh Super Admin. Silakan login kembali.');
                redirect('/login');
            }
            if (time() - (int) ($_SESSION['dev_touch'] ?? 0) >= 60) {
                SessionGuard::touch((int) $user['id'], $dev);
                $_SESSION['dev_touch'] = time();
            }
        }

        $_SESSION['last_activity'] = time();

        if (!empty($user['must_change'])
            && !in_array(Router::$currentPath, ['/password/change', '/logout'], true)) {
            redirect('/password/change');
        }
    }

    public static function requireGuest(): void
    {
        if (!empty($_SESSION['auth'])) {
            redirect('/dashboard');
        }
    }
}