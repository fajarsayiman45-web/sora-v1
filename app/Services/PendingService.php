<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Services;

use App\Models\Category;
use App\Models\Election;
use App\Models\Voter;

/**
 * Siapa dan berapa pemilih aktif yang BELUM memakai hak pilih.
 * Hanya memakai tabel voter_participation (sudah / belum). Tidak menyentuh tabel votes.
 */
final class PendingService
{
    public const NO_CLASS = '(tanpa kelas)';

    private const NOT_VOTED = 'NOT EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';
    private const HAS_QR    = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';

    public static function countPending(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 AND ' . self::NOT_VOTED
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** @return array{active:int,voted:int,pending:int,pct:float} hanya pemilih aktif */
    public static function summary(int $electionId): array
    {
        $active  = Voter::countActiveInElection($electionId);
        $pending = self::countPending($electionId);
        $voted   = max(0, $active - $pending);
        return [
            'active'  => $active,
            'voted'   => $voted,
            'pending' => $pending,
            'pct'     => $active > 0 ? round($voted / $active * 100, 1) : 0.0,
        ];
    }

    /** Semua pemilihan selain Draf, dengan angka partisipasi. */
    public static function overview(): array
    {
        $out = [];
        foreach (Election::all() as $e) {
            if ((string) $e['status'] === 'draft') {
                continue;
            }
            $eid = (int) $e['id'];
            $s   = self::summary($eid);
            $out[] = [
                'id'         => $eid,
                'code'       => (string) $e['election_code'],
                'name'       => Election::displayName($e),
                'status'     => (string) $e['status'],
                'categories' => count(Category::forElection($eid)),
                'active'     => $s['active'],
                'voted'      => $s['voted'],
                'pending'    => $s['pending'],
                'pct'        => $s['pct'],
            ];
        }
        return $out;
    }

    /** @return array<int,array{name:string,total:int,pending:int,voted:int,pct:float}> */
    public static function classStats(int $electionId): array
    {
        $none = db()->quote(self::NO_CLASS);
        $st = db()->prepare(
            "SELECT COALESCE(NULLIF(v.class_name, ''), {$none}) AS cname, COUNT(*) AS total,
                    COALESCE(SUM(" . self::NOT_VOTED . "), 0) AS pending
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1
             GROUP BY cname ORDER BY cname"
        );
        $st->execute(['e' => $electionId]);
        $out = [];
        foreach ($st->fetchAll() as $r) {
            $t = (int) $r['total'];
            $p = (int) $r['pending'];
            $v = max(0, $t - $p);
            $out[] = ['name' => (string) $r['cname'], 'total' => $t, 'pending' => $p, 'voted' => $v, 'pct' => $t > 0 ? round($v / $t * 100, 1) : 0.0];
        }
        return $out;
    }

    /** Daftar pemilih aktif yang belum memilih. */
    public static function pendingList(int $electionId, string $q, string $class, int $limit): array
    {
        $w = ['ev.election_id = :e', 'v.is_active = 1', self::NOT_VOTED];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            if ($class === self::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT ev.id AS ev_id, v.student_number, v.full_name, v.class_name, ' . self::HAS_QR . ' AS has_qr
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($p);
        return $st->fetchAll();
    }
}