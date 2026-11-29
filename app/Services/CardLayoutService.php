<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Services;

/**
 * Susunan bebas kartu login (posisi, ukuran, huruf, warna tiap komponen).
 * Disimpan sebagai JSON di card_designs.layout_json, terpisah untuk kartu mendatar dan tegak.
 * Semua nilai DIPERIKSA ulang di server (angka dibatasi, warna harus #rrggbb, huruf hanya dari daftar),
 * sehingga CSS yang dihasilkan aman.
 */
final class CardLayoutService
{
    public const ORIENTATIONS = ['landscape', 'portrait'];
    public const ROLES = ['logo', 'photo2', 'title', 'subtitle', 'name', 'meta', 'election', 'qr', 'footer'];
    public const TEXT  = ['title', 'subtitle', 'name', 'meta', 'election', 'footer'];

    /** kunci => [nama tampil, font-family CSS]. Huruf bawaan komputer, tidak butuh internet. */
    public const FONTS = [
        'default'   => ['Bawaan kartu', ''],
        'arial'     => ['Arial', 'Arial, Helvetica, sans-serif'],
        'verdana'   => ['Verdana', 'Verdana, Geneva, sans-serif'],
        'tahoma'    => ['Tahoma', 'Tahoma, Geneva, sans-serif'],
        'trebuchet' => ['Trebuchet MS', "'Trebuchet MS', Helvetica, sans-serif"],
        'segoe'     => ['Segoe UI', "'Segoe UI', system-ui, sans-serif"],
        'georgia'   => ['Georgia (berkait)', "Georgia, 'Times New Roman', serif"],
        'times'     => ['Times New Roman', "'Times New Roman', Times, serif"],
        'palatino'  => ['Palatino', "'Palatino Linotype', Palatino, 'Book Antiqua', serif"],
        'courier'   => ['Courier New', "'Courier New', Courier, monospace"],
        'impact'    => ['Impact (tebal besar)', "Impact, 'Arial Narrow Bold', sans-serif"],
        'comic'     => ['Comic Sans', "'Comic Sans MS', 'Comic Neue', cursive"],
        'script'    => ['Tulisan tangan', "'Brush Script MT', 'Segoe Script', cursive"],
    ];

    private static ?bool $has = null;
    /** @var array<int,array> */
    private static array $cache = [];

    /** Posisi awal (persen dari lebar / tinggi kartu). Ukuran huruf dalam satuan em (1 em = ukuran huruf dasar kartu). */
    public static function defaults(): array
    {
        $t = static fn(float $x, float $y, float $w, float $s, int $b = 0, string $a = 'left'): array => [
            'x' => $x, 'y' => $y, 'w' => $w, 's' => $s, 'b' => $b, 'i' => 0, 'a' => $a, 'c' => '', 'f' => 'default',
        ];
        return [
            'landscape' => [
                'logo'     => ['x' => 4.0,  'y' => 5.0,  'w' => 14.0],
                'photo2'   => ['x' => 82.0, 'y' => 5.0,  'w' => 14.0],
                'title'    => $t(22, 6, 60, 1.15, 1),
                'subtitle' => $t(22, 17, 60, 0.8),
                'name'     => $t(4, 36, 58, 1.25, 1),
                'meta'     => $t(4, 50, 58, 0.9),
                'election' => $t(4, 59, 58, 0.78, 1),
                'qr'       => ['x' => 68.0, 'y' => 30.0, 'w' => 28.0],
                'footer'   => $t(4, 88, 92, 0.62, 0, 'center'),
            ],
            'portrait' => [
                'logo'     => ['x' => 70.0, 'y' => 3.0,  'w' => 24.0],
                'photo2'   => ['x' => 6.0,  'y' => 3.0,  'w' => 24.0],
                'title'    => $t(6, 19, 88, 1.15, 1, 'center'),
                'subtitle' => $t(6, 25, 88, 0.8, 0, 'center'),
                'name'     => $t(6, 31, 88, 1.25, 1, 'center'),
                'meta'     => $t(6, 43, 88, 0.9, 0, 'center'),
                'election' => $t(6, 49, 88, 0.78, 1, 'center'),
                'qr'       => ['x' => 25.0, 'y' => 54.0, 'w' => 50.0],
                'footer'   => $t(6, 92, 88, 0.62, 0, 'center'),
            ],
        ];
    }

