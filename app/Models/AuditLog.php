<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Models;

/** Membaca riwayat aktivitas (audit_logs). Penulisan log tetap lewat AuditService. */
final class AuditLog
{
    private const JOIN = ' FROM audit_logs a LEFT JOIN users u ON u.id = a.user_id';

    /** @return array{0:string,1:array<string,string>} */
    private static function where(string $q): array
    {
        if ($q === '') {
            return ['', []];
        }
        $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
        return [
            ' WHERE (a.action LIKE :q1 OR a.description LIKE :q2 OR u.username LIKE :q3 OR a.ip_address LIKE :q4)',
            ['q1' => $like, 'q2' => $like, 'q3' => $like, 'q4' => $like],
        ];
    }

    public static function count(string $q): int
    {
        [$where, $params] = self::where($q);
        $st = db()->prepare('SELECT COUNT(*)' . self::JOIN . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function search(string $q, int $limit, int $offset): array
    {
        [$where, $params] = self::where($q);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $st = db()->prepare(
            'SELECT a.id, a.action, a.description, a.ip_address, a.created_at, u.username, u.full_name'
            . self::JOIN . $where . " ORDER BY a.id DESC LIMIT {$limit} OFFSET {$offset}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function recent(int $limit = 6): array
    {
        return self::search('', $limit, 0);
    }

    /** Kelas warna lencana untuk jenis aktivitas. */
    public static function badgeClass(string $action): string
    {
        $bad = ['login_failed', 'login_locked', 'access_denied', 'password_change_failed', 'pin_change_failed', 'result_pin_failed', 'result_locked', 'result_blocked', 'login_busy'];
        if (in_array($action, $bad, true)) {
            return 'text-bg-danger';
        }
        if (in_array($action, ['login_success', 'logout'], true)) {
            return 'text-bg-secondary';
        }
        return 'text-bg-info';
    }
}