<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Services;

/**
 * SISTEM TEMA EKSTRAKURIKULER (terpusat).
 *
 * Semua palet ada di konstanta THEMES di bawah ini. Mengubah warna cukup mengubah kode di sini.
 * Semua warna turunan (teks, tombol, menu, panel gelap, aksen) dihitung otomatis dari 4 warna dasar
 * (p = Primary, s = Secondary, a = Accent, bg = Background) dengan menjaga kontras agar terbaca.
 */
final class ThemeService
{
    public const KEY = 'ekskul_theme';
    public const REV = '31';

    private const WHITE = '#ffffff';
    private const BLACK = '#000000';
    private const INK   = '#10131c';

    /** Ikon garis (24x24) untuk doodle dan kartu pilihan. */
    public const ICONS = [
        'star'     => 'M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01z',
        'shield'   => 'M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z',
        'flag'     => 'M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1zM4 22v-7',
        'users'    => 'M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 3a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75',
        'compass'  => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM16.24 7.76l-2.12 6.36-6.36 2.12 2.12-6.36z',
        'tent'     => 'M3 21L12 4l9 17zM12 4v17M8.5 21l3.5-7 3.5 7',
        'flame'    => 'M12 2c1 4 5 5 5 10a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-4-1-6 1-9z',
        'cross'    => 'M9 3h6v6h6v6h-6v6H9v-6H3V9h6z',
        'heart'    => 'M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z',
        'pulse'    => 'M22 12h-4l-3 9L9 3l-3 9H2',
        'flask'    => 'M9 3h6M10 3v6L4 20a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1l-6-11V3',
        'atom'     => 'M2 12a10 4 0 1 0 20 0 10 4 0 1 0-20 0zM12 11a1 1 0 1 0 0 2 1 1 0 0 0 0-2zM7 3.5c3 1 7.5 7.5 10 14M17 3.5c-3 1-7.5 7.5-10 14',
        'book'     => 'M4 19.5A2.5 2.5 0 0 1 6.5 17H20V2H6.5A2.5 2.5 0 0 0 4 4.5zM20 17v5H6.5A2.5 2.5 0 0 1 4 19.5',
        'globe'    => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM2 12h20M12 2a15 15 0 0 1 4 10 15 15 0 0 1-4 10 15 15 0 0 1-4-10A15 15 0 0 1 12 2z',
        'chat'     => 'M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z',
        'code'     => 'M16 18l6-6-6-6M8 6l-6 6 6 6',
        'cpu'      => 'M5 5h14v14H5zM9 9h6v6H9zM9 1v4M15 1v4M9 19v4M15 19v4M1 9h4M1 15h4M19 9h4M19 15h4',
        'pencil'   => 'M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z',
        'note'     => 'M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v10l-6 6H5a2 2 0 0 1-2-2zM15 21v-6h6',
        'news'     => 'M4 4h13v16H6a2 2 0 0 1-2-2zM17 8h3v10a2 2 0 0 1-2 2M7 8h7M7 12h7M7 16h4',
        'mic'      => 'M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v4',
        'camera'   => 'M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2zM12 9a4 4 0 1 0 0 8 4 4 0 0 0 0-8z',
        'ball'     => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 8l4 3-1.5 5h-5L8 11zM12 8V2M16 11l5-1.5M14.5 16l3 4.5M9.5 16l-3 4.5M8 11L3 9.5',
        'volley'   => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 2c0 6 3 10 9 11M12 2C9 6 4 8 3 12M4 18c5-1 9-4 10-9',
        'bolt'     => 'M13 2L3 14h9l-1 8 10-12h-9z',
        'medal'    => 'M12 8a6 6 0 1 0 0 12 6 6 0 0 0 0-12zM8.2 2l-2 6M15.8 2l2 6M12 11l1 2 2 .3-1.5 1.5.4 2.2-1.9-1-1.9 1 .4-2.2L9 13.3l2-.3z',
        'trophy'   => 'M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0zM17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3',
        'music'    => 'M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM21 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
        'drum'     => 'M3 9a9 3 0 1 0 18 0 9 3 0 1 0-18 0zM3 9v8c0 1.7 4 3 9 3s9-1.3 9-3V9M6 3l5 5M18 3l-5 5',
        'gong'     => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM12 11a1 1 0 1 0 0 2 1 1 0 0 0 0-2z',
        'palette'  => 'M12 22a10 10 0 1 1 10-10c0 3-2 4-4 4h-2a2 2 0 0 0-1.4 3.4c.6.6.4 2.6-2.6 2.6zM7.5 11h.01M10.5 7h.01M15 7.5h.01M17.5 11.5h.01',
        'brush'    => 'M18.4 2.6a2 2 0 0 1 3 3L11 16l-4 1 1-4zM7 17c0 3-2 4-5 4 2-1 2-2 2-4',
        'moon'     => 'M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z',
        'quran'    => 'M2 4h7a3 3 0 0 1 3 3v14a2 2 0 0 0-2-2H2zM22 4h-7a3 3 0 0 0-3 3v14a2 2 0 0 1 2-2h8z',
        'leaf'     => 'M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.5 19 2c1 2 2 4.2 2 8 0 5.5-4.8 10-10 10zM2 21c0-3 1.9-5.4 5.1-6.5',
        'sparkle'  => 'M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z',
        'pin'      => 'M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zM12 7a2 2 0 1 0 0 4 2 2 0 0 0 0-4z',
        'sun'      => 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4',
        'target'   => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 6a6 6 0 1 0 0 12 6 6 0 0 0 0-12zM12 10a2 2 0 1 0 0 4 2 2 0 0 0 0-4z',
        'chevrons' => 'M7 11l5-5 5 5M7 18l5-5 5 5',
    ];