    /** @return array<string,string> kunci huruf => font-family */
    public static function fontFamilies(): array
    {
        $o = [];
        foreach (self::FONTS as $k => $f) {
            $o[$k] = $f[1];
        }
        return $o;
    }

    /** Apakah kolom layout_json sudah ada di database? */
    public static function available(): bool
    {
        if (self::$has === null) {
            try {
                self::$has = (bool) db()->query("SHOW COLUMNS FROM card_designs LIKE 'layout_json'")->fetch();
            } catch (\Throwable $e) {
                self::$has = false;
            }
        }
        return self::$has;
    }

    private static function num(mixed $v, float $min, float $max, float $fallback): float
    {
        if (!is_int($v) && !is_float($v) && !(is_string($v) && is_numeric($v))) {
            return $fallback;
        }
        return round(max($min, min($max, (float) $v)), 2);
    }

    /** Membersihkan JSON kiriman browser. Mengembalikan susunan lengkap yang sudah aman, atau null jika tidak sah. */
    public static function clean(string $json): ?array
    {
        $json = trim($json);
        if ($json === '' || strlen($json) > 30000) {
            return null;
        }
        $raw = json_decode($json, true);
        if (!is_array($raw)) {
            return null;
        }
        $def = self::defaults();
        $out = [];
        foreach (self::ORIENTATIONS as $o) {
            $src  = is_array($raw[$o] ?? null) ? $raw[$o] : [];
            $els  = is_array($src['els'] ?? null) ? $src['els'] : [];
            $item = [];
            foreach (self::ROLES as $r) {
                $e = is_array($els[$r] ?? null) ? $els[$r] : [];
                $d = $def[$o][$r];
                $row = [
                    'x' => self::num($e['x'] ?? null, -10, 98, (float) $d['x']),
                    'y' => self::num($e['y'] ?? null, -10, 98, (float) $d['y']),
                    'w' => self::num($e['w'] ?? null, 4, 100, (float) $d['w']),
                ];
                if (in_array($r, self::TEXT, true)) {
                    $row['s'] = self::num($e['s'] ?? null, 0.3, 6, (float) $d['s']);
                    $row['b'] = !empty($e['b']) ? 1 : 0;
                    $row['i'] = !empty($e['i']) ? 1 : 0;
                    $row['a'] = in_array($e['a'] ?? '', ['left', 'center', 'right'], true) ? (string) $e['a'] : (string) $d['a'];
                    $row['c'] = (is_string($e['c'] ?? null) && preg_match('/^#[0-9a-fA-F]{6}$/', $e['c'])) ? strtolower($e['c']) : '';
                    $row['f'] = (is_string($e['f'] ?? null) && isset(self::FONTS[$e['f']])) ? (string) $e['f'] : 'default';
                }
                $item[$r] = $row;
            }
            $out[$o] = ['free' => !empty($src['free']) ? 1 : 0, 'els' => $item];
        }
        return $out;
    }

    /** Susunan tersimpan untuk satu pemilihan (kosong bila belum pernah disimpan). */
    public static function stored(int $eid): array
    {
        if (isset(self::$cache[$eid])) {
            return self::$cache[$eid];
        }
        $out = [];
        if (self::available()) {
            try {
                $st = db()->prepare('SELECT layout_json FROM card_designs WHERE election_id = :e LIMIT 1');
                $st->execute(['e' => $eid]);
                $v = $st->fetchColumn();
                if (is_string($v) && $v !== '') {
                    $out = self::clean($v) ?? [];
                }
            } catch (\Throwable $e) {
                error_log('[cardlayout] ' . $e->getMessage());
            }
        }
        return self::$cache[$eid] = $out;
    }

    /** Apakah kartu orientasi ini memakai mode geser bebas? */
    public static function isFree(int $eid, string $orientation): bool
    {
        return (int) (self::stored($eid)[$orientation]['free'] ?? 0) === 1;
    }

