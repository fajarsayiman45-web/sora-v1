<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/** Pengaturan umum aplikasi (tabel system_settings). */
final class SettingService
{
    public static function get(string $key, string $default = ''): string
    {
        try {
            $st = db()->prepare('SELECT setting_value FROM system_settings WHERE setting_key = :k LIMIT 1');
            $st->execute(['k' => $key]);
            $v = $st->fetchColumn();
            return ($v === false || $v === null) ? $default : (string) $v;
        } catch (\Throwable $e) {
            return $default;
        }
    }

    public static function set(string $key, string $value): void
    {
        $st = db()->prepare(
            'INSERT INTO system_settings (setting_key, setting_value) VALUES (:k, :v)
             ON DUPLICATE KEY UPDATE setting_value = :v2'
        );
        $st->execute(['k' => $key, 'v' => $value, 'v2' => $value]);
    }
}