    /**
     * 16 palet. p = Primary, s = Secondary, a = Accent, bg = Background.
     * deco  : pola latar (lines, diag, dots, bubbles, grid, bands, lanes, waves, rings, diamond, star8)
     * r     : kelengkungan sudut kartu (piksel)
     * font  : [nama font, nama paket fontsource, ketebalan, jenis (serif / sans)]
     */
    public const THEMES = [
        'osis' => [
            'name' => 'OSIS', 'tag' => 'Organisasi Siswa Intra Sekolah',
            'p' => '#B71C2C', 's' => '#172B4D', 'a' => '#E8B84A', 'bg' => '#FFF5F5',
            'icons' => ['star', 'shield', 'users', 'flag', 'chat'], 'deco' => 'lines', 'r' => 20,
            'font' => ['Playfair Display', 'playfair-display', 700, 'serif'], 'upper' => false,
        ],
        'pramuka' => [
            'name' => 'Pramuka', 'tag' => 'Gerakan Pramuka',
            'p' => '#79512F', 's' => '#C69C6D', 'a' => '#E9D9B8', 'bg' => '#F8F1E5',
            'icons' => ['tent', 'flame', 'compass', 'leaf', 'star'], 'deco' => 'dots', 'r' => 18,
            'font' => ['Bree Serif', 'bree-serif', 400, 'serif'], 'upper' => false,
        ],
        'paskibra' => [
            'name' => 'Paskibra', 'tag' => 'Pasukan Pengibar Bendera',
            'p' => '#8E1428', 's' => '#242424', 'a' => '#D8D8D8', 'bg' => '#F5F1F2',
            'icons' => ['flag', 'star', 'shield', 'chevrons'], 'deco' => 'diag', 'r' => 6,
            'font' => ['Oswald', 'oswald', 700, 'sans'], 'upper' => true,
        ],
        'pmr' => [
            'name' => 'PMR', 'tag' => 'Palang Merah Remaja',
            'p' => '#008C95', 's' => '#F05B5B', 'a' => '#BCE8E5', 'bg' => '#F0FAFA',
            'icons' => ['cross', 'heart', 'pulse', 'sun'], 'deco' => 'bubbles', 'r' => 30,
            'font' => ['Nunito', 'nunito', 800, 'sans'], 'upper' => false,
        ],
        'sains' => [
            'name' => 'Sains Club', 'tag' => 'Klub Sains',
            'p' => '#3949AB', 's' => '#7C4DFF', 'a' => '#40C4FF', 'bg' => '#F2F3FF',
            'icons' => ['flask', 'atom', 'sparkle', 'target'], 'deco' => 'grid', 'r' => 16,
            'font' => ['Space Grotesk', 'space-grotesk', 700, 'sans'], 'upper' => false,
        ],
        'english' => [
            'name' => 'English Club', 'tag' => 'Klub Bahasa Inggris',
            'p' => '#174A8B', 's' => '#D94B45', 'a' => '#8DB9E8', 'bg' => '#F1F6FC',
            'icons' => ['globe', 'book', 'chat', 'pencil'], 'deco' => 'lines', 'r' => 14,
            'font' => ['Lora', 'lora', 700, 'serif'], 'upper' => false,
        ],
        'komputer' => [
            'name' => 'Komputer', 'tag' => 'Ekskul Komputer',
            'p' => '#101B35', 's' => '#00BCD4', 'a' => '#536DFE', 'bg' => '#EAF5FA',
            'icons' => ['code', 'cpu', 'bolt', 'target'], 'deco' => 'grid', 'r' => 10,
            'font' => ['Rajdhani', 'rajdhani', 700, 'sans'], 'upper' => false,
        ],
        'mading' => [
            'name' => 'Mading', 'tag' => 'Majalah Dinding',
            'p' => '#F9A825', 's' => '#F06D27', 'a' => '#7B4B2A', 'bg' => '#FFF8E8',
            'icons' => ['note', 'pencil', 'pin', 'sparkle'], 'deco' => 'dots', 'r' => 22,
            'font' => ['Fredoka', 'fredoka', 700, 'sans'], 'upper' => false,
        ],
        'jurnalis' => [
            'name' => 'Jurnalis', 'tag' => 'Jurnalistik',
            'p' => '#242424', 's' => '#D4A72C', 'a' => '#777777', 'bg' => '#F4F3EF',
            'icons' => ['news', 'mic', 'camera', 'pencil'], 'deco' => 'lines', 'r' => 8,
            'font' => ['Libre Baskerville', 'libre-baskerville', 700, 'serif'], 'upper' => false,
        ],
        'sepakbola' => [
            'name' => 'Sepak Bola', 'tag' => 'Ekskul Sepak Bola',
            'p' => '#176B3A', 's' => '#83BD42', 'a' => '#254C35', 'bg' => '#EFF8EF',
            'icons' => ['ball', 'trophy', 'flag', 'bolt'], 'deco' => 'bands', 'r' => 14,
            'font' => ['Barlow Condensed', 'barlow-condensed', 700, 'sans'], 'upper' => true,
        ],
        'atletik' => [
            'name' => 'Atletik', 'tag' => 'Ekskul Atletik',
            'p' => '#E85D04', 's' => '#252525', 'a' => '#FFB347', 'bg' => '#FFF4E9',
            'icons' => ['bolt', 'medal', 'trophy', 'flag'], 'deco' => 'lanes', 'r' => 12,
            'font' => ['Anton', 'anton', 400, 'sans'], 'upper' => true,
        ],
        'bolavoli' => [
            'name' => 'Bola Voli', 'tag' => 'Ekskul Bola Voli',
            'p' => '#1769AA', 's' => '#F4C430', 'a' => '#55B7D9', 'bg' => '#EFF8FF',
            'icons' => ['volley', 'trophy', 'medal', 'sun'], 'deco' => 'waves', 'r' => 24,
            'font' => ['Montserrat', 'montserrat', 800, 'sans'], 'upper' => false,
        ],
        'drumband' => [
            'name' => 'Drum Band', 'tag' => 'Ekskul Drum Band',
            'p' => '#761D35', 's' => '#D4A72C', 'a' => '#F2D8A7', 'bg' => '#FFF5F0',
            'icons' => ['drum', 'music', 'star', 'flag'], 'deco' => 'rings', 'r' => 16,
            'font' => ['Cinzel', 'cinzel', 700, 'serif'], 'upper' => true,
        ],
        'degung' => [
            'name' => 'Degung', 'tag' => 'Karawitan Sunda',
            'p' => '#315C3B', 's' => '#C49A35', 'a' => '#8B6B45', 'bg' => '#F5EFDF',
            'icons' => ['gong', 'music', 'leaf', 'drum'], 'deco' => 'diamond', 'r' => 18,
            'font' => ['Cormorant Garamond', 'cormorant-garamond', 700, 'serif'], 'upper' => false,
        ],
        'senirupa' => [
            'name' => 'Seni Rupa / Melukis', 'tag' => 'Seni Rupa dan Melukis',
            'p' => '#8E44AD', 's' => '#F48FB1', 'a' => '#FFC857', 'bg' => '#FBF0FA',
            'icons' => ['palette', 'brush', 'sparkle', 'camera'], 'deco' => 'bubbles', 'r' => 26,
            'font' => ['Pacifico', 'pacifico', 400, 'serif'], 'upper' => false,
        ],
        'btq' => [
            'name' => 'BTQ', 'tag' => 'Baca Tulis Quran',
            'p' => '#176B45', 's' => '#C9A227', 'a' => '#7CB69A', 'bg' => '#F1F8F1',
            'icons' => ['quran', 'moon', 'star', 'sparkle'], 'deco' => 'star8', 'r' => 18,
            'font' => ['Amiri', 'amiri', 700, 'serif'], 'upper' => false,
        ],
    ];

