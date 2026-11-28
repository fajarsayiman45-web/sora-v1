<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Models;

/** Pengelolaan akun pengguna panel (Super Admin, Admin/Panitia, Kepala Sekolah). */
final class Account
{
    public static function all(): array
    {
        $sql = "SELECT u.id, u.full_name, u.username, u.email, u.is_active, u.last_login_at,
                       u.created_at, u.must_change_password, (u.pin_hash IS NOT NULL) AS has_pin, r.role_code
                FROM users u JOIN roles r ON r.id = u.role_id
                ORDER BY r.id, u.full_name";
        return db()->query($sql)->fetchAll();
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT u.id, u.full_name, u.username, u.email, u.is_active, u.last_login_at, u.created_at,
                    (u.pin_hash IS NOT NULL) AS has_pin, r.role_code
             FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function usernameExists(string $username): bool
    {
        $st = db()->prepare('SELECT 1 FROM users WHERE username = :u LIMIT 1');
        $st->execute(['u' => $username]);
        return (bool) $st->fetchColumn();
    }

    public static function roleId(string $code): ?int
    {
        $st = db()->prepare('SELECT id FROM roles WHERE role_code = :c LIMIT 1');
        $st->execute(['c' => $code]);
        $id = $st->fetchColumn();
        return $id === false ? null : (int) $id;
    }

    public static function create(string $roleCode, string $name, string $username, ?string $email, string $hash): int
    {
        $roleId = self::roleId($roleCode);
        if ($roleId === null) {
            throw new \RuntimeException('Peran tidak ditemukan: ' . $roleCode);
        }
        $st = db()->prepare(
            'INSERT INTO users (role_id, full_name, username, email, password_hash, must_change_password, is_active)
             VALUES (:r, :n, :u, :e, :h, 1, 1)'
        );
        $st->execute(['r' => $roleId, 'n' => $name, 'u' => $username, 'e' => $email, 'h' => $hash]);
        return (int) db()->lastInsertId();
    }

    public static function updateProfile(int $id, string $name, ?string $email): void
    {
        $st = db()->prepare('UPDATE users SET full_name = :n, email = :e WHERE id = :id');
        $st->execute(['n' => $name, 'e' => $email, 'id' => $id]);
    }

    public static function setActive(int $id, bool $active): void
    {
        $st = db()->prepare('UPDATE users SET is_active = :a WHERE id = :id');
        $st->execute(['a' => $active ? 1 : 0, 'id' => $id]);
    }

    /** Password sementara: pengguna wajib menggantinya saat login berikutnya. */
    public static function resetPassword(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h, must_change_password = 1 WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function setPin(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET pin_hash = :h WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function clearPin(int $id): void
    {
        $st = db()->prepare('UPDATE users SET pin_hash = NULL WHERE id = :id');
        $st->execute(['id' => $id]);
    }

    public static function randomPassword(int $length = 12): string
    {
        $all = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
        do {
            $out = '';
            for ($i = 0; $i < $length; $i++) {
                $out .= $all[random_int(0, strlen($all) - 1)];
            }
        } while (!preg_match('/[A-Za-z]/', $out) || !preg_match('/\d/', $out));
        return $out;
    }
}