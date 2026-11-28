<?php
// NESTA-FASE15
declare(strict_types=1);

namespace App\Services;

/**
 * Daftar pemilih per pemilihan untuk halaman Monitoring.
 * Hanya memakai status SUDAH / BELUM memilih (tabel voter_participation).
 * Tidak menyentuh tabel votes dan tidak menampilkan jam memilih.
 */
final class ParticipantService
{
    private const VOTED  = 'EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';
    private const HAS_QR = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';

    /** @return array{active:int,voted:int,pending:int} */
    public static function counts(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT COALESCE(SUM(v.is_active = 1), 0) AS active_total,
                    COALESCE(SUM(' . self::VOTED . '), 0) AS voted,
                    COALESCE(SUM(v.is_active = 1 AND NOT ' . self::VOTED . '), 0) AS pending
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e'
        );
        $st->execute(['e' => $electionId]);
        $r = $st->fetch() ?: [];
        return [
            'active'  => (int) ($r['active_total'] ?? 0),
            'voted'   => (int) ($r['voted'] ?? 0),
            'pending' => (int) ($r['pending'] ?? 0),
        ];
    }

    /** @return string[] nama kelas yang ada di pemilihan ini */
    public static function classNames(int $electionId): array
    {
        $none = db()->quote(PendingService::NO_CLASS);
        $st = db()->prepare(
            "SELECT DISTINCT COALESCE(NULLIF(v.class_name, ''), {$none}) AS cname
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e ORDER BY cname"
        );
        $st->execute(['e' => $electionId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** @param string $filter active | voted */
    public static function rows(int $electionId, string $filter, string $q, string $class, int $limit): array
    {
        $w = ['ev.election_id = :e'];
        $p = ['e' => $electionId];
        if ($filter === 'voted') {
            $w[] = self::VOTED;
        } else {
            $w[] = 'v.is_active = 1';
        }
        if ($q !== '') {
            $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            if ($class === PendingService::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name, v.is_active,
                    ' . self::VOTED . ' AS has_voted, ' . self::HAS_QR . ' AS has_qr
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($p);
        return $st->fetchAll();
    }
}