<?php
// NESTA-FASE22
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\ResultService;

/**
 * Halaman hasil. Perolehan suara HANYA dihitung dan dikirim jika status pemilihan = published.
 * Publik boleh melihat bila pengaturan "hasil publik" aktif; pengguna panel yang login selalu boleh.
 * Fase 22: dengan ?c=1 (dan animasi pemenang aktif) tampil layar perhitungan dramatis per kategori.
 */
final class ResultController
{
    public function show(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Hasil tidak ditemukan.');
        }
        $eid       = (int) $e['id'];
        $user      = auth_user();
        $published = $e['status'] === 'published';
        $settings  = Election::settings($eid);

        if (!$published && $user === null) {
            abort(404, 'Hasil belum tersedia.');
        }
        if ($published && $user === null && (int) $settings['result_public'] !== 1) {
            abort(403, 'Hasil pemilihan ini tidak dipublikasikan untuk umum.');
        }

        $backUrl = '';
        if ($user !== null) {
            $backUrl = ($user['role'] ?? '') === 'kepala_sekolah' ? '/ceremony' : '/elections/' . $eid;
        }

        $data = [
            'title'    => 'Hasil Pemilihan',
            'e'        => $e,
            'locked'   => !$published,
            'backUrl'  => $backUrl,
            'settings' => $settings,
            'animate'  => false,
            't'        => ['categories' => [], 'voted' => 0, 'active' => 0, 'pct' => 0.0],
            'opened'   => null,
        ];
        if ($published) {
            $data['t']       = ResultService::tally($eid);
            $data['opened']  = ResultService::openedAt($eid);
            $data['animate'] = (($_GET['c'] ?? '') === '1') && (int) $settings['show_winner_anim'] === 1;
        }

        if ($published && $data['animate']) {
            $data['reveal']   = self::revealData($e, $data['t']);
            $data['finalUrl'] = url('/results/' . $eid);
            View::render('results/reveal', $data, 'stage');
            return;
        }

        View::render('results/show', $data, $user !== null ? 'main' : 'vote');
    }

    /** Data untuk layar perhitungan (dikirim ke JavaScript). Berisi perolehan suara: hanya dipanggil setelah published. */
    private static function revealData(array $e, array $t): array
    {
        $cats = [];
        foreach ($t['categories'] as $c) {
            $opts = [];
            foreach ($c['options'] as $o) {
                $photos = [];
                $names  = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    $m = $o['members'][$pos] ?? null;
                    if (!$m) {
                        continue;
                    }
                    $names[] = (string) $m['full_name'];
                    if (!empty($m['photo'])) {
                        $photos[] = url('/media/' . $m['photo']);
                    }
                }
                $opts[] = [
                    'id'     => (int) $o['id'],
                    'number' => (int) $o['number'],
                    'name'   => (string) $o['name'],
                    'votes'  => (int) $o['votes'],
                    'pct'    => (float) $o['pct'],
                    'winner' => (bool) $o['winner'],
                    'photos' => $photos,
                ];
            }
            usort($opts, static fn($a, $b) => $a['number'] <=> $b['number']);
            $cats[] = [
                'id'      => (int) $c['id'],
                'name'    => (string) $c['name'],
                'total'   => (int) $c['total'],
                'tie'     => (bool) $c['tie'],
                'winners' => array_values($c['winner_names']),
                'options' => $opts,
            ];
        }
        return ['election' => (string) $e['election_name'], 'cats' => $cats];
    }
}