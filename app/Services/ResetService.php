<?php
// NESTA-FASE19
declare(strict_types=1);

namespace App\Services;

use App\Models\Election;

/**
 * Reset pemilihan UNTUK UJI COBA: mengosongkan suara dan hak pilih yang terpakai.
 * Untuk pemilihan sungguhan, matikan dengan ALLOW_RESET=false di file .env.
 */
final class ResetService
{
    public static function allowed(): bool
    {
        return filter_var(env('ALLOW_RESET', 'true'), FILTER_VALIDATE_BOOLEAN);
    }

    public static function canReset(array $e): bool
    {
        return !Election::isPramukaDemo($e)
            && in_array((string) $e['status'], ['active', 'closed', 'published'], true);
    }

    public static function overview(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.is_demo, e.status, e.end_at,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted,
                  (SELECT COUNT(*) FROM votes v WHERE v.election_id = e.id) AS vote_rows
                FROM elections e
                WHERE e.status <> 'draft' AND e.election_code <> :protected_code
                ORDER BY e.created_at DESC, e.id DESC";
        $st = db()->prepare($sql);
        $st->execute(['protected_code' => Election::PRAMUKA_DEMO_ELECTION_CODE]);
        return $st->fetchAll();
    }

    /** @return array{ok:bool,message:string} */
    public static function reset(array $e): array
    {
        if (Election::isPramukaDemo($e)) {
            return ['ok' => false, 'message' => 'Pemilihan DEMO Pratama dikecualikan dari Reset Pemilihan.'];
        }
        if (!self::canReset($e)) {
            return ['ok' => false, 'message' => 'Hanya pemilihan berstatus Berlangsung, Ditutup, atau Hasil dibuka yang bisa direset.'];
        }
        $eid = (int) $e['id'];
        $pdo = db();
        $now = time();
        $extend = strtotime((string) $e['end_at']) < $now + 3600;
        $newEnd = date('Y-m-d H:i:s', $now + 86400);
        $newExp = date('Y-m-d H:i:s', $now + 2 * 86400);

        $pdo->beginTransaction();
        try {
            $s1 = $pdo->prepare('DELETE FROM votes WHERE election_id = :e');
            $s1->execute(['e' => $eid]);
            $votes = $s1->rowCount();

            $s2 = $pdo->prepare('DELETE FROM voter_participation WHERE election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)');
            $s2->execute(['e' => $eid]);
            $voters = $s2->rowCount();

            $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $eid]);

            if ($extend) {
                $pdo->prepare("UPDATE elections SET status = 'active', end_at = :x WHERE id = :e")->execute(['x' => $newEnd, 'e' => $eid]);
                $pdo->prepare(
                    'UPDATE qr_tokens SET expires_at = :x WHERE revoked_at IS NULL AND expires_at < :x2
                     AND election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)'
                )->execute(['x' => $newExp, 'x2' => $newExp, 'e' => $eid]);
            } else {
                $pdo->prepare("UPDATE elections SET status = 'active' WHERE id = :e")->execute(['e' => $eid]);
            }
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[reset] ' . $ex->getMessage());
            return ['ok' => false, 'message' => 'Reset gagal dan dibatalkan. Tidak ada data yang berubah.'];
        }

        $msg = $votes . ' baris suara dihapus, ' . $voters . ' hak pilih dikembalikan. Pemilihan berstatus Berlangsung lagi'
            . ($extend ? ' (waktu selesai diperpanjang 24 jam dari sekarang).' : '.');
        return ['ok' => true, 'message' => $msg];
    }
}