    private static ?string $cur = null;

    // ------------------------------------------------------------------
    //  Tema yang sedang aktif
    // ------------------------------------------------------------------

    public static function current(): string
    {
        if (self::$cur === null) {
            $v = SettingService::get(self::KEY, '');
            self::$cur = isset(self::THEMES[$v]) ? $v : '';
        }
        return self::$cur;
    }

    public static function version(): string
    {
        return substr(md5(self::current() . '|' . self::REV), 0, 8);
    }

    /** Tautan CSS tema untuk <head>. Kosong bila tidak ada tema aktif (tampilan lama tetap dipakai). */
    public static function links(): string
    {
        $slug = self::current();
        if ($slug === '') {
            return '';
        }
        $area = 'login';
        if (class_exists(AreaBgService::class)) {
            try {
                $area = AreaBgService::area();
            } catch (\Throwable $e) {
                $area = 'login';
            }
        }
        return '<link href="' . e(url('/assets/css/ekskul.css')) . '?v=' . self::REV . '" rel="stylesheet">' . "\n"
            . '<link href="' . e(url('/tema.css')) . '?t=' . e($slug) . '&amp;a=' . e($area) . '&amp;v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
    }

    public static function all(): array
    {
        $out = [];
        foreach (self::THEMES as $k => $t) {
            $t['v'] = self::vars($k);
            $out[$k] = $t;
        }
        return $out;
    }

