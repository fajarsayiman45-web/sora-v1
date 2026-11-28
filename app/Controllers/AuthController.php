<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\User;
use App\Services\AuditService;
use App\Services\AuthService;
use App\Services\SessionGuard;

final class AuthController
{
    public function home(): void
    {
        redirect(auth_user() ? '/dashboard' : '/login');
    }

    public function showLogin(): void
    {
        View::render('auth/login', ['title' => 'Masuk'], 'auth');
    }

    public function login(): void
    {
        $username = strtolower(trim((string) ($_POST['username'] ?? '')));
        $password = (string) ($_POST['password'] ?? '');
        $ip       = client_ip();

        $_SESSION['_old'] = ['username' => $username];

        if ($username === '' || $password === '' || strlen($username) > 50 || strlen($password) > 200) {
            flash('error', 'Username dan password wajib diisi.');
            redirect('/login');
        }

        if (AuthService::isLocked($username, $ip)) {
            AuditService::log('login_locked', 'user', null, 'Login diblokir sementara: ' . $username);
            flash('error', 'Terlalu banyak percobaan gagal. Coba lagi dalam '
                . (int) config('security.lockout_minutes', 15) . ' menit.');
            redirect('/login');
        }

        $user = AuthService::attempt($username, $password);
        if ($user === null) {
            AuthService::recordAttempt($username, $ip, false);
            AuditService::log('login_failed', 'user', null, 'Gagal login: ' . $username);
            flash('error', 'Username atau password salah.');
            redirect('/login');
        }

        AuthService::clearFailures($username);

        // Fase 30: 1 akun = 1 perangkat (Panitia dan Kepala Sekolah).
        // Pemeriksaan ini dilakukan SETELAH password benar, jadi orang asing tidak bisa menebak status akun.
        $deviceToken = null;
        if (SessionGuard::appliesTo((string) $user['role_code'])) {
            $deviceToken = bin2hex(random_bytes(32));
            if (!SessionGuard::claim((int) $user['id'], $deviceToken)) {
                AuditService::log('login_busy', 'user', (string) $user['id'],
                    'Login ditolak, akun sedang dipakai di perangkat lain: ' . $username, (int) $user['id']);
                flash('error', 'Akun ini sedang login di perangkat lain, jadi belum bisa dipakai di sini. '
                    . 'Keluar (logout) dulu dari perangkat itu, atau minta Super Admin menekan Reset Login.');
                redirect('/login');
            }
        }

        AuthService::login($user, $deviceToken);
        unset($_SESSION['_old']);
        AuditService::log('login_success', 'user', (string) $user['id'], 'Login berhasil', (int) $user['id']);

        redirect(!empty($_SESSION['auth']['must_change']) ? '/password/change' : '/dashboard');
    }

    public function logout(): void
    {
        $user = auth_user();
        AuditService::log('logout', 'user', (string) ($user['id'] ?? ''), 'Logout');
        AuthService::logout();
        flash('success', 'Anda telah keluar dengan aman.');
        redirect('/login');
    }

    public function showChangePassword(): void
    {
        View::render('auth/change_password', [
            'title'      => 'Ganti Password',
            'mustChange' => !empty($_SESSION['auth']['must_change']),
            'minLength'  => (int) config('security.password_min_length', 10),
        ], 'main');
    }

    public function changePassword(): void
    {
        $user    = auth_user();
        $row     = User::findById((int) $user['id']);
        $current = (string) ($_POST['current_password'] ?? '');
        $new     = (string) ($_POST['new_password'] ?? '');
        $confirm = (string) ($_POST['confirm_password'] ?? '');
        $min     = (int) config('security.password_min_length', 10);

        $errors = [];
        if (!$row || !password_verify($current, $row['password_hash'])) {
            $errors[] = 'Password saat ini salah.';
        }
        if (mb_strlen($new) < $min) {
            $errors[] = "Password baru minimal {$min} karakter.";
        }
        if (!preg_match('/[A-Za-z]/', $new) || !preg_match('/\d/', $new)) {
            $errors[] = 'Password baru harus mengandung huruf dan angka.';
        }
        if ($new !== $confirm) {
            $errors[] = 'Konfirmasi password tidak sama.';
        }
        if ($new === $current) {
            $errors[] = 'Password baru tidak boleh sama dengan password lama.';
        }
        if (strtolower($new) === strtolower((string) $user['username'])) {
            $errors[] = 'Password tidak boleh sama dengan username.';
        }

        if ($errors) {
            AuditService::log('password_change_failed', 'user', (string) $user['id'], 'Gagal ganti password');
            flash('error', implode("\n", $errors));
            redirect('/password/change');
        }

        User::updatePassword((int) $user['id'], password_hash($new, PASSWORD_DEFAULT));
        $_SESSION['auth']['must_change'] = false;
        session_regenerate_id(true);
        AuditService::log('password_changed', 'user', (string) $user['id'], 'Password berhasil diganti');
        flash('success', 'Password berhasil diganti.');
        redirect('/dashboard');
    }
}