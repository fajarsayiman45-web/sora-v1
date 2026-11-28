<?php
// NESTA-FASE33
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\CardDesign;

/** Ubah, lanjutkan, dan hapus pemilihan (khusus Super Admin; hak akses diatur di routes/web.php). */
final class ElectionAdminService
{
    public static function all(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.status, e.start_at, e.end_at,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted
                FROM elections e ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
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

    /** Menghapus pemilihan BESERTA suara, calon, daftar pemilih, QR, dan desain kartunya. Data master pemilih tidak ikut terhapus. */
    public static function delete(array $e): ?string
    {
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