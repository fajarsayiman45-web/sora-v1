<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Services;

/**
 * Identitas dan tampilan: logo aplikasi, logo sekolah, tagline, latar halaman, footer.
 * Nilai disimpan di tabel system_settings. Berkas gambar disimpan lewat CardAssetService
 * (storage/uploads/cards) dan disajikan lewat rute publik /brand/{nama}.
 */
final class BrandService
{
    public const APP_NAME = '꠹оᏒ⩜';
    public const APP_TAGLINE = 'Sistem Organisasi Representasi Aspirasi';
    public const FOOTER = self::APP_NAME . ' Developed by 𝓕𝐒';

    // SORA: versi huruf biasa khusus PDF (Dompdf tidak punya huruf langka)
    public const PDF_NAME   = 'SORA';
    public const PDF_FOOTER = 'SORA Developed by FS';

    /** kunci => [nama tampil, nilai CSS "background"]. Semua gelap agar tulisan tetap terbaca. */
    public const PRESETS = [
        'ocean'    => ['Samudra (bawaan)',   'linear-gradient(160deg, #0b1020, #14213d)'],
        'aurora'   => ['Aurora',             'radial-gradient(circle at 15% 20%, rgba(52,211,153,.28), transparent 45%), radial-gradient(circle at 85% 80%, rgba(167,139,250,.30), transparent 45%), linear-gradient(160deg, #07101f, #0d1b33)'],
        'dusk'     => ['Senja Ungu',         'linear-gradient(160deg, #1a0b2e, #3b1d5a 60%, #12304a)'],
        'forest'   => ['Hutan',              'linear-gradient(160deg, #04140f, #0f3b2e)'],
        'sunset'   => ['Matahari Terbenam',  'linear-gradient(160deg, #1f0a14, #5a1e2f 55%, #7a3b12)'],
        'midnight' => ['Tengah Malam',       'radial-gradient(circle at 20% 10%, rgba(30,58,138,.45), transparent 45%), linear-gradient(160deg, #050816, #0b1020)'],
        'graphite' => ['Grafit',             'linear-gradient(160deg, #0e1116, #1b212b)'],
    ];

    private const MAP = [
        'tagline'         => 'brand_tagline',
        'logo_app'        => 'brand_logo_app',
        'logo_school'     => 'brand_logo_school',
        'bg_mode'         => 'brand_bg_mode',
        'bg_preset'       => 'brand_bg_preset',
        'bg_image'        => 'brand_bg_image',
        'bg_overlay'      => 'brand_bg_overlay',
        'school_name'     => 'school_name',
        'school_city'     => 'school_city',
        'principal_name'  => 'principal_name',
        'committee_chair' => 'committee_chair',
    ];

    private static ?array $cache = null;

    public static function all(): array
    {
        if (self::$cache !== null) {
            return self::$cache;
        }
        $d = array_fill_keys(array_keys(self::MAP), '');
        $d['bg_mode']    = 'preset';
        $d['bg_preset']  = 'ocean';
        $d['bg_overlay'] = '45';

        try {
            $keys = array_values(self::MAP);
            $in   = implode(',', array_fill(0, count($keys), '?'));
            $st   = db()->prepare("SELECT setting_key, setting_value FROM system_settings WHERE setting_key IN ({$in})");
            $st->execute($keys);
            $rev = array_flip(self::MAP);
            foreach ($st->fetchAll() as $r) {
                $k = $rev[$r['setting_key']] ?? null;
                if ($k !== null && $r['setting_value'] !== null) {
                    $d[$k] = (string) $r['setting_value'];
                }
            }
        } catch (\Throwable $e) {
            error_log('[brand] ' . $e->getMessage());
        }

        if (!in_array($d['bg_mode'], ['preset', 'rotate', 'image'], true)) {
            $d['bg_mode'] = 'preset';
        }
        if (!isset(self::PRESETS[$d['bg_preset']])) {
            $d['bg_preset'] = 'ocean';
        }
        $o = ctype_digit($d['bg_overlay']) ? (int) $d['bg_overlay'] : 45;
        $d['bg_overlay'] = (string) min(80, $o);
        foreach (['logo_app', 'logo_school', 'bg_image'] as $f) {
            if ($d[$f] !== '' && !CardAssetService::isValidName($d[$f])) {
                $d[$f] = '';
            }
        }
        return self::$cache = $d;
    }

    /** @param array<string,string> $values kunci pendek (lihat MAP) => nilai */
    public static function save(array $values): void
    {
        foreach ($values as $k => $v) {
            if (isset(self::MAP[$k])) {
                SettingService::set(self::MAP[$k], (string) $v);
            }
        }
        self::$cache = null;
    }

