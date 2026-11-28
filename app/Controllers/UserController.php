<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Services\AuditService;

final class UserController
{
    /** Peran yang boleh dibuat dan dikelola dari halaman ini. */
    private const MANAGEABLE = ['admin', 'kepala_sekolah'];

    private static function roleOptions(): array
    {
        return ['admin' => 'Admin / Panitia', 'kepala_sekolah' => 'Kepala Sekolah'];
    }

    public function index(): void
    {
        View::render('users/index', [
            'title' => 'Akun Pengguna',
            'users' => Account::all(),
            'me'    => auth_user(),
        ], 'main');
    }

    public function create(): void
    {
        View::render('users/create', [
            'title' => 'Tambah Akun',
            'roles' => self::roleOptions(),
        ], 'main');
    }

    public function store(): void
    {
        $input = [
            'full_name' => trim((string) ($_POST['full_name'] ?? '')),
            'username'  => strtolower(trim((string) ($_POST['username'] ?? ''))),
            'email'     => trim((string) ($_POST['email'] ?? '')),
            'role'      => (string) ($_POST['role'] ?? ''),
        ];
        $_SESSION['_old'] = $input;

        $errors = self::validateProfile($input['full_name'], $input['email']);
        if (!preg_match('/^[a-z0-9._-]{4,30}$/', $input['username'])) {
            $errors[] = 'Username 4-30 karakter: huruf kecil, angka, titik, garis bawah, atau strip.';
        }
        if (!in_array($input['role'], self::MANAGEABLE, true)) {
            $errors[] = 'Peran yang dipilih tidak valid.';
        }
        if (!$errors && Account::usernameExists($input['username'])) {
            $errors[] = 'Username sudah dipakai. Pilih username lain.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/users/create');
        }

        $temp = Account::randomPassword();
        try {
            $id = Account::create(
                $input['role'],
                $input['full_name'],
                $input['username'],
                $input['email'] !== '' ? $input['email'] : null,
                password_hash($temp, PASSWORD_DEFAULT)
            );
        } catch (\PDOException $e) {
            flash('error', 'Akun gagal disimpan. Username mungkin sudah dipakai.');
            redirect('/users/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('user_created', 'user', (string) $id, 'Membuat akun ' . $input['username'] . ' (' . $input['role'] . ')');
        flash('success', 'Akun ' . $input['username'] . ' berhasil dibuat.');
        flash('credential', $input['username'] . "\n" . $temp);
        redirect('/users');
    }

    public function edit(string $id): void
    {
        $row = $this->target($id);
        View::render('users/edit', [
            'title' => 'Kelola Akun',
            'row'   => $row,
        ], 'main');
    }

    public function update(string $id): void
    {
        $row   = $this->target($id);
        $name  = trim((string) ($_POST['full_name'] ?? ''));
        $email = trim((string) ($_POST['email'] ?? ''));
        $_SESSION['_old'] = ['full_name' => $name, 'email' => $email];

        $errors = self::validateProfile($name, $email);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/users/' . (int) $row['id'] . '/edit');
        }

        Account::updateProfile((int) $row['id'], $name, $email !== '' ? $email : null);
        unset($_SESSION['_old']);
        AuditService::log('user_updated', 'user', (string) $row['id'], 'Mengubah data akun ' . $row['username']);
        flash('success', 'Data akun berhasil disimpan.');
        redirect('/users');
    }

    public function toggle(string $id): void
    {
        $row    = $this->target($id);
        $enable = (int) $row['is_active'] !== 1;
        Account::setActive((int) $row['id'], $enable);
        AuditService::log(
            $enable ? 'user_activated' : 'user_deactivated',
            'user',
            (string) $row['id'],
            ($enable ? 'Mengaktifkan akun ' : 'Menonaktifkan akun ') . $row['username']
        );
        flash('success', 'Akun ' . $row['username'] . ($enable ? ' diaktifkan.' : ' dinonaktifkan.'));
        redirect('/users');
    }

    public function resetPassword(string $id): void
    {
        $row  = $this->target($id);
        $temp = Account::randomPassword();
        Account::resetPassword((int) $row['id'], password_hash($temp, PASSWORD_DEFAULT));
        AuditService::log('password_reset_by_admin', 'user', (string) $row['id'], 'Reset password akun ' . $row['username']);
        flash('success', 'Password akun ' . $row['username'] . ' sudah direset.');
        flash('credential', $row['username'] . "\n" . $temp);
        redirect('/users');
    }

    public function clearPin(string $id): void
    {
        $row = $this->target($id);
        if ($row['role_code'] !== 'kepala_sekolah') {
            abort(403, 'Hanya akun Kepala Sekolah yang memiliki PIN.');
        }
        Account::clearPin((int) $row['id']);
        AuditService::log('pin_cleared_by_admin', 'user', (string) $row['id'], 'Reset PIN akun ' . $row['username']);
        flash('success', 'PIN akun ' . $row['username'] . ' dihapus. Kepala Sekolah harus membuat PIN baru.');
        redirect('/users');
    }

    /** Mengambil akun target; menolak jika tidak ada, bukan peran yang boleh dikelola, atau akun sendiri. */
    private function target(string $id): array
    {
        $row = ctype_digit($id) ? Account::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Akun tidak ditemukan.');
        }
        if (!in_array($row['role_code'], self::MANAGEABLE, true)
            || (int) $row['id'] === (int) (auth_user()['id'] ?? 0)) {
            AuditService::log('access_denied', 'user', (string) $row['id'], 'Mencoba mengelola akun yang tidak diizinkan');
            abort(403, 'Akun ini tidak dapat dikelola dari halaman ini.');
        }
        return $row;
    }

    private static function validateProfile(string $name, string $email): array
    {
        $errors = [];
        $len = mb_strlen($name);
        if ($len < 3 || $len > 120) {
            $errors[] = 'Nama lengkap 3-120 karakter.';
        }
        if ($email !== '' && (mb_strlen($email) > 120 || !filter_var($email, FILTER_VALIDATE_EMAIL))) {
            $errors[] = 'Format email tidak valid.';
        }
        return $errors;
    }
}