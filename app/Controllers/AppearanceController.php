<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\BrandService;
use App\Services\CardAssetService;

/** Pengaturan tampilan dan identitas (hanya Super Admin), ditambah rute publik /theme.css dan /brand/{nama}. */
final class AppearanceController
{
    private const FILES = [
        'logo_app'    => ['kind' => 'logo',       'label' => 'Logo 2'],
        'logo_school' => ['kind' => 'logo',       'label' => 'Logo 1'],
        'bg_image'    => ['kind' => 'background', 'label' => 'Gambar latar'],
    ];

    public function index(): void
    {
        View::render('appearance/index', [
            'title'   => 'Tampilan',
            'b'       => BrandService::all(),
            'presets' => BrandService::PRESETS,
        ], 'main');
    }

    public function save(): void
    {
        $b = BrandService::all();
        $errors = [];

        $vals = [
            'tagline'         => self::clean('tagline', 80, 'Tagline', $errors),
            'school_name'     => self::clean('school_name', 100, 'Nama sekolah', $errors),
            'school_city'     => self::clean('school_city', 60, 'Kota', $errors),
            'principal_name'  => self::clean('principal_name', 100, 'Nama Kepala Sekolah', $errors),
            'committee_chair' => self::clean('committee_chair', 100, 'Nama Ketua Panitia', $errors),
        ];

        $mode = Input::str('bg_mode');
        if (!in_array($mode, ['preset', 'rotate', 'image'], true)) {
            $errors[] = 'Pilih jenis latar halaman.';
            $mode = 'preset';
        }
        $preset = Input::str('bg_preset');
        if (!isset(BrandService::PRESETS[$preset])) {
            $preset = $b['bg_preset'];
        }
        $ov = Input::str('bg_overlay');
        if ($ov === '' || !ctype_digit($ov) || (int) $ov > 80) {
            $errors[] = 'Kegelapan lapisan latar harus 0-80.';
            $ov = '45';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/appearance');
        }

        $old = [];
        $new = [];
        $upErr = [];
        foreach (self::FILES as $key => $f) {
            $cur = (string) $b[$key];
            if ($cur !== '' && Input::flag('remove_' . $key)) {
                $old[] = $cur;
                $cur = '';
            }
            $err = null;
            $saved = CardAssetService::save(CardAssetService::upload($key), $f['kind'], $err);
            if ($err !== null) {
                $upErr[] = $f['label'] . ': ' . $err;
            } elseif ($saved !== null) {
                $new[] = $saved;
                if ($cur !== '') {
                    $old[] = $cur;
                }
                $cur = $saved;
            }
            $vals[$key] = $cur;
        }
        if ($mode === 'image' && $vals['bg_image'] === '') {
            $mode = 'preset';
            $upErr[] = 'Gambar latar: belum ada gambar, tema bawaan dipakai sementara.';
        }

        try {
            BrandService::save($vals + ['bg_mode' => $mode, 'bg_preset' => $preset, 'bg_overlay' => $ov]);
        } catch (\Throwable $ex) {
            error_log('[appearance] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/appearance');
        }

        CardAssetService::deleteMany($old);   // berkas lama dihapus hanya setelah data baru tersimpan
        AuditService::log('appearance_saved', 'setting', null, 'Mengubah tampilan dan identitas aplikasi');
        flash('success', 'Pengaturan tampilan disimpan.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/appearance');
    }

    public function reset(): void
    {
        $b = BrandService::all();
        $files = array_values(array_filter([$b['logo_app'], $b['logo_school'], $b['bg_image']], static fn($f) => $f !== ''));
        BrandService::save([
            'tagline' => '', 'logo_app' => '', 'logo_school' => '',
            'bg_mode' => 'preset', 'bg_preset' => 'ocean', 'bg_image' => '', 'bg_overlay' => '45',
        ]);
        CardAssetService::deleteMany($files);
        AuditService::log('appearance_reset', 'setting', null, 'Tampilan dikembalikan ke bawaan');
        flash('success', 'Tampilan dikembalikan ke bawaan (identitas sekolah dan nama penanda tangan tidak diubah).');
        redirect('/appearance');
    }

    /** Stylesheet latar (publik). Semua nilai berasal dari daftar tema tetap atau nama berkas yang sudah divalidasi. */
    public function theme(): void
    {
        $css = BrandService::themeCss();
        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }

    /** Logo dan gambar latar (publik, hanya berkas yang sedang dipakai). */
    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name) || !BrandService::isCurrentFile($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: public, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    private static function clean(string $key, int $max, string $label, array &$errors): string
    {
        $v = (string) preg_replace('/\s+/u', ' ', Input::str($key));
        if (mb_strlen($v) > $max) {
            $errors[] = $label . ' maksimal ' . $max . ' karakter.';
        }
        return $v;
    }
}