<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Category;
use App\Models\Voter;

/** Penghitungan suara. Hanya dipanggil dari halaman hasil yang sudah berstatus "published". */
final class ResultService
{
    public static function tally(int $electionId): array
    {
        $election = \App\Models\Election::find($electionId);
        $source = (int) ($election['is_demo'] ?? 0) === 1 ? 'demo' : 'real';
        $st = db()->prepare(
            'SELECT ballot_option_id, COUNT(*) AS c FROM votes
             WHERE election_id = :e AND vote_source = :source GROUP BY ballot_option_id'
        );
        $st->execute(['e' => $electionId, 'source' => $source]);
        $counts = [];
        foreach ($st->fetchAll() as $r) {
            $counts[(int) $r['ballot_option_id']] = (int) $r['c'];
        }

        $options = Candidate::options($electionId);
        $cats = [];
        foreach (Category::forElection($electionId) as $c) {
            $cid  = (int) $c['id'];
            $rows = [];
            $total = 0;
            $max = 0;
            foreach ($options as $o) {
                if ((int) $o['category_id'] !== $cid || (int) $o['is_active'] !== 1) {
                    continue;
                }
                $n = $counts[(int) $o['id']] ?? 0;
                $total += $n;
                $max = max($max, $n);
                $rows[] = [
                    'id'      => (int) $o['id'],
                    'number'  => (int) $o['ballot_number'],
                    'name'    => (string) $o['option_name'],
                    'votes'   => $n,
                    'members' => $o['members'],
                ];
            }
            foreach ($rows as &$r) {
                $r['pct']    = $total > 0 ? round($r['votes'] / $total * 100, 1) : 0.0;
                $r['winner'] = $max > 0 && $r['votes'] === $max;
            }
            unset($r);
            usort($rows, static fn($a, $b) => [$b['votes'], $a['number']] <=> [$a['votes'], $b['number']]);

            $winnerNames = [];
            foreach ($rows as $r) {
                if ($r['winner']) {
                    $winnerNames[] = $r['name'];
                }
            }
            $cats[] = [
                'id'           => $cid,
                'name'         => (string) $c['category_name'],
                'total'        => $total,
                'options'      => $rows,
                'winner_names' => $winnerNames,
                'tie'          => count($winnerNames) > 1,
            ];
        }

        $stats  = Voter::electionStats($electionId);
        $active = (int) $stats['active_total'];
        $voted  = (int) $stats['voted'];
        return [
            'categories' => $cats,
            'voted'      => $voted,
            'active'     => $active,
            'pct'        => $active > 0 ? min(100.0, round($voted / $active * 100, 1)) : 0.0,
        ];
    }

    public static function openedAt(int $electionId): ?string
    {
        $st = db()->prepare("SELECT opened_at FROM result_openings WHERE election_id = :e AND status = 'success' ORDER BY id DESC LIMIT 1");
        $st->execute(['e' => $electionId]);
        $v = $st->fetchColumn();
        return $v === false ? null : (string) $v;
    }

    /** Foto calon boleh dilihat publik hanya jika pemilihannya sudah dibuka dan hasilnya diatur publik. */
    public static function photoIsPublic(string $photo): bool
    {
        $st = db()->prepare(
            "SELECT 1 FROM candidate_members m
             JOIN ballot_options b ON b.id = m.ballot_option_id
             JOIN elections e ON e.id = b.election_id
             LEFT JOIN election_settings s ON s.election_id = e.id
             WHERE m.photo = :p AND e.status = 'published' AND COALESCE(s.result_public, 1) = 1 LIMIT 1"
        );
        $st->execute(['p' => $photo]);
        return (bool) $st->fetchColumn();
    }
}