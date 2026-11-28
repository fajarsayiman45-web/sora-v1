<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Election;

/** Aturan perpindahan status pemilihan. */
final class ElectionService
{
    /** Status asal => status tujuan yang diizinkan. "published" baru dibuka lewat Kepala Sekolah (Fase 07). */
    private const FLOW = [
        'draft'     => ['scheduled'],
        'scheduled' => ['draft', 'active'],
        'active'    => ['closed'],
    ];

    /** @return string|null pesan kesalahan, atau null jika berhasil */
    public static function transition(array $e, string $to): ?string
    {
        $from = (string) $e['status'];
        if (!in_array($to, self::FLOW[$from] ?? [], true)) {
            return 'Perubahan status dari "' . Election::statusLabel($from) . '" ke tujuan itu tidak diizinkan.';
        }

        $needsReady = $to === 'scheduled' || ($from === 'scheduled' && $to === 'active');
        if ($needsReady) {
            $ready = Election::readiness($e, Candidate::options((int) $e['id']));
            if (!$ready['ok']) {
                foreach ($ready['items'] as $it) {
                    if (!$it[1]) {
                        return 'Belum siap: ' . $it[0] . '.';
                    }
                }
            }
        }
        if ($to === 'active' && strtotime((string) $e['end_at']) <= time()) {
            return 'Waktu selesai sudah lewat. Ubah jadwal pemilihan terlebih dahulu.';
        }

        $st = db()->prepare('UPDATE elections SET status = :to WHERE id = :id AND status = :from');
        $st->execute(['to' => $to, 'id' => (int) $e['id'], 'from' => $from]);
        if ($st->rowCount() !== 1) {
            return 'Status pemilihan sudah berubah. Muat ulang halaman lalu coba lagi.';
        }

        AuditService::log(
            'election_status_changed',
            'election',
            (string) $e['id'],
            $e['election_code'] . ': ' . $from . ' -> ' . $to
        );
        return null;
    }
}