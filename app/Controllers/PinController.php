<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Models\User;
use App\Services\AuditService;

/** PIN rahasia diatur sendiri oleh Kepala Sekolah agar Super Admin tidak pernah mengetahuinya. */
final class PinController
{
    private const WEAK = ['123456', '654321', '012345', '123123', '112233', '121212', '987654'];

    public function show(): void
    {
        $row = User::findById((int) auth_user()['id']);
        View::render('pin/form', [
            'title'  => 'PIN Rahasia',
            'hasPin' => $row && $row['pin_hash'] !== null,
        ], 'main');
    }

    public function save(): void
    {
        $user     = auth_user();
        $row      = User::findById((int) $user['id']);
        $password = (string) ($_POST['password'] ?? '');
        $pin      = (string) ($_POST['pin'] ?? '');
        $confirm  = (string) ($_POST['pin_confirm'] ?? '');
        $hadPin   = $row && $row['pin_hash'] !== null;

        $errors = [];
        if (!$row || !password_verify($password, $row['password_hash'])) {
            $errors[] = 'Password akun salah.';
        }
        if (!preg_match('/^\d{6}$/', $pin)) {
            $errors[] = 'PIN harus tepat 6 angka.';
        } elseif (preg_match('/^(\d)\1{5}$/', $pin) || in_array($pin, self::WEAK, true)) {
            $errors[] = 'PIN terlalu mudah ditebak. Hindari angka berulang atau berurutan.';
        }
        if ($pin !== $confirm) {
            $errors[] = 'Konfirmasi PIN tidak sama.';
        }

        if ($errors) {
            AuditService::log('pin_change_failed', 'user', (string) $user['id'], 'Gagal mengatur PIN');
            flash('error', implode("\n", $errors));
            redirect('/pin');
        }

        Account::setPin((int) $user['id'], password_hash($pin, PASSWORD_DEFAULT));
        AuditService::log($hadPin ? 'pin_changed' : 'pin_set', 'user', (string) $user['id'], $hadPin ? 'PIN diganti' : 'PIN dibuat');
        flash('success', 'PIN rahasia berhasil disimpan. Jangan bagikan PIN ini kepada siapa pun.');
        redirect('/dashboard');
    }
}