    public static function iconSvg(string $name, int $size = 22): string
    {
        $d = self::ICONS[$name] ?? self::ICONS['star'];
        $s = max(8, $size);
        return '<svg class="tm-svg" xmlns="http://www.w3.org/2000/svg" width="' . $s . '" height="' . $s
            . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false"><path d="'
            . $d . '"/></svg>';
    }

    // ------------------------------------------------------------------
    //  Perhitungan warna
    // ------------------------------------------------------------------

    private static function rgb(string $h): array
    {
        $h = ltrim($h, '#');
        return [(int) hexdec(substr($h, 0, 2)), (int) hexdec(substr($h, 2, 2)), (int) hexdec(substr($h, 4, 2))];
    }

    private static function hex(array $c): string
    {
        return sprintf(
            '#%02x%02x%02x',
            max(0, min(255, (int) round($c[0]))),
            max(0, min(255, (int) round($c[1]))),
            max(0, min(255, (int) round($c[2])))
        );
    }

    private static function rgbStr(string $h): string
    {
        return implode(',', self::rgb($h));
    }

    /** Campuran: $t = porsi warna $b (0 sampai 1). */
    private static function mix(string $a, string $b, float $t): string
    {
        $x = self::rgb($a);
        $y = self::rgb($b);
        return self::hex([$x[0] + ($y[0] - $x[0]) * $t, $x[1] + ($y[1] - $x[1]) * $t, $x[2] + ($y[2] - $x[2]) * $t]);
    }

    private static function lum(string $h): float
    {
        $k = [0.2126, 0.7152, 0.0722];
        $l = 0.0;
        foreach (self::rgb($h) as $i => $c) {
            $v = $c / 255;
            $v = $v <= 0.03928 ? $v / 12.92 : (($v + 0.055) / 1.055) ** 2.4;
            $l += $k[$i] * $v;
        }
        return $l;
    }

    public static function contrast(string $a, string $b): float
    {
        $x = self::lum($a);
        $y = self::lum($b);
        if ($x < $y) {
            [$x, $y] = [$y, $x];
        }
        return ($x + 0.05) / ($y + 0.05);
    }

