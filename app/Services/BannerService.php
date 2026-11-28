<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Services;

/**
 * Gambar untuk Dashboard Pemilihan (Kepala Sekolah): spanduk pemilihan, flyer calon, dan surat suara.
 * Daftar disimpan sebagai JSON di system_settings (kunci board_banners_{id pemilihan}).
 * Berkas gambar disimpan lewat CardAssetService (storage/uploads/cards).
 */
final class BannerService
{
    public const KINDS = ['banner' => 'Spanduk pemilihan', 'flyer' => 'Flyer calon', 'ballot' => 'Surat suara'];
    public const MAX   = 24;

    private static function key(int $eid): string
    {
        return 'board_banners_' . $eid;
    }

    /** @return array<int,array{file:string,kind:string,caption:string}> */
    public static function list(int $eid): array
    {
        $a = json_decode(SettingService::get(self::key($eid), ''), true);
        if (!is_array($a)) {
            return [];
        }
        $out = [];
        foreach ($a as $r) {
            if (!is_array($r)) {
                continue;
            }
            $f = (string) ($r['file'] ?? '');
            if (!CardAssetService::isValidName($f) || !is_file(CardAssetService::path($f))) {
                continue;
            }
            $k = (string) ($r['kind'] ?? 'banner');
            if (!isset(self::KINDS[$k])) {
                $k = 'banner';
            }
            $out[] = ['file' => $f, 'kind' => $k, 'caption' => mb_substr((string) ($r['caption'] ?? ''), 0, 80)];
        }
        return $out;
    }

    public static function count(int $eid): int
    {
        return count(self::list($eid));
    }

    private static function put(int $eid, array $list): void
    {
        SettingService::set(self::key($eid), (string) json_encode(array_values($list), JSON_UNESCAPED_UNICODE));
    }

    public static function url(string $file): string
    {
        return url('/banner/' . $file);
    }

    public static function add(int $eid, string $file, string $kind, string $caption): void
    {
        $l = self::list($eid);
        $l[] = ['file' => $file, 'kind' => isset(self::KINDS[$kind]) ? $kind : 'banner', 'caption' => mb_substr($caption, 0, 80)];
        self::put($eid, $l);
    }

    public static function remove(int $eid, string $file): bool
    {
        $l = self::list($eid);
        $n = array_values(array_filter($l, static fn($r) => $r['file'] !== $file));
        if (count($n) === count($l)) {
            return false;
        }
        self::put($eid, $n);
        return true;
    }

    public static function move(int $eid, string $file, string $dir): void
    {
        $l = self::list($eid);
        foreach ($l as $i => $r) {
            if ($r['file'] !== $file) {
                continue;
            }
            $j = $dir === 'up' ? $i - 1 : $i + 1;
            if (isset($l[$j])) {
                [$l[$i], $l[$j]] = [$l[$j], $l[$i]];
                self::put($eid, $l);
            }
            return;
        }
    }

    /** Hanya berkas yang sedang terdaftar sebagai banner yang boleh disajikan. */
    public static function isUsed(string $name): bool
    {
        if (!CardAssetService::isValidName($name)) {
            return false;
        }
        $st = db()->prepare("SELECT 1 FROM system_settings WHERE setting_key LIKE 'board_banners%' AND setting_value LIKE :n LIMIT 1");
        $st->execute(['n' => '%' . $name . '%']);
        return (bool) $st->fetchColumn();
    }
}