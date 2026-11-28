<?php
// NESTA-FASE10
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AreaBgService;
use App\Services\AuditService;
use App\Services\CardAssetService;

/** Pengaturan latar per halaman (Super Admin) + rute publik /area.css dan /bg/{nama}. */
final class BackgroundController
{
    public function index(): void
    {
        View::render('backgrounds/index', ['title' => 'Latar Halaman'], 'main');
    }

    public function save(): void
    {
        $errors   = [];
        $overlays = [];
        foreach (AreaBgService::AREAS as $area => $info) {
            $ov = Input::str('overlay_' . $area);
            if ($ov === '' || !ctype_digit($ov) || (int) $ov > 80) {
                $errors[] = 'Kegelapan lapisan "' . $info[0] . '" harus 0-80.';
                $ov = '40';
            }
            $overlays[$area] = (int) $ov;
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/backgrounds');
        }

        $old = [];
        $new = [];
        $upErr = [];
        $vals = [];
        foreach (AreaBgService::AREAS as $area => $info) {
            $cur = AreaBgService::get($area);
            $row = ['overlay' => $overlays[$area]];
            foreach (AreaBgService::DEVICES as $dev => $devLabel) {
                $file = (string) $cur[$dev];
                if ($file !== '' && Input::flag('remove_' . $area . '_' . $dev)) {
                    $old[] = $file;
                    $file = '';
                }
                $err = null;
                $saved = CardAssetService::save(CardAssetService::upload('bg_' . $area . '_' . $dev), 'background', $err);
                if ($err !== null) {
                    $upErr[] = $info[0] . ' (' . $devLabel . '): ' . $err;
                } elseif ($saved !== null) {
                    $new[] = $saved;
                    if ($file !== '') {
                        $old[] = $file;
                    }
                    $file = $saved;
                }
                $row[$dev] = $file;
            }
            $vals[$area] = $row;
        }

        try {
            foreach ($vals as $area => $row) {
                AreaBgService::save($area, $row);
            }
        } catch (\Throwable $ex) {
            error_log('[areabg] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/backgrounds');
        }

        CardAssetService::deleteMany($old);   // berkas lama dihapus hanya setelah data baru tersimpan
        AuditService::log('area_bg_saved', 'setting', null, 'Mengubah latar per halaman');
        flash('success', 'Latar halaman disimpan.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/backgrounds');
    }

    public function reset(): void
    {
        $area = Input::str('area');
        if (!isset(AreaBgService::AREAS[$area])) {
            flash('error', 'Area tidak valid.');
            redirect('/backgrounds');
        }
        $c = AreaBgService::get($area);
        $files = array_values(array_filter([(string) $c['desktop'], (string) $c['mobile']], static fn($f) => $f !== ''));
        AreaBgService::save($area, ['desktop' => '', 'mobile' => '', 'overlay' => 40]);
        CardAssetService::deleteMany($files);
        AuditService::log('area_bg_reset', 'setting', null, 'Latar ' . $area . ' dikembalikan ke bawaan');
        flash('success', 'Latar "' . AreaBgService::AREAS[$area][0] . '" dikembalikan ke tema bawaan.');
        redirect('/backgrounds');
    }

    /** Stylesheet latar untuk satu area (publik). Nilai berasal dari nama berkas yang sudah divalidasi. */
    public function css(): void
    {
        $a = $_GET['a'] ?? '';
        $css = (is_string($a) && isset(AreaBgService::AREAS[$a])) ? AreaBgService::css($a) : '';
        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }

    /** Gambar latar (publik, hanya berkas yang sedang dipakai). */
    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name) || !AreaBgService::isCurrentFile($name)) {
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
}