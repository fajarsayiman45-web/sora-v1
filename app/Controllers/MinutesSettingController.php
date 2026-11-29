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
        $m = MinutesSettings::all();
        $elections = array_values(array_filter(
            Election::all(),
            static fn(array $e): bool => in_array((string) $e['status'], ['closed', 'published'], true)
        ));
        View::render('minutes/settings', [
            'title'     => 'Atur Berita Acara',
            'm'         => $m,
            'signers'   => $signers,
            'elections' => $elections,
            'contoh'    => MinutesService::tanggalKata((string) $m['document_date']),
            'templates' => array_keys(MinutesSettings::templates()),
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
        foreach (['font_size' => [9, 20], 'line_gap' => [0, 20], 'margin' => [5, 40]] as $key => [$min, $max]) {
            $v = $text[$key];
            if ($v === '' || !ctype_digit($v) || (int) $v < $min || (int) $v > $max) {
                $errors[] = MinutesSettings::LABEL[$key] . ' harus ' . $min . '-' . $max . '.';
            }
        }
        foreach (['logo_left_width', 'logo_right_width'] as $key) {
            $v = Input::str($key);
            if ($v === '' || !ctype_digit($v) || (int) $v < 30 || (int) $v > 200) {
                $errors[] = 'Lebar logo harus 30-200 px.';
            }
            $text[$key] = $v;
        }
        foreach (['logo_left_show', 'logo_right_show', 'include_participation', 'include_categories',
            'include_candidates', 'include_percentages', 'include_status', 'include_note'] as $key) {
            $text[$key] = Input::flag($key);
        }
        if (!in_array($text['align'], ['center', 'left', 'right'], true)) {
            $errors[] = 'Pilih perataan teks kop yang valid.';
        }
        if (!in_array($text['border'], ['double', 'single', 'none'], true)) {
            $errors[] = 'Pilih garis pembatas yang valid.';
        }
        if ($text['document_date'] !== '') {
            $date = \DateTimeImmutable::createFromFormat('!Y-m-d', $text['document_date']);
            if (!$date || $date->format('Y-m-d') !== $text['document_date']) {
                $errors[] = 'Tanggal dokumen tidak valid.';
            }
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/minutes-setting');
        }

        $new   = [];
        $upErr = [];
        $logos = [];
        foreach (['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'] as $k => $label) {
            $file = (string) $cur[$k];
            if ($file !== '' && Input::flag('remove_' . $k)) {
                $file = '';
            }
            $err   = null;
            $upload = CardAssetService::upload($k);
            if ($upload !== null && in_array($upload['error'], [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)) {
                $err = 'Gambar terlalu besar. Maksimal 2 MB.';
                $saved = null;
            } elseif ($upload !== null && $upload['error'] === UPLOAD_ERR_OK && $upload['size'] > 2097152) {
                $err = 'Gambar terlalu besar. Maksimal 2 MB.';
                $saved = null;
            } else {
                $saved = CardAssetService::save($upload, 'logo', $err);
            }
            if ($err !== null) {
                $upErr[] = $label . ': ' . $err;
            } elseif ($saved !== null) {
                $new[] = $saved;
                $file = $saved;
            }
            $logos[$k] = $file;
        }

        $rows = [];
        $previousSigners = MinutesSettings::signers();
        $submitted = $_POST['signer_name'] ?? [];
        $count = is_array($submitted) ? min(count($submitted), MinutesSettings::MAX_SIGNERS) : 0;
        for ($i = 0; $i < $count; $i++) {
            $n = (string) $i;
            $postedSignature = Input::nested('signer_signature', $n);
            $signature = MinutesSettings::isSignature($postedSignature)
                ? $postedSignature
                : (string) ($previousSigners[$i]['signature'] ?? '');
            if (Input::flag('remove_signature_' . $i)) {
                $signature = '';
            }
            $upload = Input::file('signature', $n);
            $err = null;
            if ($upload !== null && in_array($upload['error'], [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)) {
                $err = 'Gambar tanda tangan terlalu besar. Maksimal 2 MB.';
            } elseif ($upload !== null && $upload['error'] === UPLOAD_ERR_OK && $upload['size'] > 2097152) {
                $err = 'Gambar tanda tangan terlalu besar. Maksimal 2 MB.';
            } else {
                $saved = CardAssetService::save($upload, 'logo', $err);
                if ($saved !== null) {
                    $new[] = $saved;
                    $signature = $saved;
                }
            }
            if ($err !== null) {
                $upErr[] = 'Penandatangan ' . ($i + 1) . ': ' . $err;
            }
            $rows[] = [
                'on' => 1,
                'name' => Input::nested('signer_name', $n),
                'role' => Input::nested('signer_role', $n),
                'org' => Input::nested('signer_org', $n),
                'position' => Input::nested('signer_position', $n),
                'idt' => Input::nested('signer_idt', $n),
                'idn' => Input::nested('signer_idn', $n),
                'signature' => $signature,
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

        AuditService::log('minutes_settings_saved', 'setting', null, 'Mengubah pengaturan Berita Acara');
        flash('success', 'Pengaturan Berita Acara disimpan.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/minutes-setting');
    }

    public function saveTemplate(): void
    {
        $name = trim(Input::str('template_name'));
        if ($name === '' || mb_strlen($name) > 60) {
            flash('error', 'Nama templat wajib diisi (maksimal 60 karakter).');
            redirect('/minutes-setting');
        }
        MinutesSettings::saveTemplate($name);
        flash('success', 'Templat "' . $name . '" disimpan dari pengaturan yang sudah tersimpan.');
        redirect('/minutes-setting');
    }

    public function applyTemplate(): void
    {
        $name = Input::str('template_choice');
        if (!MinutesSettings::applyTemplate($name)) {
            flash('error', 'Templat tidak ditemukan.');
            redirect('/minutes-setting');
        }
        flash('success', 'Templat diterapkan. Judul kegiatan, tempat, dan tanggal dokumen tetap.');
        redirect('/minutes-setting');
    }

    public function reset(): void
    {
        $defaults = [
            'title' => MinutesSettings::DEFAULT_TITLE, 'desc' => MinutesSettings::DEFAULT_DESC,
            'number' => '', 'org' => '', 'school' => '', 'period' => '', 'address' => '', 'extra' => '',
            'align' => 'center', 'border' => 'double', 'font_size' => '12', 'line_gap' => '2',
            'margin' => '20', 'doc_title' => MinutesSettings::DEFAULT_DOC_TITLE,
            'closing' => MinutesSettings::DEFAULT_CLOSING, 'place' => '',
            'document_date' => date('Y-m-d'), 'note' => '',
            'logo_left_show' => true, 'logo_right_show' => true, 'logo_left_width' => '80', 'logo_right_width' => '80',
            'include_participation' => true, 'include_categories' => true, 'include_candidates' => true,
            'include_percentages' => true, 'include_status' => true, 'include_note' => true,
        ];
        MinutesSettings::save($defaults, ['logo_left' => '', 'logo_right' => '']);
        MinutesSettings::saveSigners(MinutesSettings::defaultSigners());
        flash('success', 'Pengaturan berita acara dikembalikan ke bawaan.');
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
        if (!in_array((string) $e['status'], ['closed', 'published'], true)) {
            flash('error', 'PDF Berita Acara tersedia setelah pemilihan ditutup.');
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

    public function signature(string $name): void
    {
        if (!MinutesSettings::isSignature($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: image/png');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=300');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}