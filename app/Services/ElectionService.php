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
    public static function transition(array $e, string $to, ?string $mode = null): ?string
    {
        $from = (string) $e['status'];
        if (!in_array($to, self::FLOW[$from] ?? [], true)) {
            return 'Perubahan status dari "' . Election::statusLabel($from) . '" ke tujuan itu tidak diizinkan.';
        }
        if ($from === 'draft' && $to === 'scheduled' && !in_array($mode, ['real', 'demo'], true)) {
            return 'Pilih apakah pemilihan dijadwalkan sebagai pemilihan sebenarnya atau DEMO.';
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
        if ($from === 'active' && $to === 'closed' && (int) ($e['is_demo'] ?? 0) === 1) {
            $overview = MonitorService::overview((int) $e['id']);
            if (
                $overview['active'] < 1
                || $overview['voted'] < 1
                || !DemoElectionService::hasGenerated((int) $e['id'])
                || !$overview['consistent']
            ) {
                return 'Acak suara DEMO terlebih dahulu dan pastikan hasilnya konsisten sebelum menutup pemilihan.';
            }
        }

        $isDemo = (int) ($e['is_demo'] ?? 0);
        if ($from === 'draft' && $to === 'scheduled') {
            $isDemo = $mode === 'demo' ? 1 : 0;
        } elseif ($to === 'draft') {
            $isDemo = 0;
        }
        $st = db()->prepare('UPDATE elections SET status = :to, is_demo = :demo WHERE id = :id AND status = :from');
        $st->execute(['to' => $to, 'demo' => $isDemo, 'id' => (int) $e['id'], 'from' => $from]);
        if ($st->rowCount() !== 1) {
            return 'Status pemilihan sudah berubah. Muat ulang halaman lalu coba lagi.';
        }

        AuditService::log(
            'election_status_changed',
            'election',
            (string) $e['id'],
            $e['election_code'] . ': ' . $from . ' -> ' . $to . ($from === 'draft' && $to === 'scheduled' ? ' (' . $mode . ')' : '')
        );
        return null;
    }
}