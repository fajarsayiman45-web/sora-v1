<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Models;

final class User
{
    public static function findByUsername(string $username): ?array
    {
        $st = db()->prepare(
            'SELECT u.*, r.role_code FROM users u JOIN roles r ON r.id = u.role_id WHERE u.username = :u LIMIT 1'
        );
        $st->execute(['u' => $username]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function findById(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT u.*, r.role_code FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function stillValid(int $id): bool
    {
        $st = db()->prepare('SELECT is_active FROM users WHERE id = :id LIMIT 1');
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row && (int) $row['is_active'] === 1;
    }

    public static function touchLogin(int $id): void
    {
        $st = db()->prepare('UPDATE users SET last_login_at = NOW() WHERE id = :id');
        $st->execute(['id' => $id]);
    }

    public static function updatePassword(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h, must_change_password = 0 WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function rehash(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }
}