    /** Menyimpan kiriman dari editor. Baris card_designs harus sudah ada (CardDesign::save dijalankan lebih dulu). */
    public static function saveFromPost(int $eid, string $json): void
    {
        if (!self::available()) {
            return;
        }
        $clean = self::clean($json);
        if ($clean === null) {
            return;
        }
        try {
            $st = db()->prepare('UPDATE card_designs SET layout_json = :j WHERE election_id = :e');
            $st->execute(['j' => json_encode($clean, JSON_UNESCAPED_UNICODE), 'e' => $eid]);
        } catch (\Throwable $e) {
            error_log('[cardlayout] ' . $e->getMessage());
        }
        unset(self::$cache[$eid]);
    }

    /** Menyalin susunan dari pemilihan lain (dipakai fitur "Salin desain"). */
    public static function copy(int $from, int $to): void
    {
        if (!self::available() || $from === $to) {
            return;
        }
        try {
            $st = db()->prepare(
                'UPDATE card_designs t JOIN card_designs s ON s.election_id = :f
                 SET t.layout_json = s.layout_json WHERE t.election_id = :t'
            );
            $st->execute(['f' => $from, 't' => $to]);
        } catch (\Throwable $e) {
            error_log('[cardlayout] ' . $e->getMessage());
        }
        unset(self::$cache[$to]);
    }

    /**
     * CSS tambahan untuk /elections/{id}/card.css.
     * Bagian dasar selalu dikirim (agar editor bisa mengaktifkan mode bebas); bagian per komponen
     * hanya untuk orientasi yang sudah disimpan dalam mode bebas.
     */
    public static function css(int $eid, string $sel): string
    {
        $s = $sel . '.vcard-free';
        $all  = [];
        $text = [];
        foreach (self::ROLES as $r) {
            $all[] = $s . ' [data-role="' . $r . '"]';
        }
        foreach (self::TEXT as $r) {
            $text[] = $s . ' [data-role="' . $r . '"]';
        }
        $o  = $s . ' .vcard-body{position:absolute;inset:0;padding:0;display:block;}' . "\n";
        $o .= $s . ' .vcard-head,' . $s . ' .vcard-main,' . $s . ' .vcard-info,' . $s . ' .vcard-titles{display:contents;}' . "\n";
        $o .= implode(',', $all) . '{position:absolute;margin:0;box-sizing:border-box;}' . "\n";
        $o .= implode(',', $text) . '{white-space:normal;overflow-wrap:anywhere;line-height:1.25;text-transform:none;letter-spacing:0;opacity:1;}' . "\n";
        $o .= $s . ' [data-role="qr"]{height:auto;aspect-ratio:1 / 1;}' . "\n";
        $o .= $s . ' [data-role="logo"],' . $s . ' [data-role="photo2"]{height:auto;max-width:none;object-fit:contain;}' . "\n";

        $stored = self::stored($eid);
        foreach (self::ORIENTATIONS as $or) {
            if ((int) ($stored[$or]['free'] ?? 0) !== 1) {
                continue;
            }
            foreach (self::ROLES as $r) {
                $e = $stored[$or]['els'][$r];
                $p = 'left:' . $e['x'] . '%;top:' . $e['y'] . '%;width:' . $e['w'] . '%;';
                if (in_array($r, self::TEXT, true)) {
                    $p .= ($r === 'name' ? '--vcard-name-size:' : 'font-size:') . $e['s'] . 'em;font-weight:' . ($e['b'] ? 700 : 400)
                        . ';font-style:' . ($e['i'] ? 'italic' : 'normal') . ';text-align:' . $e['a'] . ';';
                    if ($e['c'] !== '') {
                        $p .= 'color:' . $e['c'] . ';';
                    }
                    $fam = self::FONTS[$e['f']][1] ?? '';
                    if ($fam !== '') {
                        $p .= 'font-family:' . $fam . ';';
                    }
                }
                $o .= $s . '.vcard-' . $or . ' [data-role="' . $r . '"]{' . $p . '}' . "\n";
            }
        }
        return $o;
    }
}