    private static function sat(string $h): float
    {
        $c  = self::rgb($h);
        $mx = max($c);
        return $mx === 0 ? 0.0 : ($mx - min($c)) / $mx;
    }

    /** Menggeser warna $c ke arah $toward sampai kontras terhadap $against mencapai $min. */
    private static function toContrast(string $c, string $against, float $min, string $toward): string
    {
        for ($i = 0; $i < 24; $i++) {
            if (self::contrast($c, $against) >= $min) {
                return $c;
            }
            $c = self::mix($c, $toward, 0.12);
        }
        return $c;
    }

    /** Warna teks (putih atau gelap) terbaik di atas semua latar yang diberikan. @return array{0:string,1:float} */
    private static function bestOn(array $bgs): array
    {
        $best = [self::WHITE, 0.0];
        foreach ([self::WHITE, self::INK] as $c) {
            $m = min(array_map(static fn($b) => self::contrast($c, (string) $b), $bgs));
            if ($m > $best[1]) {
                $best = [$c, $m];
            }
        }
        return $best;
    }

    private static function darken(string $p): string
    {
        $d = self::mix($p, self::BLACK, 0.8);
        for ($i = 0; $i < 8 && self::lum($d) > 0.03; $i++) {
            $d = self::mix($d, self::BLACK, 0.25);
        }
        return $d;
    }

    /** Semua warna turunan satu tema. */
    public static function vars(string $slug): array
    {
        $t  = self::THEMES[$slug];
        $p  = $t['p'];
        $s  = $t['s'];
        $a  = $t['a'];
        $bg = $t['bg'];

        $ink   = self::toContrast(self::mix($p, self::BLACK, 0.72), $bg, 10.0, self::BLACK);
        $muted = self::toContrast(self::mix($ink, $bg, 0.45), $bg, 5.0, self::BLACK);
        $link  = self::toContrast($p, $bg, 4.8, self::BLACK);
        $link2 = self::toContrast($s, $bg, 4.8, self::BLACK);

        $dark   = self::lum($p) <= 0.03 ? $p : self::darken($p);
        $panel2 = self::mix($dark, $p, 0.2);
        if (self::lum($panel2) > 0.07) {
            $panel2 = self::mix($dark, $p, 0.1);
        }
        $base  = self::sat($p) >= self::sat($s) ? $p : $s;
        $glow  = self::toContrast($base, $dark, 6.5, self::WHITE);
        $glow2 = self::toContrast($a, $dark, 5.5, self::WHITE);

        $p2 = self::mix($p, $s, 0.3);
        if (self::bestOn([$p, $p2])[1] < 4.5) {
            $p2 = $p;
        }
        $onbtn = self::bestOn([$p, $p2])[0];
        $sh    = self::mix($s, self::BLACK, 0.18);
        $ons   = self::bestOn([$s])[0];
        $onsh  = self::bestOn([$sh])[0];
        $sedge = self::mix($s, self::WHITE, 0.35);
        $ona   = self::bestOn([$a, self::mix($a, $s, 0.4)])[0];
        $onps  = self::bestOn([$p, $s, self::mix($p, $s, 0.5)])[0];

        $nav1 = $p;
        $nav2 = self::mix($p, $s, 0.45);
        if (self::bestOn([$nav1, $nav2])[1] < 4.5) {
            $nav2 = $nav1;
        }
        $onnav = self::bestOn([$nav1, $nav2])[0];

        return [
            'p' => $p, 'p2' => $p2, 's' => $s, 'a' => $a, 'bg' => $bg,
            'ink' => $ink, 'muted' => $muted, 'link' => $link, 'link2' => $link2,
            'dark' => $dark, 'panel' => $dark, 'panel2' => $panel2,
            'glow' => $glow, 'glow2' => $glow2,
            'onbtn' => $onbtn, 'ons' => $ons, 'onsh' => $onsh, 'ona' => $ona, 'onps' => $onps,
            'sh' => $sh, 'sedge' => $sedge,
            'nav1' => $nav1, 'nav2' => $nav2, 'onnav' => $onnav,
        ];
    }

