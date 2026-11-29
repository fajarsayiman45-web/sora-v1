<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Services;

/**
 * Aturan pembukaan hasil:
 *  1. PIN Kepala Sekolah benar  -> sesi "armed" (berlaku 5 menit, hanya untuk satu pemilihan)
 *  2. Setelah animasi + countdown, browser meminta "open"
 *  3. Server memeriksa armed + status Ditutup + jumlah suara cocok, lalu mengubah status ke published
 * Hasil tidak pernah dikirim sebelum langkah 3 berhasil.
 */
final class CeremonyService
{
    private const ARM_SECONDS = 300;

    public static function listForCeremony(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.is_demo, e.status, e.end_at,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id WHERE ev.election_id = e.id) AS voted,
                  (SELECT MAX(r.opened_at) FROM result_openings r WHERE r.election_id = e.id AND r.status = 'success') AS opened_at
                FROM elections e WHERE e.status IN ('active', 'closed', 'published')
                ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
    }

    // ------------------------------------------------------------------
    //  Pembatas percobaan PIN salah
    // ------------------------------------------------------------------

    private static function ident(int $uid): string
    {
        return 'ks' . $uid;
    }

    public static function maxAttempts(): int
    {
        return max(1, (int) config('security.pin_max_attempts', 5));
    }

    public static function lockMinutes(): int
    {
        return max(1, (int) config('security.lockout_minutes', 15));
    }

    public static function failures(int $uid): int
    {
        $mins = self::lockMinutes();
        $st = db()->prepare(
            "SELECT COUNT(*) FROM login_attempts
             WHERE identifier = :i AND attempt_type = 'pin' AND success = 0 AND created_at > (NOW() - INTERVAL {$mins} MINUTE)"
        );
        $st->execute(['i' => self::ident($uid)]);
        return (int) $st->fetchColumn();
    }

    public static function isLocked(int $uid): bool
    {
        return self::failures($uid) >= self::maxAttempts();
    }

    public static function attemptsLeft(int $uid): int
    {
        return max(0, self::maxAttempts() - self::failures($uid));
    }

    public static function recordFailure(int $uid): void
    {
        $st = db()->prepare("INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES (:i, 'pin', :ip, 0)");
        $st->execute(['i' => self::ident($uid), 'ip' => client_ip()]);
    }

    public static function clearFailures(int $uid): void
    {
        $st = db()->prepare("DELETE FROM login_attempts WHERE identifier = :i AND attempt_type = 'pin' AND success = 0");
        $st->execute(['i' => self::ident($uid)]);
    }

    // ------------------------------------------------------------------
    //  Catatan pembukaan (result_openings)
    // ------------------------------------------------------------------

    public static function logOpening(int $electionId, int $uid, string $status, string $note): void
    {
        try {
            $st = db()->prepare(
                'INSERT INTO result_openings (election_id, authorized_by, opened_at, ip_address, status, note)
                 VALUES (:e, :u, NOW(), :ip, :s, :n)'
            );
            $st->execute(['e' => $electionId, 'u' => $uid, 'ip' => client_ip(), 's' => $status, 'n' => substr($note, 0, 255)]);
        } catch (\Throwable $e) {
            error_log('[ceremony-log] ' . $e->getMessage());
        }
    }

    // ------------------------------------------------------------------
    //  Otorisasi sementara di session
    // ------------------------------------------------------------------

    public static function arm(int $electionId, int $uid): void
    {
        $_SESSION['_ceremony'] = ['eid' => $electionId, 'uid' => $uid, 'at' => time()];
    }

    public static function isArmed(int $electionId, int $uid): bool
    {
        $a = $_SESSION['_ceremony'] ?? null;
        return is_array($a)
            && (int) ($a['eid'] ?? 0) === $electionId
            && (int) ($a['uid'] ?? 0) === $uid
            && (time() - (int) ($a['at'] ?? 0)) <= self::ARM_SECONDS;
    }

    public static function disarm(): void
    {
        unset($_SESSION['_ceremony']);
    }

    // ------------------------------------------------------------------
    //  Membuka hasil
    // ------------------------------------------------------------------

    /** @return string|null pesan kesalahan, atau null jika hasil berhasil dibuka */
    public static function publish(int $electionId, int $uid): ?string
    {
        $ov = MonitorService::overview($electionId);
        if (!$ov['consistent']) {
            return 'Jumlah suara tidak cocok dengan jumlah pemilih. Hasil tidak dapat dibuka. Hubungi panitia.';
        }

        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("UPDATE elections SET status = 'published' WHERE id = :id AND status = 'closed'");
            $st->execute(['id' => $electionId]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Status pemilihan sudah berubah. Muat ulang halaman.';
            }
            $pdo->prepare(
                "INSERT INTO result_openings (election_id, authorized_by, opened_at, ip_address, status, note)
                 VALUES (:e, :u, NOW(), :ip, 'success', :n)"
            )->execute(['e' => $electionId, 'u' => $uid, 'ip' => client_ip(), 'n' => 'Hasil dibuka setelah PIN Kepala Sekolah']);
            $pdo->commit();
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[ceremony] ' . $e->getMessage());
            return 'Hasil gagal dibuka. Coba lagi.';
        }
        self::disarm();
        return null;
    }
}