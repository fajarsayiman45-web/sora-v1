<?php
// NESTA-FASE10
declare(strict_types=1);

namespace App\Services;

use App\Helpers\Router;

/**
 * Latar per halaman (area) dan per perangkat (komputer / HP).
 * Nilai disimpan di tabel system_settings dengan kunci bg_{area}_{desktop|mobile|overlay}.
 * Berkas gambar disimpan lewat CardAssetService (storage/uploads/cards) dan disajikan lewat /bg/{nama}.
 */
final class AreaBgService
{
    /** kunci area => [nama tampil, keterangan] */
    public const AREAS = [
        'login'  => ['Halaman Login',            'Halaman pertama yang dilihat pemilih dan admin sebelum masuk.'],
        'panel'  => ['Dashboard dan Menu Admin', 'Dashboard dan semua menu setelah admin / panitia / kepala sekolah login.'],
        'vote'   => ['Halaman Memilih Paslon',   'Surat suara tempat pemilih memilih calon, serta halaman pesan setelah scan QR.'],
        'result' => ['Halaman Hasil',            'Halaman hasil pemilihan yang sudah dibuka.'],
    ];

    public const DEVICES = ['desktop' => 'Komputer / Tablet', 'mobile' => 'HP'];

    private static ?array $cache = null;

    /** @return array<string,array{desktop:string,mobile:string,overlay:int}> */
    public static function all(): array
    {
        if (self::$cache !== null) {
            return self::$cache;
        }
        $out  = [];
        $keys = [];
        foreach (self::AREAS as $a => $_) {
            $out[$a] = ['desktop' => '', 'mobile' => '', 'overlay' => 40];
            foreach (['desktop', 'mobile', 'overlay'] as $f) {
                $keys['bg_' . $a . '_' . $f] = [$a, $f];
            }
        }
        try {
            $in = implode(',', array_fill(0, count($keys), '?'));
            $st = db()->prepare("SELECT setting_key, setting_value FROM system_settings WHERE setting_key IN ({$in})");
            $st->execute(array_keys($keys));
            foreach ($st->fetchAll() as $r) {
                [$a, $f] = $keys[$r['setting_key']] ?? [null, null];
                if ($a === null || $r['setting_value'] === null) {
                    continue;
                }
                $v = (string) $r['setting_value'];
                if ($f === 'overlay') {
                    if (ctype_digit($v)) {
                        $out[$a]['overlay'] = min(80, (int) $v);
                    }
                } elseif (CardAssetService::isValidName($v)) {
                    $out[$a][$f] = $v;
                }
            }
        } catch (\Throwable $e) {
            error_log('[areabg] ' . $e->getMessage());
        }
        return self::$cache = $out;
    }

    public static function get(string $area): array
    {
        return self::all()[$area] ?? ['desktop' => '', 'mobile' => '', 'overlay' => 40];
    }

    /** @param array{desktop:string,mobile:string,overlay:string|int} $v */
    public static function save(string $area, array $v): void
    {
        if (!isset(self::AREAS[$area])) {
            return;
        }
        SettingService::set('bg_' . $area . '_desktop', (string) $v['desktop']);
        SettingService::set('bg_' . $area . '_mobile', (string) $v['mobile']);
        SettingService::set('bg_' . $area . '_overlay', (string) (int) $v['overlay']);
        self::$cache = null;
    }

    /** Alamat gambar, atau null jika kosong / berkas hilang. */
    public static function fileUrl(string $name): ?string
    {
        if ($name === '' || !CardAssetService::isValidName($name) || !is_file(CardAssetService::path($name))) {
            return null;
        }
        return url('/bg/' . $name);
    }

    /** Hanya berkas yang sedang dipakai yang boleh disajikan ke publik. */
    public static function isCurrentFile(string $name): bool
    {
        if ($name === '') {
            return false;
        }
        foreach (self::all() as $c) {
            if ($name === $c['desktop'] || $name === $c['mobile']) {
                return true;
            }
        }
        return false;
    }

    /** Area untuk halaman yang sedang dibuka (menentukan latar mana yang dipakai). */
    public static function area(): string
    {
        $p = Router::$currentPath;
        if ($p === '/login' || $p === '/') {
            return 'login';
        }
        if (str_starts_with($p, '/vote') || str_starts_with($p, '/v/')) {
            return 'vote';
        }
        if (str_starts_with($p, '/results/')) {
            return 'result';
        }
        return auth_user() !== null ? 'panel' : 'login';
    }

    public static function version(): string
    {
        return substr(md5((string) json_encode(self::all())), 0, 8);
    }

    public static function css(string $area): string
    {
        if (!isset(self::AREAS[$area])) {
            return '';
        }
        $c = self::get($area);
        $d = self::fileUrl((string) $c['desktop']);
        $m = self::fileUrl((string) $c['mobile']);
        $desk = $d ?? $m;
        $mob  = $m ?? $d;
        if ($desk === null || $mob === null) {
            return '';
        }
        $a   = round(((int) $c['overlay']) / 100, 2);
        $img = static function (string $u) use ($a): string {
            $u = (string) preg_replace('/[^A-Za-z0-9._~\/:\-]/', '', $u);
            return "linear-gradient(rgba(5,8,22,{$a}),rgba(5,8,22,{$a})),url('{$u}')";
        };
        $css  = 'body{background-image:' . $img($desk) . ';background-size:cover;background-position:center;background-repeat:no-repeat;background-attachment:fixed;}' . "\n";
        $css .= '@media (max-width:767.98px){body{background-image:' . $img($mob) . ';background-attachment:scroll;}}' . "\n";
        return $css;
    }
}