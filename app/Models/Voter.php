<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Models;

/** Data pemilih (voters) dan keikutsertaannya di pemilihan (election_voters). */
final class Voter
{
    public const PER_PAGE = 25;

    private const HAS_QR    = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';
    private const HAS_VOTED = 'EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';

    private static function like(string $q): string
    {
        return '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
    }

    // ------------------------------------------------------------------
    //  Data pemilih (master)
    // ------------------------------------------------------------------

    /** @return array{0:string,1:array<string,string>} */
    private static function filters(string $q, string $class, string $status): array
    {
        $w = [];
        $p = [];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = self::like($q);
            $p['q2'] = self::like($q);
        }
        if ($class !== '') {
            $w[] = 'v.class_name = :cls';
            $p['cls'] = $class;
        }
        if ($status === 'active') {
            $w[] = 'v.is_active = 1';
        } elseif ($status === 'inactive') {
            $w[] = 'v.is_active = 0';
        }
        return [$w ? ' WHERE ' . implode(' AND ', $w) : '', $p];
    }

    public static function count(string $q, string $class, string $status): int
    {
        [$where, $params] = self::filters($q, $class, $status);
        $st = db()->prepare('SELECT COUNT(*) FROM voters v' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function search(string $q, string $class, string $status, int $limit, int $offset): array
    {
        [$where, $params] = self::filters($q, $class, $status);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $st = db()->prepare(
            'SELECT v.*, (SELECT COUNT(*) FROM election_voters ev WHERE ev.voter_id = v.id) AS election_count
             FROM voters v' . $where . " ORDER BY v.class_name, v.full_name LIMIT {$limit} OFFSET {$offset}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function summary(): array
    {
        $r = db()->query('SELECT COUNT(*) AS total, COALESCE(SUM(is_active = 1), 0) AS active_total FROM voters')->fetch();
        return ['total' => (int) ($r['total'] ?? 0), 'active_total' => (int) ($r['active_total'] ?? 0)];
    }

    /** @return string[] */
    public static function classes(): array
    {
        $q = db()->query("SELECT DISTINCT class_name FROM voters WHERE class_name IS NOT NULL AND class_name <> '' ORDER BY class_name");
        return array_map('strval', $q->fetchAll(\PDO::FETCH_COLUMN));
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT v.*, (SELECT COUNT(*) FROM election_voters ev WHERE ev.voter_id = v.id) AS election_count
             FROM voters v WHERE v.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function numberExists(?string $nis, ?int $exceptId): bool
    {
        if ($nis === null) {
            return false;
        }
        $st = db()->prepare('SELECT id FROM voters WHERE student_number = :n LIMIT 1');
        $st->execute(['n' => $nis]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptId;
    }

    public static function create(?string $nis, string $name, ?string $class): int
    {
        $st = db()->prepare('INSERT INTO voters (student_number, full_name, class_name, is_active) VALUES (:n, :f, :c, 1)');
        $st->execute(['n' => $nis, 'f' => $name, 'c' => $class]);
        return (int) db()->lastInsertId();
    }

    public static function update(int $id, ?string $nis, string $name, ?string $class): void
    {
        $st = db()->prepare('UPDATE voters SET student_number = :n, full_name = :f, class_name = :c WHERE id = :id');
        $st->execute(['n' => $nis, 'f' => $name, 'c' => $class, 'id' => $id]);
    }

    public static function setActive(int $id, bool $active): void
    {
        $st = db()->prepare('UPDATE voters SET is_active = :a WHERE id = :id');
        $st->execute(['a' => $active ? 1 : 0, 'id' => $id]);
    }

    /** Hanya pemilih yang belum pernah didaftarkan ke pemilihan mana pun yang boleh dihapus. */
    public static function delete(int $id): bool
    {
        $st = db()->prepare(
            'DELETE FROM voters WHERE id = :id AND NOT EXISTS (SELECT 1 FROM election_voters ev WHERE ev.voter_id = :id2)'
        );
        $st->execute(['id' => $id, 'id2' => $id]);
        return $st->rowCount() === 1;
    }

    /** Hapus seluruh data pemilih dan keterkaitannya, tetapi tidak menghapus suara pemilihan. */
    public static function deleteAll(): array
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $counts = [
                'voters' => (int) $pdo->query('SELECT COUNT(*) FROM voters')->fetchColumn(),
                'registrations' => (int) $pdo->query('SELECT COUNT(*) FROM election_voters')->fetchColumn(),
                'qr_tokens' => (int) $pdo->query('SELECT COUNT(*) FROM qr_tokens')->fetchColumn(),
                'participation' => (int) $pdo->query('SELECT COUNT(*) FROM voter_participation')->fetchColumn(),
            ];

            $pdo->exec('DELETE FROM voter_participation');
            $pdo->exec('DELETE FROM qr_tokens');
            $pdo->exec('DELETE FROM election_voters');
            $pdo->exec('DELETE FROM voters');
            $pdo->commit();
            return $counts;
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
    }

    /** @return string 'added' | 'updated' | 'same' */
    public static function upsert(string $nis, string $name, ?string $class): string
    {
        $st = db()->prepare('SELECT id, full_name, class_name FROM voters WHERE student_number = :n LIMIT 1');
        $st->execute(['n' => $nis]);
        $row = $st->fetch();
        if (!$row) {
            self::create($nis, $name, $class);
            return 'added';
        }
        if ((string) $row['full_name'] === $name && (string) ($row['class_name'] ?? '') === (string) ($class ?? '')) {
            return 'same';
        }
        $u = db()->prepare('UPDATE voters SET full_name = :f, class_name = :c WHERE id = :id');
        $u->execute(['f' => $name, 'c' => $class, 'id' => (int) $row['id']]);
        return 'updated';
    }

    // ------------------------------------------------------------------
    //  Pemilih di dalam satu pemilihan
    // ------------------------------------------------------------------

    /** @return array{0:string,1:array<string,mixed>} */
    private static function evWhere(int $electionId, string $q, string $filter): array
    {
        $w = ['ev.election_id = :e'];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2 OR v.class_name LIKE :q3)';
            $like = self::like($q);
            $p['q1'] = $like;
            $p['q2'] = $like;
            $p['q3'] = $like;
        }
        if ($filter === 'noqr') {
            $w[] = 'v.is_active = 1 AND NOT ' . self::HAS_QR;
        } elseif ($filter === 'hasqr') {
            $w[] = self::HAS_QR;
        } elseif ($filter === 'voted') {
            $w[] = self::HAS_VOTED;
        } elseif ($filter === 'notvoted') {
            $w[] = 'NOT ' . self::HAS_VOTED;
        }
        return [' WHERE ' . implode(' AND ', $w), $p];
    }

    public static function countInElection(int $electionId, string $q, string $filter): int
    {
        [$where, $params] = self::evWhere($electionId, $q, $filter);
        $st = db()->prepare('SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function inElection(int $electionId, string $q, string $filter, int $limit, int $offset): array
    {
        [$where, $params] = self::evWhere($electionId, $q, $filter);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $sql = 'SELECT ev.id AS ev_id, v.id AS voter_id, v.student_number, v.full_name, v.class_name, v.is_active,
                  (SELECT MAX(t.created_at) FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL) AS qr_at,
                  ' . self::HAS_VOTED . ' AS has_voted
                FROM election_voters ev JOIN voters v ON v.id = ev.voter_id' . $where
             . " ORDER BY v.class_name, v.full_name LIMIT {$limit} OFFSET {$offset}";
        $st = db()->prepare($sql);
        $st->execute($params);
        return $st->fetchAll();
    }

    /** @return array{total:int,active_total:int,with_qr:int,voted:int} */
    public static function electionStats(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT COUNT(*) AS total,
                    COALESCE(SUM(v.is_active = 1), 0) AS active_total,
                    COALESCE(SUM(v.is_active = 1 AND ' . self::HAS_QR . '), 0) AS with_qr,
                    COALESCE(SUM(' . self::HAS_VOTED . '), 0) AS voted
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id WHERE ev.election_id = :e'
        );
        $st->execute(['e' => $electionId]);
        $r = $st->fetch() ?: [];
        return [
            'total'        => (int) ($r['total'] ?? 0),
            'active_total' => (int) ($r['active_total'] ?? 0),
            'with_qr'      => (int) ($r['with_qr'] ?? 0),
            'voted'        => (int) ($r['voted'] ?? 0),
        ];
    }

    public static function countActiveInElection(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1'
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** Pemilih aktif di pemilihan ini yang belum punya QR aktif. */
    public static function countWithoutQr(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 AND NOT ' . self::HAS_QR
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** @return array{0:string,1:array<string,mixed>} */
    private static function availWhere(int $electionId, string $q, string $class): array
    {
        $w = [
            'v.is_active = 1',
            'NOT EXISTS (SELECT 1 FROM election_voters ev WHERE ev.election_id = :e AND ev.voter_id = v.id)',
        ];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $like = self::like($q);
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            $w[] = 'v.class_name = :cls';
            $p['cls'] = $class;
        }
        return [' WHERE ' . implode(' AND ', $w), $p];
    }

    public static function countAvailable(int $electionId, string $q, string $class): int
    {
        [$where, $params] = self::availWhere($electionId, $q, $class);
        $st = db()->prepare('SELECT COUNT(*) FROM voters v' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function available(int $electionId, string $q, string $class, int $limit): array
    {
        [$where, $params] = self::availWhere($electionId, $q, $class);
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT v.id, v.student_number, v.full_name, v.class_name FROM voters v' . $where
            . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function addAll(int $electionId): int
    {
        $e = (int) $electionId;
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v WHERE v.is_active = 1"
        );
        $st->execute();
        return $st->rowCount();
    }

    public static function addByClass(int $electionId, string $class): int
    {
        $e = (int) $electionId;
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v
             WHERE v.is_active = 1 AND v.class_name = :c"
        );
        $st->execute(['c' => $class]);
        return $st->rowCount();
    }

    /** @param int[] $ids */
    public static function addSelected(int $electionId, array $ids): int
    {
        $ids = array_values(array_map('intval', $ids));
        if (!$ids) {
            return 0;
        }
        $e  = (int) $electionId;
        $in = implode(',', array_fill(0, count($ids), '?'));
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v
             WHERE v.is_active = 1 AND v.id IN ({$in})"
        );
        $st->execute($ids);
        return $st->rowCount();
    }

    /** Gagal (false) jika pemilih sudah memberikan suara. */
    public static function removeFromElection(int $evId, int $electionId): bool
    {
        $st = db()->prepare(
            'DELETE FROM election_voters WHERE id = :id AND election_id = :e
             AND NOT EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = :id2)'
        );
        $st->execute(['id' => $evId, 'e' => $electionId, 'id2' => $evId]);
        return $st->rowCount() === 1;
    }

    /**
     * Siapa yang perlu dibuatkan QR. Pemilih nonaktif dan yang sudah memilih tidak pernah ikut.
     * @param string $scope 'missing' (belum punya QR) | 'one' (satu pemilih) | 'all' (semua, terbitkan ulang)
     * @return array<int,array{ev_id:int,name:string,class_name:?string,nis:string}>
     */
    public static function qrTargets(int $electionId, string $scope, ?int $evId): array
    {
        $sql = 'SELECT ev.id AS ev_id, v.full_name AS name, v.class_name AS class_name, v.student_number AS nis
                FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
                WHERE ev.election_id = :e AND v.is_active = 1 AND NOT ' . self::HAS_VOTED;
        $params = ['e' => $electionId];
        if ($scope === 'missing') {
            $sql .= ' AND NOT ' . self::HAS_QR;
        } elseif ($scope === 'one') {
            $sql .= ' AND ev.id = :ev';
            $params['ev'] = (int) $evId;
        }
        $sql .= ' ORDER BY v.class_name, v.full_name';
        $st = db()->prepare($sql);
        $st->execute($params);
        return $st->fetchAll();
    }
}