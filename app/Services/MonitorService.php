<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Services;

use App\Models\Election;
use App\Models\Voter;

/** Angka partisipasi untuk panitia. Sengaja TIDAK memuat perolehan suara per calon. */
final class MonitorService
{
    public static function overview(int $electionId): array
    {
        $pdo   = db();
        $election = Election::find($electionId);
        $source = (int) ($election['is_demo'] ?? 0) === 1 ? 'demo' : 'real';
        $stats = Voter::electionStats($electionId);
        $voted  = (int) $stats['voted'];
        $active = (int) $stats['active_total'];
        $pct    = $active > 0 ? min(100.0, round($voted / $active * 100, 1)) : 0.0;

        $st = $pdo->prepare(
            "SELECT COALESCE(NULLIF(v.class_name, ''), '(tanpa kelas)') AS name,
                    COUNT(*) AS total,
                    COALESCE(SUM(EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)), 0) AS voted
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1
             GROUP BY name ORDER BY name"
        );
        $st->execute(['e' => $electionId]);
        $classes = [];
        foreach ($st->fetchAll() as $r) {
            $t = (int) $r['total'];
            $x = (int) $r['voted'];
            $classes[] = ['name' => (string) $r['name'], 'total' => $t, 'voted' => $x, 'pct' => $t > 0 ? round($x / $t * 100, 1) : 0.0];
        }

        $st = $pdo->prepare(
            'SELECT c.category_name AS name, COUNT(v.id) AS cnt
             FROM election_categories c
             LEFT JOIN ballot_options b ON b.category_id = c.id
             LEFT JOIN votes v ON v.ballot_option_id = b.id AND v.vote_source = :source
             WHERE c.election_id = :e GROUP BY c.id, c.category_name ORDER BY c.sort_order, c.id'
        );
        $st->execute(['e' => $electionId, 'source' => $source]);
        $cats = [];
        $consistent = true;
        foreach ($st->fetchAll() as $r) {
            $n = (int) $r['cnt'];
            $cats[] = ['name' => (string) $r['name'], 'count' => $n, 'ok' => $n === $voted];
            if ($n !== $voted) {
                $consistent = false;
            }
        }

        $status = '';
        if ($election) {
            $status = (string) $election['status'];
        }

        return [
            'status'       => $status,
            'status_label' => $status !== '' ? Election::statusLabel($status) : '-',
            'total'        => (int) $stats['total'],
            'active'       => $active,
            'voted'        => $voted,
            'not_voted'    => max(0, $active - $voted),
            'pct'          => $pct,
            'classes'      => $classes,
            'categories'   => $cats,
            'consistent'   => $consistent,
            'updated'      => date('H:i:s'),
        ];
    }
}