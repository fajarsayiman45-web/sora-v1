<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Services;

/**
 * Data untuk Dramatic Election Arena.
 * payload() dan liveData() memuat perolehan suara: HANYA boleh dipanggil dari ArenaController setelah
 * pemeriksaan akses (hasil sudah dibuka / live diaktifkan Super Admin / simulasi).
 */
final class ArenaService
{
    public const SPEEDS = ['slow' => 'Lambat', 'normal' => 'Normal', 'fast' => 'Cepat'];

    private const COLORS = ['#38bdf8', '#f472b6', '#34d399', '#fbbf24', '#a78bfa', '#fb7185', '#2dd4bf', '#fb923c', '#818cf8', '#a3e635', '#f87171', '#22d3ee'];

    public static function settings(): array
    {
        $sp = SettingService::get('arena_speed', 'normal');
        if (!isset(self::SPEEDS[$sp])) {
            $sp = 'normal';
        }
        $cd = SettingService::get('arena_countdown', '10');
        return [
            'speed'     => $sp,
            'music'     => SettingService::get('arena_music', '1') === '1',
            'countdown' => ctype_digit($cd) ? max(3, min(60, (int) $cd)) : 10,
            'reveal'    => SettingService::get('arena_reveal', '1') === '1',
        ];
    }

    public static function saveSettings(string $speed, bool $music, int $countdown, bool $reveal): void
    {
        SettingService::set('arena_speed', isset(self::SPEEDS[$speed]) ? $speed : 'normal');
        SettingService::set('arena_music', $music ? '1' : '0');
        SettingService::set('arena_countdown', (string) max(3, min(60, $countdown)));
        SettingService::set('arena_reveal', $reveal ? '1' : '0');
    }

    public static function liveEnabled(int $electionId): bool
    {
        return SettingService::get('arena_live_' . $electionId, '0') === '1';
    }

    public static function setLive(int $electionId, bool $on): void
    {
        SettingService::set('arena_live_' . $electionId, $on ? '1' : '0');
    }

    private static function fdt(?string $v): string
    {
        return $v ? date('d/m/Y H:i', (int) strtotime($v)) : '-';
    }

    /** Data lengkap satu pemilihan (untuk mode hasil resmi dan live). */
    public static function payload(array $e, string $mode): array
    {
        $eid = (int) $e['id'];
        $t   = ResultService::tally($eid);
        $cats = [];
        foreach ($t['categories'] as $c) {
            $opts = [];
            foreach ($c['options'] as $o) {
                $photos = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    $m = $o['members'][$pos] ?? null;
                    if ($m && !empty($m['photo'])) {
                        $photos[] = url('/media/' . $m['photo']);
                    }
                }
                $opts[] = [
                    'id' => (int) $o['id'], 'number' => (int) $o['number'], 'name' => (string) $o['name'],
                    'votes' => (int) $o['votes'], 'pct' => (float) $o['pct'], 'winner' => (bool) $o['winner'],
                    'photos' => $photos,
                ];
            }
            usort($opts, static fn($a, $b) => $a['number'] <=> $b['number']);
            foreach ($opts as $i => &$o2) {
                $o2['color'] = self::COLORS[$i % count(self::COLORS)];
            }
            unset($o2);
            $cats[] = [
                'id' => (int) $c['id'], 'name' => (string) $c['name'], 'total' => (int) $c['total'],
                'tie' => (bool) $c['tie'], 'winners' => array_values($c['winner_names']), 'options' => $opts,
            ];
        }
        return [
            'mode' => $mode, 'election' => \App\Models\Election::displayName($e), 'code' => (string) $e['election_code'],
            'status' => (string) $e['status'], 'active' => (int) $t['active'], 'voted' => (int) $t['voted'], 'pct' => (float) $t['pct'],
            'closed' => self::fdt((string) $e['end_at']), 'opened' => $mode === 'count' ? ResultService::openedAt($eid) : null,
            'cats' => $cats, 'settings' => self::settings(),
        ];
    }

    /** Angka terbaru untuk polling mode live. */
    public static function liveData(array $e): array
    {
        $t = ResultService::tally((int) $e['id']);
        $m = [];
        foreach ($t['categories'] as $c) {
            foreach ($c['options'] as $o) {
                $m[(int) $c['id']][(int) $o['id']] = (int) $o['votes'];
            }
        }
        return ['status' => (string) $e['status'], 'active' => (int) $t['active'], 'voted' => (int) $t['voted'], 'pct' => (float) $t['pct'], 'counts' => $m, 'now' => time()];
    }

    /** Data SIMULASI acak (tidak menyentuh database suara). */
    public static function demo(int $nCats, int $nCand): array
    {
        $nCats = max(1, min(3, $nCats));
        $nCand = max(2, min(12, $nCand));
        $names = ['Ahmad Rizky', 'Siti Aulia', 'Dimas Putra', 'Nadia Putri', 'Fajar Ramadhan', 'Rina Safitri', 'Bagas Pratama', 'Dewi Anggraini', 'Raka Mahendra', 'Salsa Kirana', 'Yoga Permana', 'Mutiara Sari'];
        $catNames = ['Ketua OSIS', 'Ketua MPK', 'Ketua Pramuka'];
        $active = random_int(400, 1000);
        $voted  = (int) round($active * random_int(72, 96) / 100);
        $cats = [];
        for ($c = 0; $c < $nCats; $c++) {
            $w = [];
            for ($i = 0; $i < $nCand; $i++) {
                $w[] = random_int(5, 100) ** 1.4;
            }
            $sum = array_sum($w);
            $votes = [];
            foreach ($w as $x) {
                $votes[] = (int) floor($voted * $x / $sum);
            }
            $votes[0] += $voted - array_sum($votes);
            $pool = $names;
            shuffle($pool);
            $max = max($votes);
            $opts = [];
            $winners = [];
            foreach ($votes as $i => $v) {
                $win = $max > 0 && $v === $max;
                if ($win) {
                    $winners[] = $pool[$i];
                }
                $opts[] = [
                    'id' => ($c + 1) * 100 + $i + 1, 'number' => $i + 1, 'name' => $pool[$i], 'votes' => $v,
                    'pct' => $voted > 0 ? round($v / $voted * 100, 1) : 0.0, 'winner' => $win, 'photos' => [],
                    'color' => self::COLORS[$i % count(self::COLORS)],
                ];
            }
            $cats[] = ['id' => $c + 1, 'name' => $catNames[$c], 'total' => $voted, 'tie' => count($winners) > 1, 'winners' => $winners, 'options' => $opts];
        }
        return [
            'mode' => 'demo', 'election' => 'Pemilihan Contoh (Simulasi)', 'code' => 'SIMULASI', 'status' => 'published',
            'active' => $active, 'voted' => $voted, 'pct' => round($voted / $active * 100, 1),
            'closed' => date('d/m/Y H:i'), 'opened' => null, 'cats' => $cats, 'settings' => self::settings(),
        ];
    }
}