    /** Pemeriksaan kontras semua tema (dipakai installer dan boleh dipanggil kapan saja). */
    public static function audit(): array
    {
        $out = [];
        foreach (array_keys(self::THEMES) as $k) {
            $v = self::vars($k);
            $checks = [
                'Teks utama pada latar'    => self::contrast($v['ink'], $v['bg']),
                'Teks redup pada latar'    => self::contrast($v['muted'], $v['bg']),
                'Tautan pada latar'        => self::contrast($v['link'], $v['bg']),
                'Tombol utama'             => min(self::contrast($v['onbtn'], $v['p']), self::contrast($v['onbtn'], $v['p2'])),
                'Tombol sekunder'          => self::contrast($v['ons'], $v['s']),
                'Menu atas'                => min(self::contrast($v['onnav'], $v['nav1']), self::contrast($v['onnav'], $v['nav2'])),
                'Aksen pada panel gelap'   => self::contrast($v['glow'], $v['dark']),
            ];
            asort($checks);
            $out[$k] = ['name' => self::THEMES[$k]['name'], 'min' => round((float) reset($checks), 2), 'worst' => (string) array_key_first($checks)];
        }
        return $out;
    }

    // ------------------------------------------------------------------
    //  Pembuat CSS tema (dilayani oleh /tema.css)
    // ------------------------------------------------------------------

    public static function css(string $slug, bool $hasImage): string
    {
        $t = self::THEMES[$slug] ?? null;
        if ($t === null) {
            return "/* tema tidak aktif */\n";
        }
        $v = self::vars($slug);
        $f = $t['font'];

        $out  = "@import url('https://cdn.jsdelivr.net/npm/@fontsource/" . $f[1] . '@5/' . $f[2] . ".css');\n";
        $out .= '/* NESTA-FASE31 - tema: ' . $t['name'] . " */\n:root {\n";
        $rgbKeys = ['p', 's', 'a', 'bg', 'dark', 'panel', 'panel2', 'glow', 'onnav', 'ink'];
        foreach ($v as $k => $val) {
            $out .= '  --nt-' . $k . ': ' . $val . ";\n";
            if (in_array($k, $rgbKeys, true)) {
                $out .= '  --nt-' . $k . '-rgb: ' . self::rgbStr($val) . ";\n";
            }
        }
        $generic = $f[3] === 'serif' ? "Georgia, 'Times New Roman', serif" : "system-ui, 'Segoe UI', sans-serif";
        $out .= "  --nt-hf: '" . $f[0] . "', " . $generic . ";\n";
        $out .= '  --nt-r: ' . (int) $t['r'] . "px;\n";
        $out .= '  --nt-rb: ' . min(14, (int) round($t['r'] * 0.55)) . "px;\n";
        $out .= '  --nt-tt: ' . ($t['upper'] ? 'uppercase' : 'none') . ";\n";
        $out .= '  --nt-ls: ' . ($t['upper'] ? '.06em' : '0') . ";\n";
        $out .= '  --nt-tfilter: ' . (self::lum($v['onnav']) > 0.5 ? 'none' : 'invert(1)') . ";\n";
        $out .= '  --nt-wash: ' . ($hasImage ? '.66' : '0') . ";\n}\n";

        $sel = 'body.app-body, body.auth-body, body.vote-body, body.board-body';
        $out .= $sel . " { background-color: var(--nt-bg); }\n";
        if (!$hasImage) {
            $out .= $sel . " {\n  background-image: radial-gradient(circle at 10% 6%, rgba(" . self::rgbStr($v['a']) . ', .55), transparent 44%), '
                . 'radial-gradient(circle at 94% 96%, rgba(' . self::rgbStr($v['s']) . ', .20), transparent 46%), '
                . 'linear-gradient(165deg, ' . $v['bg'] . ', ' . self::mix($v['bg'], $v['p'], 0.10) . ");\n"
                . "  background-repeat: no-repeat;\n  background-attachment: fixed;\n}\n";
        }
        $out .= "body.stage-body { background-color: var(--nt-dark); }\n";

        // Doodle ikon + pola latar
        $images = [self::doodle($t['icons'], $t['p'], $t['s'])];
        $sizes  = ['280px 280px'];
        $poss   = ['0 0'];
        foreach (self::deco($t['deco'], $t['p'], $t['s']) as $d) {
            $images[] = $d[0];
            $sizes[]  = $d[1];
            $poss[]   = $d[2];
        }
        $out .= "body.app-body::after, body.auth-body::after, body.vote-body::after, body.board-body::after {\n"
            . "  content: '';\n  position: fixed;\n  inset: 0;\n  z-index: -1;\n  pointer-events: none;\n"
            . '  background-image: ' . implode(', ', $images) . ";\n"
            . '  background-size: ' . implode(', ', $sizes) . ";\n"
            . '  background-position: ' . implode(', ', $poss) . ";\n"
            . "  background-repeat: repeat;\n}\n";
        return $out;
    }

