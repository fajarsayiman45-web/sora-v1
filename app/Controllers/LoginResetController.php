<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Services\AuditService;
use App\Services\SessionGuard;

/** Reset login Panitia dan Kepala Sekolah. Hanya Super Admin (diatur di routes/web.php). */
final class LoginResetController
{
    public function index(): void
    {
        View::render('loginreset/index', [
            'title'   => 'Reset Login',
            'rows'    => SessionGuard::rows(),
            'idle'    => SessionGuard::idleSeconds(),
            'enabled' => SessionGuard::enabled(),
        ], 'main');
    }

    public function reset(string $id): void
    {
        if (!SessionGuard::enabled()) {
            flash('error', 'Aturan 1 akun 1 perangkat belum aktif (kolom database belum ada). Jalankan ulang skrip Fase 30.');
            redirect('/login-reset');
        }
        $acc = ctype_digit($id) ? Account::find((int) $id) : null;
        if (!$acc || !in_array($acc['role_code'], SessionGuard::ROLES, true)) {
            flash('error', 'Akun tidak ditemukan atau bukan akun Panitia / Kepala Sekolah.');
            redirect('/login-reset');
        }

        SessionGuard::clear((int) $acc['id']);
        AuditService::log('login_reset', 'user', (string) $acc['id'], 'Reset login: ' . $acc['username']);
        flash('success', 'Login ' . $acc['full_name'] . ' sudah direset. Akun ini bisa login lagi.');
        redirect('/login-reset');
    }

    public function resetAll(): void
    {
        if (!SessionGuard::enabled()) {
            flash('error', 'Aturan 1 akun 1 perangkat belum aktif (kolom database belum ada). Jalankan ulang skrip Fase 30.');
            redirect('/login-reset');
        }
        $n = SessionGuard::clearAll();
        AuditService::log('login_reset_all', 'user', null, 'Reset login semua akun Panitia dan Kepala Sekolah (' . $n . ' akun)');
        flash('success', $n > 0
            ? 'Login ' . $n . ' akun sudah direset. Akun-akun itu bisa login lagi.'
            : 'Tidak ada akun yang sedang tertahan login.');
        redirect('/login-reset');
    }
}