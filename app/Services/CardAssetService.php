<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Services;

/**
 * Gambar untuk kartu login (latar, logo, dan foto tambahan). Berkas diperiksa isinya, digambar ulang dengan GD,
 * diperkecil, dan disimpan dengan nama acak di storage/uploads/cards (tidak bisa dibuka langsung dari web).
 * Latar disimpan JPG; logo disimpan PNG agar bagian transparan tetap transparan.
 */
final class CardAssetService
{
    public const MAX_BYTES  = 3145728;   // 3 MB
    public const MAX_PIXELS = 24000000;
    public const BG_SIDE    = 2560;
    public const LOGO_SIDE  = 600;

    public static function dir(): string
    {
        return base_path('storage/uploads/cards');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32}\.(jpg|png)$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    /** Membaca $_FILES[$key] (isian berkas biasa). Null jika tidak ada. */
    public static function upload(string $key): ?array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error']) || is_array($f['error'])) {
            return null;
        }
        return [
            'name'     => (string) ($f['name'] ?? ''),
            'tmp_name' => (string) ($f['tmp_name'] ?? ''),
            'error'    => (int) $f['error'],
            'size'     => (int) ($f['size'] ?? 0),
        ];
    }

    /**
     * @param string $kind 'background', 'logo', atau 'photo2'
     * @return string|null nama berkas tersimpan; null jika tidak ada unggahan atau gagal (lihat $error)
     */
    public static function save(?array $file, string $kind, ?string &$error = null): ?string
    {
        $error = null;
        if ($file === null || $file['error'] === UPLOAD_ERR_NO_FILE) {
            return null;
        }
        if ($file['error'] === UPLOAD_ERR_INI_SIZE || $file['error'] === UPLOAD_ERR_FORM_SIZE) {
            $error = 'Berkas melebihi batas unggah PHP. Kecilkan gambar (maksimal 3 MB) atau naikkan upload_max_filesize di php.ini.';
            return null;
        }
        if ($file['error'] !== UPLOAD_ERR_OK) {
            $error = 'Gagal diunggah (kode ' . $file['error'] . '). Coba lagi.';
            return null;
        }
        if ($file['size'] > self::MAX_BYTES) {
            $error = 'Gambar terlalu besar. Maksimal 3 MB.';
            return null;
        }
        if (!is_uploaded_file($file['tmp_name'])) {
            $error = 'Berkas unggahan tidak valid.';
            return null;
        }
        if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg') || !function_exists('imagepng')) {
            $error = 'Ekstensi GD di PHP belum aktif.';
            return null;
        }

        $info = @getimagesize($file['tmp_name']);
        if ($info === false || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true)) {
            $error = 'Berkas harus berupa gambar JPG, PNG, atau WEBP.';
            return null;
        }
        $w = (int) $info[0];
        $h = (int) $info[1];
        if ($w < 1 || $h < 1 || $w * $h > self::MAX_PIXELS) {
            $error = 'Resolusi gambar terlalu besar. Kecilkan lalu coba lagi.';
            return null;
        }

        @ini_set('memory_limit', '256M');
        $raw = file_get_contents($file['tmp_name']);
        $src = $raw === false ? false : @imagecreatefromstring($raw);
        if ($src === false) {
            $error = 'Gambar rusak atau format tidak didukung.';
            return null;
        }

        $isOverlay = in_array($kind, ['logo', 'photo2'], true);
        $max       = $isOverlay ? self::LOGO_SIDE : self::BG_SIDE;
        $scale  = min(1.0, $max / max($w, $h));
        $nw = max(1, (int) round($w * $scale));
        $nh = max(1, (int) round($h * $scale));
        $dst = imagecreatetruecolor($nw, $nh);
        if ($isOverlay) {
            imagealphablending($dst, false);
            imagesavealpha($dst, true);
            imagefill($dst, 0, 0, (int) imagecolorallocatealpha($dst, 0, 0, 0, 127));
        } else {
            imagefill($dst, 0, 0, (int) imagecolorallocate($dst, 255, 255, 255));
        }
        imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);

        if (!is_dir(self::dir())) {
            @mkdir(self::dir(), 0775, true);
        }
        $name = bin2hex(random_bytes(16)) . ($isOverlay ? '.png' : '.jpg');
        $ok = $isOverlay ? imagepng($dst, self::path($name), 6) : imagejpeg($dst, self::path($name), 88);
        imagedestroy($src);
        imagedestroy($dst);

        if (!$ok) {
            $error = 'Gambar gagal disimpan. Periksa izin folder storage/uploads.';
            return null;
        }
        return $name;
    }

    /** Menggandakan berkas dengan nama acak baru (dipakai saat menyalin desain). */
    public static function copy(?string $name): ?string
    {
        if ($name === null || !self::isValidName($name) || !is_file(self::path($name))) {
            return null;
        }
        $ext = pathinfo($name, PATHINFO_EXTENSION);
        $new = bin2hex(random_bytes(16)) . '.' . $ext;
        return @copy(self::path($name), self::path($new)) ? $new : null;
    }

    public static function delete(?string $name): void
    {
        if ($name !== null && self::isValidName($name)) {
            $p = self::path($name);
            if (is_file($p)) {
                @unlink($p);
            }
        }
    }

    /** @param string[] $names */
    public static function deleteMany(array $names): void
    {
        foreach ($names as $n) {
            self::delete((string) $n);
        }
    }
}