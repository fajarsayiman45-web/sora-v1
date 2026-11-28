<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Category;
use App\Models\Election;

/** Data untuk Dashboard Pemilihan (Kepala Sekolah). Tidak pernah memuat perolehan suara calon. */
final class BoardService
{
    /** Kategori beserta calon aktif (dengan anggota dan foto). */
    public static function categories(int $electionId): array
    {
        $opts = array_values(array_filter(
            Candidate::options($electionId),
            static fn($o) => (int) $o['is_active'] === 1
        ));
        $out = [];
        foreach (Category::forElection($electionId) as $c) {
            $c['options'] = array_values(array_filter(
                $opts,
                static fn($o) => (int) $o['category_id'] === (int) $c['id']
            ));
            $out[] = $c;
        }
        return $out;
    }

    /** Angka partisipasi langsung + waktu server (untuk hitung mundur yang akurat). */
    public static function live(array $e): array
    {
        $eid = (int) $e['id'];
        $s   = PendingService::summary($eid);
        $classes = [];
        foreach (PendingService::classStats($eid) as $c) {
            $classes[] = ['name' => $c['name'], 'total' => $c['total'], 'voted' => $c['voted'], 'pct' => $c['pct']];
        }
        $status = (string) $e['status'];
        return [
            'status'       => $status,
            'status_label' => Election::statusLabel($status),
            'status_badge' => Election::statusBadge($status),
            'active'       => $s['active'],
            'voted'        => $s['voted'],
            'not_voted'    => $s['pending'],
            'pct'          => $s['pct'],
            'classes'      => $classes,
            'now'          => time(),
            'start'        => (int) strtotime((string) $e['start_at']),
            'end'          => (int) strtotime((string) $e['end_at']),
            'updated'      => date('H:i:s'),
        ];
    }
}