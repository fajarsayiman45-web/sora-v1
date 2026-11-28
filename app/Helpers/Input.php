<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Helpers;

/** Membaca isian formulir dengan aman (selalu mengembalikan tipe yang diharapkan). */
final class Input
{
    public static function str(string $key): string
    {
        $v = $_POST[$key] ?? null;
        return is_string($v) ? trim($v) : '';
    }

    /** Untuk isian bernama seperti m_name[ketua]. */
    public static function nested(string $key, string $sub): string
    {
        $a = $_POST[$key] ?? null;
        if (!is_array($a)) {
            return '';
        }
        $v = $a[$sub] ?? null;
        return is_string($v) ? trim($v) : '';
    }

    public static function nestedFlag(string $key, string $sub): bool
    {
        $a = $_POST[$key] ?? null;
        return is_array($a) && isset($a[$sub]);
    }

    public static function flag(string $key): bool
    {
        return isset($_POST[$key]);
    }

    /** Berkas unggahan bernama seperti m_photo[ketua]. Null jika tidak ada. */
    public static function file(string $key, string $sub): ?array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error']) || !is_array($f['error']) || !isset($f['error'][$sub])) {
            return null;
        }
        return [
            'name'     => (string) ($f['name'][$sub] ?? ''),
            'tmp_name' => (string) ($f['tmp_name'][$sub] ?? ''),
            'error'    => (int) $f['error'][$sub],
            'size'     => (int) ($f['size'][$sub] ?? 0),
        ];
    }
}