    public static function tagline(string $fallback = ''): string
    {
        $t = trim(self::all()['tagline']);
        return $t !== '' ? $t : $fallback;
    }

    /** Alamat gambar (logo_app, logo_school, bg_image) atau null jika belum ada / berkas hilang. */
    public static function fileUrl(string $key): ?string
    {
        $n = self::all()[$key] ?? '';
        if ($n === '' || !is_file(CardAssetService::path($n))) {
            return null;
        }
        return url('/brand/' . $n);
    }

    /** Hanya berkas yang sedang dipakai yang boleh disajikan ke publik. */
    public static function isCurrentFile(string $name): bool
    {
        $a = self::all();
        return $name !== '' && in_array($name, [$a['logo_app'], $a['logo_school'], $a['bg_image']], true);
    }

    // ------------------------------------------------------------------
    //  Latar
    // ------------------------------------------------------------------

    public static function activePreset(): string
    {
        $b = self::all();
        if ($b['bg_mode'] === 'rotate') {
            $keys = array_keys(self::PRESETS);
            return $keys[((int) date('z') + (int) date('Y')) % count($keys)];
        }
        return $b['bg_preset'];
    }

    public static function version(): string
    {
        $b = self::all();
        return substr(md5((string) json_encode([
            $b['bg_mode'], $b['bg_preset'], $b['bg_image'], $b['bg_overlay'],
            $b['bg_mode'] === 'rotate' ? date('Ymd') : '',
        ])), 0, 8);
    }

    public static function themeCss(): string
    {
        $b   = self::all();
        $css = '';
        foreach (self::PRESETS as $k => $p) {
            $css .= '.bgp-' . $k . '{background:' . $p[1] . ";}\n";
        }
        $img = $b['bg_mode'] === 'image' ? self::fileUrl('bg_image') : null;
        if ($img !== null) {
            $img = (string) preg_replace('/[^A-Za-z0-9._~\/:\-]/', '', $img);
            $a   = round(((int) $b['bg_overlay']) / 100, 2);
            $css .= "body{background-image:linear-gradient(rgba(5,8,22,{$a}),rgba(5,8,22,{$a})),url('{$img}');"
                . "background-size:cover;background-position:center;background-repeat:no-repeat;background-attachment:fixed;}\n";
        } else {
            $css .= 'body{background:' . self::PRESETS[self::activePreset()][1] . ";background-attachment:fixed;}\n";
        }
        return $css;
    }

    // ------------------------------------------------------------------
    //  Potongan HTML untuk layout dan tampilan
    // ------------------------------------------------------------------

    /** Logo di dalam bingkai kaca. $size: sm | lg | bl */
    public static function frame(string $url, string $alt, string $size = 'sm'): string
    {
        return '<span class="logo-frame logo-' . e($size) . '"><img src="' . e($url) . '" alt="' . e($alt) . '"></span>';
    }

