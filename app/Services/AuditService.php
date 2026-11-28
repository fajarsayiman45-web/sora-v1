<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Services;

final class AuditService
{
    public static function log(
        string $action,
        ?string $entityType = null,
        ?string $entityId = null,
        ?string $description = null,
        ?int $userId = null
    ): void {
        try {
            $uid = $userId ?? ($_SESSION['auth']['id'] ?? null);
            $st = db()->prepare(
                'INSERT INTO audit_logs (user_id, action, entity_type, entity_id, description, ip_address, user_agent)
                 VALUES (:u, :a, :t, :i, :d, :ip, :ua)'
            );
            $st->execute([
                'u'  => $uid,
                'a'  => substr($action, 0, 80),
                't'  => $entityType !== null ? substr($entityType, 0, 60) : null,
                'i'  => $entityId !== null ? substr($entityId, 0, 40) : null,
                'd'  => $description !== null ? substr($description, 0, 255) : null,
                'ip' => client_ip(),
                'ua' => substr((string) ($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 255),
            ]);
        } catch (\Throwable $e) {
            error_log('[audit] ' . $e->getMessage());
        }
    }
}