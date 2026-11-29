<?php
// NESTA-FASE33
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\CardDesign;
use App\Models\Election;

/** Ubah, lanjutkan, dan hapus pemilihan (khusus Super Admin; hak akses diatur di routes/web.php). */
final class ElectionAdminService
{
    public static function all(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.is_demo, e.status, e.start_at, e.end_at,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted
                FROM elections e
                WHERE e.election_code <> :protected_code
                ORDER BY e.created_at DESC, e.id DESC";
        $st = db()->prepare($sql);
        $st->execute(['protected_code' => Election::PRAMUKA_DEMO_ELECTION_CODE]);
        return $st->fetchAll();
    }

    /** Memperpanjang masa berlaku QR bila waktu selesai diundur (QR tidak pernah dipendekkan). */
    private static function extendQr(int $eid, string $end): void
    {
        $exp = date('Y-m-d H:i:s', (int) strtotime($end . ' +1 day'));
        $st = db()->prepare(
            'UPDATE qr_tokens SET expires_at = :x WHERE revoked_at IS NULL AND expires_at < :x2
             AND election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)'
        );
        $st->execute(['x' => $exp, 'x2' => $exp, 'e' => $eid]);
    }

    /** Ubah nama, deskripsi, dan jadwal. Status, suara, dan calon TIDAK berubah. */
    public static function updateInfo(array $e, string $name, ?string $desc, string $start, string $end): bool
    {
        $eid = (int) $e['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare('UPDATE elections SET election_name = :n, description = :d, start_at = :s, end_at = :en WHERE id = :id');
            $st->execute(['n' => $name, 'd' => $desc, 's' => $start, 'en' => $end, 'id' => $eid]);
            self::extendQr($eid, $end);
            $pdo->commit();
            return true;
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-update] ' . $ex->getMessage());
            return false;
        }
    }

    /** Melanjutkan pemilihan yang sudah DITUTUP menjadi Berlangsung lagi dengan waktu selesai baru. @return string|null pesan galat */
    public static function resume(array $e, string $newEnd): ?string
    {
        if ((string) $e['status'] !== 'closed') {
            return 'Hanya pemilihan berstatus Ditutup yang bisa dilanjutkan. Untuk yang hasilnya sudah dibuka, pakai menu Reset Pemilihan.';
        }
        $eid = (int) $e['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("UPDATE elections SET status = 'active', end_at = :en WHERE id = :id AND status = 'closed'");
            $st->execute(['en' => $newEnd, 'id' => $eid]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Status pemilihan sudah berubah. Muat ulang halaman.';
            }
            self::extendQr($eid, $newEnd);
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-resume] ' . $ex->getMessage());
            return 'Gagal melanjutkan pemilihan. Tidak ada data yang berubah.';
        }
        CeremonySafe::disarm();
        return null;
    }

    /** Reset hanya pemilihan DEMO Pratama yang telah ditetapkan; konfigurasi dan materi calon tetap ada. */
    public static function resetPramukaDemo(array $e): array
    {
        if (!Election::isPramukaDemo($e)) {
            return ['ok' => false, 'message' => 'Reset hanya tersedia untuk pemilihan DEMO Pratama yang ditetapkan.'];
        }

        $eid = (int) $e['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $lock = $pdo->prepare('SELECT election_code, is_demo FROM elections WHERE id = :e FOR UPDATE');
            $lock->execute(['e' => $eid]);
            $current = $lock->fetch();
            if (!$current || !Election::isPramukaDemo($current)) {
                $pdo->rollBack();
                return ['ok' => false, 'message' => 'Pemilihan DEMO Pratama tidak ditemukan atau identitasnya berubah.'];
            }

            $votes = $pdo->prepare('DELETE FROM votes WHERE election_id = :e');
            $votes->execute(['e' => $eid]);
            $votesRemoved = $votes->rowCount();

            $participation = $pdo->prepare(
                'DELETE FROM voter_participation WHERE election_voter_id IN
                 (SELECT id FROM election_voters WHERE election_id = :e)'
            );
            $participation->execute(['e' => $eid]);
            $participationRemoved = $participation->rowCount();

            $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $eid]);
            $pdo->prepare('DELETE FROM demo_vote_runs WHERE election_id = :e')->execute(['e' => $eid]);
            $registrations = $pdo->prepare('DELETE FROM election_voters WHERE election_id = :e');
            $registrations->execute(['e' => $eid]);
            $votersRemoved = $registrations->rowCount();

            $pdo->prepare('DELETE FROM system_settings WHERE setting_key = :k')
                ->execute(['k' => 'arena_live_' . $eid]);
            $pdo->prepare("UPDATE elections SET status = 'draft', is_demo = 1 WHERE id = :e")
                ->execute(['e' => $eid]);
            $pdo->commit();
            CeremonySafe::disarm();

            return [
                'ok' => true,
                'message' => '',
                'votes_removed' => $votesRemoved,
                'participation_removed' => $participationRemoved,
                'voters_removed' => $votersRemoved,
            ];
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[pramuka-demo-reset] ' . $ex->getMessage());
            return ['ok' => false, 'message' => 'Reset gagal dan dibatalkan. Tidak ada data yang berubah.'];
        }
    }

    /** Menghapus pemilihan BESERTA suara, calon, daftar pemilih, QR, dan desain kartunya. Data master pemilih tidak ikut terhapus. */
    public static function delete(array $e): ?string
    {
        if (Election::isPramukaDemo($e)) {
            return 'Pemilihan DEMO Pratama dilindungi dan tidak dapat dihapus.';
        }
        $eid    = (int) $e['id'];
        $photos = Candidate::photosOfElection($eid);
        $cards  = CardDesign::files($eid);
        $pdo    = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare('DELETE FROM votes WHERE election_id = :e')->execute(['e' => $eid]);
            $pdo->prepare('DELETE FROM voter_participation WHERE election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)')->execute(['e' => $eid]);
            $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $eid]);
            $st = $pdo->prepare('DELETE FROM elections WHERE id = :e');
            $st->execute(['e' => $eid]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Pemilihan tidak ditemukan.';
            }
            $pdo->prepare('DELETE FROM system_settings WHERE setting_key = :k')->execute(['k' => 'arena_live_' . $eid]);
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-delete] ' . $ex->getMessage());
            return 'Penghapusan gagal dan dibatalkan seluruhnya. Tidak ada data yang berubah.';
        }
        foreach ($photos as $p) {
            UploadService::delete((string) $p);
        }
        CardAssetService::deleteMany($cards);
        return null;
    }
}

/** Pembantu kecil agar ElectionAdminService tidak bergantung langsung pada sesi. */
final class CeremonySafe
{
    public static function disarm(): void
    {
        unset($_SESSION['_ceremony']);
    }
}