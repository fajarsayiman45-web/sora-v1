<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AreaBgService;
use App\Services\AuditService;
use App\Services\SettingService;
use App\Services\ThemeService;

/** Pilih tema ekskul (hanya Super Admin) + penyaji /tema.css (publik). */
final class ThemeController
{
    public function index(): void
    {
        View::render('ekskul/index', [
            'title'   => 'Tema Ekskul',
            'themes'  => ThemeService::all(),
            'current' => ThemeService::current(),
        ], 'main');
    }

    public function save(): void
    {
        $slug = Input::str('theme');
        if (!isset(ThemeService::THEMES[$slug])) {
            flash('error', 'Pilih salah satu tema terlebih dahulu.');
            redirect('/ekskul-tema');
        }
        SettingService::set(ThemeService::KEY, $slug);
        AuditService::log('ekskul_theme_saved', 'setting', null, 'Tema ekskul diganti ke ' . ThemeService::THEMES[$slug]['name']);
        flash('success', 'Tema "' . ThemeService::THEMES[$slug]['name'] . '" diterapkan. Tekan Ctrl+F5 bila tampilan belum berubah.');
        redirect('/ekskul-tema');
    }

    public function reset(): void
    {
        SettingService::set(ThemeService::KEY, '');
        AuditService::log('ekskul_theme_reset', 'setting', null, 'Tema ekskul dinonaktifkan');
        flash('success', 'Tema dinonaktifkan. Tampilan kembali ke bawaan.');
        redirect('/ekskul-tema');
    }

    /** Stylesheet tema (publik, dipakai semua halaman). Nilai berasal dari konstanta yang sudah divalidasi. */
    public function css(): void
    {
        $slug = ThemeService::current();
        $a = $_GET['a'] ?? '';
        $hasImage = is_string($a) && class_exists(AreaBgService::class) && isset(AreaBgService::AREAS[$a]) && AreaBgService::css($a) !== '';
        $css = $slug !== '' ? ThemeService::css($slug, $hasImage) : "/* tema tidak aktif */\n";

        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }
}