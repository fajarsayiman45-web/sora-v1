<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Services;

use App\Models\User;

final class AuthService
{
    public const LOGIN_ROLES = ['super_admin', 'admin', 'kepala_sekolah'];

    public static function roleLabel(string $role): string
    {
        return [
            'super_admin'    => 'Super Admin',
            'admin'          => 'Admin / Panitia',
            'kepala_sekolah' => 'Kepala Sekolah',
            'pemilih'        => 'Pemilih',
        ][$role] ?? $role;
    }

    /** Apakah username atau IP ini sedang diblokir sementara karena terlalu banyak gagal login? */
    public static function isLocked(string $username, string $ip): bool
    {
        $max   = max(1, (int) config('security.login_max_attempts', 5));
        $maxIp = max($max, (int) config('security.login_max_attempts_ip', 20));
        $mins  = max(1, (int) config('security.lockout_minutes', 15));

        $sql = "SELECT SUM(identifier = :u) AS by_user, SUM(ip_address = :ip) AS by_ip
                FROM login_attempts
                WHERE attempt_type = 'admin' AND success = 0
                  AND created_at > (NOW() - INTERVAL {$mins} MINUTE)";
        $st = db()->prepare($sql);
        $st->execute(['u' => $username, 'ip' => $ip]);
        $r = $st->fetch();

        return (int) ($r['by_user'] ?? 0) >= $max || (int) ($r['by_ip'] ?? 0) >= $maxIp;
    }

    public static function recordAttempt(string $username, string $ip, bool $success): void
    {
        $st = db()->prepare(
            "INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES (:u, 'admin', :ip, :s)"
        );
        $st->execute(['u' => substr($username, 0, 100), 'ip' => $ip, 's' => $success ? 1 : 0]);
    }

    public static function clearFailures(string $username): void
    {
        $st = db()->prepare("DELETE FROM login_attempts WHERE identifier = :u AND attempt_type = 'admin' AND success = 0");
        $st->execute(['u' => substr($username, 0, 100)]);
    }

    /** Mengembalikan data user jika username/password benar dan akun boleh login; selain itu null. */
    public static function attempt(string $username, string $password): ?array
    {
        $user = User::findByUsername($username);
        // Selalu menjalankan password_verify agar waktu respons tidak membocorkan keberadaan username.
        $hash  = $user['password_hash'] ?? self::dummyHash();
        $valid = password_verify($password, $hash);

        if (!$user || !$valid) {
            return null;
        }
        if ((int) $user['is_active'] !== 1) {
            return null;
        }
        if (!in_array($user['role_code'], self::LOGIN_ROLES, true)) {
            return null;
        }
        return $user;
    }

    /** $deviceToken: penanda perangkat untuk aturan 1 akun 1 perangkat (null untuk Super Admin). */
    public static function login(array $user, ?string $deviceToken = null): void
    {
        session_regenerate_id(true);
        $_SESSION['auth'] = [
            'id'          => (int) $user['id'],
            'name'        => $user['full_name'],
            'username'    => $user['username'],
            'role'        => $user['role_code'],
            'must_change' => (int) $user['must_change_password'] === 1,
            'dev'         => $deviceToken ?? '',
        ];
        $_SESSION['last_activity'] = time();
        $_SESSION['dev_touch']     = time();
        $_SESSION['_csrf']         = bin2hex(random_bytes(32));

        if (password_needs_rehash($user['password_hash'], PASSWORD_DEFAULT)) {
            User::rehash((int) $user['id'], password_hash($_POST['password'] ?? '', PASSWORD_DEFAULT));
        }
        User::touchLogin((int) $user['id']);
    }

    public static function logout(): void
    {
        // Lepas penanda perangkat (jika ada) agar akun bisa dipakai login lagi.
        $a = $_SESSION['auth'] ?? null;
        if (is_array($a) && !empty($a['dev'])) {
            try {
                SessionGuard::release((int) $a['id'], (string) $a['dev']);
            } catch (\Throwable $e) {
                error_log('[session] ' . $e->getMessage());
            }
        }
        $_SESSION = [];
        session_regenerate_id(true);
    }

    private static function dummyHash(): string
    {
        static $h = null;
        return $h ??= password_hash('nesta-dummy-password', PASSWORD_DEFAULT);
    }
}