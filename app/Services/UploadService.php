<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Services;

/**
 * Unggah foto calon. Berkas diperiksa isinya (bukan hanya namanya), digambar ulang
 * dengan GD (membuang data tersembunyi), diperkecil, lalu disimpan dengan nama acak
 * di storage/uploads/candidates (folder yang tidak bisa dibuka langsung dari web).
 */
final class UploadService
{
    public const MAX_BYTES  = 2097152;   // 2 MB
    public const MAX_PIXELS = 24000000;  // 24 megapiksel
    public const MAX_SIDE   = 800;       // sisi terpanjang hasil akhir (piksel)

    public static function dir(): string
    {
        return base_path('storage/uploads/candidates');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32}\.jpg$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    /**
     * @param array{name:string,tmp_name:string,error:int,size:int}|null $file
     * @return string|null nama berkas tersimpan; null jika tidak ada unggahan atau gagal (lihat $error)
     */
    public static function savePhoto(?array $file, ?string &$error = null): ?string
    {
        $error = null;
        if ($file === null || $file['error'] === UPLOAD_ERR_NO_FILE) {
            return null;
        }
        if ($file['error'] === UPLOAD_ERR_INI_SIZE || $file['error'] === UPLOAD_ERR_FORM_SIZE) {
            $error = 'Foto terlalu besar. Maksimal 2 MB.';
            return null;
        }
        if ($file['error'] !== UPLOAD_ERR_OK) {
            $error = 'Foto gagal diunggah (kode ' . $file['error'] . '). Coba lagi.';
            return null;
        }
        if ($file['size'] > self::MAX_BYTES) {
            $error = 'Foto terlalu besar. Maksimal 2 MB.';
            return null;
        }
        if (!is_uploaded_file($file['tmp_name'])) {
            $error = 'Berkas unggahan tidak valid.';
            return null;
        }
        if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg')) {
            $error = 'Ekstensi GD di PHP belum aktif, foto tidak dapat diproses.';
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
            $error = 'Resolusi foto terlalu besar. Kecilkan foto lalu coba lagi.';
            return null;
        }

        @ini_set('memory_limit', '256M');
        $raw = file_get_contents($file['tmp_name']);
        $src = $raw === false ? false : @imagecreatefromstring($raw);
        if ($src === false) {
            $error = 'Foto rusak atau format tidak didukung.';
            return null;
        }

        $scale = min(1.0, self::MAX_SIDE / max($w, $h));
        $nw = max(1, (int) round($w * $scale));
        $nh = max(1, (int) round($h * $scale));
        $dst = imagecreatetruecolor($nw, $nh);
        imagefill($dst, 0, 0, (int) imagecolorallocate($dst, 255, 255, 255));
        imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);

        if (!is_dir(self::dir())) {
            @mkdir(self::dir(), 0775, true);
        }
        $name = bin2hex(random_bytes(16)) . '.jpg';
        $ok = imagejpeg($dst, self::path($name), 85);
        imagedestroy($src);
        imagedestroy($dst);

        if (!$ok) {
            $error = 'Foto gagal disimpan. Periksa izin folder storage/uploads.';
            return null;
        }
        return $name;
    }

    public static function duplicatePhoto(?string $name): ?string
    {
        if ($name === null || $name === '') {
            return null;
        }
        if (!self::isValidName($name)) {
            throw new \RuntimeException('Nama berkas foto calon tidak valid.');
        }

        $source = self::path($name);
        if (!is_file($source)) {
            throw new \RuntimeException('Berkas foto calon tidak ditemukan.');
        }

        $copy = bin2hex(random_bytes(16)) . '.jpg';
        $target = self::path($copy);
        if (!copy($source, $target)) {
            if (is_file($target)) {
                @unlink($target);
            }
            throw new \RuntimeException('Foto calon gagal disalin.');
        }
        return $copy;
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
}