    public static function head(bool $theme = true): string
    {
        $h = '<link rel="icon" type="image/png" href="' . e(url('/assets/images/sora.png')) . '">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/brand.css')) . '?v=47" rel="stylesheet">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/logo-frame.css')) . '?v=38" rel="stylesheet">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/readable.css')) . '?v=15" rel="stylesheet">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/polish.css')) . '?v=16" rel="stylesheet">' . "\n";
        if ($theme) {
            $h .= '<link href="' . e(url('/theme.css')) . '?v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
            $h .= '<link href="' . e(url('/area.css')) . '?a=' . e(AreaBgService::area()) . '&amp;v=' . e(AreaBgService::version()) . '" rel="stylesheet">' . "\n";
        }
        $h .= \App\Services\ThemeService::links();
        // NESTA-FASE37: logo tanpa bingkai kaca + kilau (dimuat paling akhir agar menang atas CSS lain)
        $h .= '<link href="' . e(url('/assets/css/logo-shine.css')) . '?v=37" rel="stylesheet">' . "\n";
        $h .= '<script src="' . e(url('/assets/js/logo-shine.js')) . '?v=37" defer></script>' . "\n";
        $h .= '<link href="' . e(url('/assets/css/brand-identity.css')) . '?v=39" rel="stylesheet">' . "\n";
        $h .= '<script src="' . e(url('/assets/js/identity-fit.js')) . '?v=39" defer></script>' . "\n";
        $h .= '<link href="' . e(url('/assets/css/responsive.css')) . '?v=6" rel="stylesheet">' . "\n";
        return $h;
    }

    /** Logo kiri + wordmark & tagline di tengah + logo kanan. Logo 1 kosong = favicon di kiri; logo 2 kosong = kanan kosong. */
    public static function identity(string $variant): string
    {
        $mark = static fn(string $src, string $alt): string =>
            '<span class="logo-shine"><img class="brand-logo-img brand-identity-logo" src="' . e($src) . '" alt="' . e($alt) . '"></span>';

        $school = self::fileUrl('logo_school');
        $app    = self::fileUrl('logo_app');
        $left   = $school !== null
            ? $mark($school, 'Logo sekolah')
            : $mark(url('/assets/images/sora.png'), 'Logo bawaan');
        $right  = $app !== null ? $mark($app, 'Logo aplikasi') : '';
        $title  = $variant === 'login'
            ? '<h1 class="brand-title brand-identity-name">' . e(self::APP_NAME) . '</h1>'
            : '<span class="brand-identity-name">' . e(self::APP_NAME) . '</span>';

        return '<div class="brand-identity brand-identity-' . e($variant) . '">'
            . '<span class="brand-identity-side brand-identity-left">' . $left . '</span>'
            . '<span class="brand-identity-copy">' . $title
            . '<span class="brand-identity-tagline">' . e(self::APP_TAGLINE) . '</span></span>'
            . '<span class="brand-identity-side brand-identity-right">' . $right . '</span>'
            . '</div>';
    }

    /** Logo kecil di bar atas (dipakai halaman memilih). Logo 1 kosong = favicon di kiri. */
    public static function navMarks(): string
    {
        $s = self::fileUrl('logo_school');
        $h = '<span class="logo-shine"><img class="brand-logo-img" src="'
            . e($s ?? url('/assets/images/sora.png')) . '" alt="' . ($s !== null ? 'Logo sekolah' : 'Logo bawaan') . '"></span>';
        $a = self::fileUrl('logo_app');
        if ($a !== null) {
            $h .= ' <span class="logo-shine"><img class="brand-logo-img" src="' . e($a) . '" alt="Logo aplikasi"></span>';
        }
        return $h;
    }

    /** Logo besar di halaman login. */
    public static function logoRow(): string
    {
        $h = '<div class="brand-logos">';
        $s = self::fileUrl('logo_school');
        if ($s !== null) {
            $h .= '<span class="logo-shine"><img class="brand-logo-lg" src="' . e($s) . '" alt="Logo sekolah"></span>';
        }
        $a = self::fileUrl('logo_app');
        $h .= $a !== null
            ? '<span class="logo-shine"><img class="brand-logo-lg" src="' . e($a) . '" alt="Logo aplikasi"></span>'
            : '<span class="logo-shine"><img class="brand-logo-lg" src="' . e(url('/assets/images/sora.png')) . '" alt="Logo S"></span>';
        return $h . '</div>';
    }

    /** Teks di bawah judul halaman login. */
    public static function loginSub(): string
    {
        $b = self::all();
        $h = '';
        if (trim($b['school_name']) !== '') {
            $h .= '<p class="brand-school">' . e($b['school_name']) . '</p>';
        }
        $t = trim($b['tagline']);
        if ($t === '') {
            return $h . '<p class="brand-sub">Panel Administrator</p>';
        }
        return $h . '<p class="brand-sub">' . e($t) . '</p><p class="brand-sub brand-sub-s">Panel Administrator</p>';
    }

    /** Tagline kecil di bawah judul halaman memilih. */
    public static function voteTag(): string
    {
        $t = trim(self::all()['tagline']);
        return $t === '' ? '' : '<span class="vote-tag">' . e($t) . '</span>';
    }

    /** @param string $variant page | card | fixed */
    public static function footer(string $variant = 'page'): string
    {
        return '<footer class="app-foot app-foot-' . e($variant) . '">&copy; ' . e(self::FOOTER) . '</footer>';
    }

    /** Logo untuk kop PDF (data URI, tanpa akses jaringan). */
    public static function pdfLogos(int $height = 44): string
    {
        $out = '';
        foreach (['logo_school', 'logo_app'] as $k) {
            $n = self::all()[$k];
            if ($n === '') {
                continue;
            }
            $p = CardAssetService::path($n);
            if (!is_file($p)) {
                continue;
            }
            $bin = @file_get_contents($p);
            if ($bin === false) {
                continue;
            }
            $out .= '<img src="data:image/png;base64,' . base64_encode($bin) . '" style="height:' . $height . 'px;margin:0 6px 4px 0;"> ';
        }
        if ($out === '') {
            $path = base_path('public/assets/images/sora.png');
            if (!is_file($path)) {
                throw new \RuntimeException('Logo fallback sora.png tidak ditemukan.');
            }
            $fallback = file_get_contents($path);
            if ($fallback === false) {
                throw new \RuntimeException('Logo fallback sora.png tidak dapat dibaca.');
            }
            $out = '<img src="data:image/png;base64,' . base64_encode($fallback) . '" style="height:' . $height . 'px;margin:0 6px 4px 0;"> ';
        }
        return $out === '' ? '' : '<div>' . $out . '</div>';
    }
}