<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Services;

/**
 * Aturan "1 akun = 1 perangkat" untuk akun Panitia (admin) dan Kepala Sekolah.
 * Penanda perangkat disimpan di users.session_token. Super Admin sengaja dikecualikan
 * supaya tidak bisa terkunci sendiri (tidak ada yang bisa mereset Super Admin).
 */
final class SessionGuard
{
    /** Peran yang dibatasi satu perangkat, sekaligus peran yang boleh direset oleh Super Admin. */
    public const ROLES = ['admin', 'kepala_sekolah'];

    /** Apakah kolom session_token sudah ada di database? Bila belum, aturan ini tidak dijalankan (tidak ada yang terkunci). */
    public static function enabled(): bool
    {
        static $ok = null;
        if ($ok === null) {
            try {
                $ok = (bool) db()->query("SHOW COLUMNS FROM users LIKE 'session_token'")->fetch();
            } catch (\Throwable $e) {
                $ok = false;
            }
        }
        return $ok;
    }

    public static function appliesTo(string $role): bool
    {
        return in_array($role, self::ROLES, true) && self::enabled();
    }

    /** Lama tidak aktif (detik) sebelum sebuah login dianggap sudah mati. Sama dengan batas sesi di AuthMiddleware. */
    public static function idleSeconds(): int
    {
        return max(60, (int) config('security.session_lifetime', 120) * 60);
    }

    /** Mengklaim akun untuk satu perangkat. False bila akun masih dipakai perangkat lain. Atomik (satu perintah SQL). */
    public static function claim(int $userId, string $token): bool
    {
        $sec = self::idleSeconds();
        $st  = db()->prepare(
            "UPDATE users SET session_token = :t, session_seen_at = NOW()
             WHERE id = :id
               AND (session_token IS NULL OR session_seen_at IS NULL
                    OR session_seen_at < (NOW() - INTERVAL {$sec} SECOND))"
        );
        $st->execute(['t' => $token, 'id' => $userId]);
        return $st->rowCount() === 1;
    }

    /** Apakah perangkat ini masih pemegang sah akun? */
    public static function matches(int $userId, string $token): bool
    {
        $st = db()->prepare('SELECT session_token FROM users WHERE id = :id LIMIT 1');
        $st->execute(['id' => $userId]);
        $cur = $st->fetchColumn();
        return is_string($cur) && $cur !== '' && hash_equals($cur, $token);
    }

    /** Menandai perangkat ini masih aktif. */
    public static function touch(int $userId, string $token): void
    {
        $st = db()->prepare('UPDATE users SET session_seen_at = NOW() WHERE id = :id AND session_token = :t');
        $st->execute(['id' => $userId, 't' => $token]);
    }

    /** Melepas akun saat logout. Hanya jika penandanya masih milik perangkat ini. */
    public static function release(int $userId, string $token): void
    {
        $st = db()->prepare('UPDATE users SET session_token = NULL, session_seen_at = NULL WHERE id = :id AND session_token = :t');
        $st->execute(['id' => $userId, 't' => $token]);
    }

    private static function roleList(): string
    {
        return "'" . implode("','", self::ROLES) . "'";
    }

    /** Daftar akun Panitia dan Kepala Sekolah beserta status login mereka (untuk halaman Reset Login). */
    public static function rows(): array
    {
        $roles = self::roleList();
        if (!self::enabled()) {
            $sql = "SELECT u.id, u.full_name, u.username, u.is_active, u.last_login_at,
                           NULL AS session_seen_at, 0 AS has_token, 0 AS busy, r.role_code
                    FROM users u JOIN roles r ON r.id = u.role_id
                    WHERE r.role_code IN ({$roles}) ORDER BY r.id, u.full_name";
            return db()->query($sql)->fetchAll();
        }
        $sec = self::idleSeconds();
        $sql = "SELECT u.id, u.full_name, u.username, u.is_active, u.last_login_at, u.session_seen_at,
                       (u.session_token IS NOT NULL) AS has_token,
                       (u.session_token IS NOT NULL AND u.session_seen_at >= (NOW() - INTERVAL {$sec} SECOND)) AS busy,
                       r.role_code
                FROM users u JOIN roles r ON r.id = u.role_id
                WHERE r.role_code IN ({$roles}) ORDER BY r.id, u.full_name";
        return db()->query($sql)->fetchAll();
    }

    /** Reset login satu akun (hanya Panitia / Kepala Sekolah). Perangkat yang sedang login ikut keluar saat klik berikutnya. */
    public static function clear(int $userId): int
    {
        $roles = self::roleList();
        $st = db()->prepare(
            "UPDATE users u JOIN roles r ON r.id = u.role_id
             SET u.session_token = NULL, u.session_seen_at = NULL
             WHERE u.id = :id AND r.role_code IN ({$roles})"
        );
        $st->execute(['id' => $userId]);
        return $st->rowCount();
    }

    /** Reset login semua akun Panitia dan Kepala Sekolah. */
    public static function clearAll(): int
    {
        $roles = self::roleList();
        $st = db()->query(
            "UPDATE users u JOIN roles r ON r.id = u.role_id
             SET u.session_token = NULL, u.session_seen_at = NULL
             WHERE r.role_code IN ({$roles}) AND u.session_token IS NOT NULL"
        );
        return $st->rowCount();
    }
}