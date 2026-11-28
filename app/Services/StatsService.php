<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Services;

use App\Models\AuditLog;

/** Angka ringkasan untuk dashboard. */
final class StatsService
{
    public static function summary(string $role, int $userId): array
    {
        $pdo = db();
        $s = [
            'users'     => [],
            'elections' => [],
            'voters'    => 0,
            'failed24'  => 0,
            'recent'    => [],
            'has_pin'   => false,
        ];

        $q = $pdo->query(
            'SELECT r.role_code, COUNT(*) AS c FROM users u JOIN roles r ON r.id = u.role_id
             WHERE u.is_active = 1 GROUP BY r.role_code'
        );
        foreach ($q as $r) {
            $s['users'][$r['role_code']] = (int) $r['c'];
        }

        $q = $pdo->query('SELECT status, COUNT(*) AS c FROM elections GROUP BY status');
        foreach ($q as $r) {
            $s['elections'][$r['status']] = (int) $r['c'];
        }

        $s['voters'] = (int) $pdo->query('SELECT COUNT(*) FROM voters WHERE is_active = 1')->fetchColumn();

        $s['failed24'] = (int) $pdo->query(
            'SELECT COUNT(*) FROM login_attempts WHERE success = 0 AND created_at > (NOW() - INTERVAL 1 DAY)'
        )->fetchColumn();

        if ($role === 'super_admin') {
            $s['recent'] = AuditLog::recent(6);
        }
        if ($role === 'kepala_sekolah') {
            $st = $pdo->prepare('SELECT pin_hash IS NOT NULL FROM users WHERE id = :id');
            $st->execute(['id' => $userId]);
            $s['has_pin'] = (bool) $st->fetchColumn();
        }
        return $s;
    }
}