    private static function dataUri(string $svg): string
    {
        return 'url("data:image/svg+xml,' . rawurlencode($svg) . '")';
    }

    /** Ubin doodle: ikon-ikon ekskul tersebar tipis. */
    private static function doodle(array $icons, string $p, string $s): string
    {
        $slots = [[24, 30, -12, 1.5], [150, 20, 10, 1.3], [70, 135, 8, 1.6], [200, 120, -8, 1.4], [30, 222, 14, 1.35], [150, 218, -10, 1.5]];
        $svg = '<svg xmlns="http://www.w3.org/2000/svg" width="280" height="280" viewBox="0 0 280 280">';
        foreach ($slots as $i => $sl) {
            $name   = $icons[$i % count($icons)];
            $d      = self::ICONS[$name] ?? self::ICONS['star'];
            $stroke = $i % 2 === 0 ? $p : $s;
            $svg .= '<g fill="none" stroke="' . $stroke . '" stroke-opacity=".16" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" transform="translate('
                . $sl[0] . ' ' . $sl[1] . ') scale(' . $sl[3] . ') rotate(' . $sl[2] . ' 12 12)"><path d="' . $d . '"/></g>';
        }
        return self::dataUri($svg . '</svg>');
    }

    /** Pola latar khas tiap tema. @return array<int,array{0:string,1:string,2:string}> [gambar, ukuran, posisi] */
    private static function deco(string $kind, string $p, string $s): array
    {
        $P = self::rgbStr($p);
        $S = self::rgbStr($s);
        return match ($kind) {
            'lines'   => [['repeating-linear-gradient(0deg, rgba(' . $P . ', .07) 0 1px, transparent 1px 30px)', 'auto', '0 0']],
            'diag'    => [['repeating-linear-gradient(135deg, rgba(' . $P . ', .07) 0 12px, transparent 12px 28px)', 'auto', '0 0']],
            'dots'    => [['radial-gradient(rgba(' . $P . ', .16) 1.6px, transparent 1.9px)', '22px 22px', '0 0']],
            'bubbles' => [
                ['radial-gradient(circle, rgba(' . $S . ', .10) 9px, transparent 10px)', '90px 90px', '0 0'],
                ['radial-gradient(circle, rgba(' . $P . ', .08) 5px, transparent 6px)', '90px 90px', '45px 45px'],
            ],
            'grid'    => [
                ['linear-gradient(rgba(' . $P . ', .07) 1px, transparent 1px)', '34px 34px', '0 0'],
                ['linear-gradient(90deg, rgba(' . $P . ', .07) 1px, transparent 1px)', '34px 34px', '0 0'],
            ],
            'bands'   => [['repeating-linear-gradient(90deg, rgba(' . $P . ', .05) 0 90px, transparent 90px 180px)', 'auto', '0 0']],
            'lanes'   => [['repeating-linear-gradient(0deg, rgba(' . $P . ', .10) 0 2px, transparent 2px 52px)', 'auto', '0 0']],
            'rings'   => [['repeating-radial-gradient(circle at 90% 8%, rgba(' . $P . ', .07) 0 2px, transparent 2px 30px)', 'auto', '0 0']],
            'waves'   => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="40" viewBox="0 0 80 40"><path d="M0 20Q20 0 40 20T80 20" fill="none" stroke="' . $p . '" stroke-opacity=".14" stroke-width="2"/></svg>'), '80px 40px', '0 0']],
            'diamond' => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 56 56"><path d="M28 4L52 28 28 52 4 28zM28 16L40 28 28 40 16 28z" fill="none" stroke="' . $p . '" stroke-opacity=".13" stroke-width="1.4"/></svg>'), '56px 56px', '0 0']],
            'star8'   => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path d="M16 16h32v32H16zM32 6l26 26-26 26L6 32z" fill="none" stroke="' . $p . '" stroke-opacity=".13" stroke-width="1.4"/></svg>'), '64px 64px', '0 0']],
            default   => [],
        };
    }
}