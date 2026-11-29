<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Services;

/**
 * Proses memilih.
 *  - Identitas pemilih hanya ada di session (ev_id + hash token), tidak pernah masuk tabel votes.
 *  - Hak pilih (voter_participation) dan suara (votes) disimpan dalam SATU transaksi.
 *  - Satu hak pilih per orang dijaga indeks unik database (uq_participation_ev), bukan hanya kode PHP.
 */
final class VotingService
{
    private const IDLE_SECONDS = 1800;   // 30 menit tanpa aktivitas: sesi memilih berakhir

    /** @return array{row:array,state:string,th:string}|null null jika tidak ada sesi memilih yang sah */
    public static function current(): ?array
    {
        $v = $_SESSION['voter'] ?? null;
        if (!is_array($v) || empty($v['ev_id']) || empty($v['th'])) {
            return null;
        }
        if (time() - (int) ($v['at'] ?? 0) > self::IDLE_SECONDS) {
            unset($_SESSION['voter']);
            return null;
        }
        $row = self::fetch((int) $v['ev_id'], (string) $v['th'], false);
        if ($row === null) {
            unset($_SESSION['voter']);
            return null;
        }
        $_SESSION['voter']['at'] = time();
        return ['row' => $row, 'state' => QRService::state($row), 'th' => (string) $v['th']];
    }

    /** MySQL 8 mengunci baris pemilih saja; MariaDB belum mengenal "OF" sehingga memakai FOR UPDATE biasa. */
    private static function lockClause(): string
    {
        $v = (string) db()->getAttribute(\PDO::ATTR_SERVER_VERSION);
        return stripos($v, 'mariadb') !== false ? ' FOR UPDATE' : ' FOR UPDATE OF ev';
    }

    private static function fetch(int $evId, string $tokenHash, bool $lock): ?array
    {
        $sql = 'SELECT ev.id AS ev_id, t.expires_at, t.revoked_at,
                       v.full_name, v.class_name, v.is_active AS voter_active,
                       e.id AS election_id, e.election_code, e.election_name, e.is_demo AS is_demo,
                       e.description AS election_desc, e.status AS election_status, e.start_at, e.end_at,
                       EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id) AS has_voted
                FROM qr_tokens t
                JOIN election_voters ev ON ev.id = t.election_voter_id
                JOIN voters v ON v.id = ev.voter_id
                JOIN elections e ON e.id = ev.election_id
                WHERE t.token_hash = :h AND ev.id = :ev LIMIT 1'
            . ($lock ? self::lockClause() : '');
        $st = db()->prepare($sql);
        $st->execute(['h' => $tokenHash, 'ev' => $evId]);
        $row = $st->fetch();
        return $row ?: null;
    }

    /**
     * @param array<int,int> $choices kategori => pilihan
     * @return string|null null jika berhasil; selain itu kode kegagalan
     *         (nosession | voted | notstarted | closed | revoked | expired | inactive | incomplete | error)
     */
    public static function cast(int $evId, string $tokenHash, array $choices): ?string
    {
        $pdo = db();
        $pdo->exec('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
        $pdo->beginTransaction();
        try {
            $row = self::fetch($evId, $tokenHash, true);
            if ($row === null) {
                $pdo->rollBack();
                return 'nosession';
            }
            $state = QRService::state($row);
            if ($state !== 'ok') {
                $pdo->rollBack();
                return $state;
            }

            $eid = (int) $row['election_id'];
            $st = $pdo->prepare('SELECT id, category_id FROM ballot_options WHERE election_id = :e AND is_active = 1');
            $st->execute(['e' => $eid]);
            $catOf  = [];
            $needed = [];
            foreach ($st->fetchAll() as $o) {
                $catOf[(int) $o['id']] = (int) $o['category_id'];
                $needed[(int) $o['category_id']] = true;
            }
            if (!$needed) {
                $pdo->rollBack();
                return 'incomplete';
            }

            $picked = [];
            foreach (array_keys($needed) as $cid) {
                $oid = (int) ($choices[$cid] ?? 0);
                if (!isset($catOf[$oid]) || $catOf[$oid] !== $cid) {
                    $pdo->rollBack();
                    return 'incomplete';
                }
                $picked[] = $oid;
            }

            $pdo->prepare("INSERT INTO voter_participation (election_voter_id, used_at, status) VALUES (:ev, NOW(), 'used')")
                ->execute(['ev' => $evId]);

            // Suara tidak membawa identitas: id acak, dan waktu hanya dibulatkan ke jam.
            $ins  = $pdo->prepare('INSERT INTO votes (id, election_id, ballot_option_id, cast_hour) VALUES (:id, :e, :o, :h)');
            $hour = date('Y-m-d H:00:00');
            shuffle($picked);
            foreach ($picked as $oid) {
                $ins->execute(['id' => bin2hex(random_bytes(16)), 'e' => $eid, 'o' => $oid, 'h' => $hour]);
            }

            $pdo->commit();
            return null;
        } catch (\PDOException $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            if ((string) $e->getCode() === '23000') {
                return 'voted';   // indeks unik: hak pilih sudah dipakai
            }
            error_log('[vote] ' . $e->getMessage());
            return 'error';
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[vote] ' . $e->getMessage());
            return 'error';
        }
    }
}