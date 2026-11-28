<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\CardAssetService;
use App\Services\MinutesService;
use App\Services\MinutesSettings;

/** Pengaturan Berita Acara. Hanya Super Admin (diatur di routes/web.php). */
final class MinutesSettingController
{
    public function index(): void
    {
        $signers = MinutesSettings::signers();
        while (count($signers) < MinutesSettings::MAX_SIGNERS) {
            $signers[] = ['on' => 0, 'pre' => '', 'role' => '', 'name' => '', 'idt' => 'NIP', 'idn' => ''];
        }
        View::render('minutes/settings', [
            'title'     => 'Atur Berita Acara',
            'm'         => MinutesSettings::all(),
            'signers'   => $signers,
            'elections' => Election::all(),
        ], 'main');
    }

    public function save(): void
    {
        $cur    = MinutesSettings::all();
        $text   = [];
        $errors = [];
        foreach (MinutesSettings::MAX as $k => $len) {
            $v = str_replace(["\r\n", "\r"], "\n", Input::str($k));
            $lines = array_map(static fn($l) => trim((string) preg_replace('/[ \t]+/u', ' ', $l)), explode("\n", $v));
            $v = trim(implode("\n", $lines));
            if ($k === 'number') {
                $v = str_replace("\n", ' ', $v);
            }
            if (mb_strlen($v) > $len) {
                $errors[] = MinutesSettings::LABEL[$k] . ' maksimal ' . $len . ' karakter.';
            }
            $text[$k] = $v;
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/minutes-setting');
        }

        $old   = [];
        $new   = [];
        $upErr = [];
        $logos = [];
        foreach (['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'] as $k => $label) {
            $file = (string) $cur[$k];
            if ($file !== '' && Input::flag('remove_' . $k)) {
                $old[] = $file;
                $file = '';
            }
            $err   = null;
            $saved = CardAssetService::save(CardAssetService::upload($k), 'logo', $err);
            if ($err !== null) {
                $upErr[] = $label . ': ' . $err;
            } elseif ($saved !== null) {
                $new[] = $saved;
                if ($file !== '') {
                    $old[] = $file;
                }
                $file = $saved;
            }
            $logos[$k] = $file;
        }

        $rows = [];
        for ($i = 0; $i < MinutesSettings::MAX_SIGNERS; $i++) {
            $n = (string) $i;
            $rows[] = [
                'on'   => Input::nestedFlag('sg_on', $n) ? 1 : 0,
                'pre'  => Input::nested('sg_pre', $n),
                'role' => Input::nested('sg_role', $n),
                'name' => Input::nested('sg_name', $n),
                'idt'  => Input::nested('sg_idt', $n),
                'idn'  => Input::nested('sg_idn', $n),
            ];
        }

        try {
            MinutesSettings::save($text, $logos);
            MinutesSettings::saveSigners($rows);
        } catch (\Throwable $ex) {
            error_log('[minutes-setting] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/minutes-setting');
        }

        CardAssetService::deleteMany($old);
        AuditService::log('minutes_settings_saved', 'setting', null, 'Mengubah pengaturan Berita Acara');
        flash('success', 'Pengaturan Berita Acara disimpan. Unduh Berita Acara di menu Laporan untuk melihat hasilnya.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/minutes-setting');
    }

    /** Pratinjau PDF Berita Acara memakai pengaturan yang sudah tersimpan (tidak mengubah data apa pun). */
    public function preview(): void
    {
        $raw = $_GET['e'] ?? '';
        $e   = (is_string($raw) && ctype_digit($raw)) ? Election::find((int) $raw) : null;
        if (!$e) {
            flash('error', 'Pilih pemilihan untuk pratinjau.');
            redirect('/minutes-setting');
        }
        try {
            $body = MinutesService::pdf($e);
        } catch (\Throwable $ex) {
            error_log('[minutes-preview] ' . $ex->getMessage());
            flash('error', 'Pratinjau gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ''));
            redirect('/minutes-setting');
        }
        session_write_close();
        header_remove('Content-Security-Policy');   // agar penampil PDF browser tidak terblokir
        header('Content-Type: application/pdf');
        header('Content-Disposition: inline; filename="pratinjau-berita-acara.pdf"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }

    public function logo(string $name): void
    {
        if (!MinutesSettings::isLogo($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=300');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}