<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\CardDesign;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\CardAssetService;

final class CardController
{
    private const SAMPLES = [
        ['name' => 'Ahmad Fauzi Ramadhan', 'class' => 'XI IPA 2',  'nis' => '2024-0123'],
        ['name' => 'Siti Nurhaliza',       'class' => 'X IPS 1',   'nis' => '2025-0045'],
        ['name' => 'Budi Santoso',         'class' => 'XII IPA 1', 'nis' => '2023-0210'],
        ['name' => 'Dewi Anggraini',       'class' => 'XI IPS 3',  'nis' => '2024-0178'],
        ['name' => 'Rizky Pratama',        'class' => 'X IPA 4',   'nis' => '2025-0099'],
        ['name' => 'Putri Maharani',       'class' => 'XII IPS 2', 'nis' => '2023-0301'],
        ['name' => 'Muhammad Iqbal',       'class' => 'XI IPA 3',  'nis' => '2024-0152'],
        ['name' => 'Nabila Zahra',         'class' => 'X IPS 2',   'nis' => '2025-0067'],
        ['name' => 'Fajar Nugraha',        'class' => 'XII IPA 3', 'nis' => '2023-0254'],
        ['name' => 'Alya Safitri',         'class' => 'XI IPS 1',  'nis' => '2024-0189'],
    ];

    public function edit(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        View::render('cards/edit', [
            'title'   => 'Desain Kartu Login',
            'e'       => $e,
            'design'  => CardDesign::forElection($eid),
            'sources' => CardDesign::otherWithDesign($eid),
            'sample'  => self::sampleCards(Election::displayName($e), 1)[0],
        ], 'main');
    }

    public function save(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/card';
        $cur  = CardDesign::forElection($eid);
        $errors = [];

        $d = [
            'orientation'  => Input::str('orientation') === 'portrait' ? 'portrait' : 'landscape',
            'qr_side'      => Input::str('qr_side') === 'left' ? 'left' : 'right',
            'bg_color'     => self::color('bg_color', 'Warna latar', $errors),
            'text_color'   => self::color('text_color', 'Warna teks', $errors),
            'accent_color' => self::color('accent_color', 'Warna aksen', $errors),
            'show_name'    => Input::flag('show_name') ? 1 : 0,
            'show_class'   => Input::flag('show_class') ? 1 : 0,
            'show_nis'     => Input::flag('show_nis') ? 1 : 0,
            'show_election' => Input::flag('show_election') ? 1 : 0,
        ];

        $overlay = Input::str('overlay_pct');
        if ($overlay === '' || !ctype_digit($overlay) || (int) $overlay > 80) {
            $errors[] = 'Kegelapan lapisan latar harus 0-80.';
            $overlay = '35';
        }
        $d['overlay_pct'] = (int) $overlay;

        $title    = Input::str('title');
        $subtitle = Input::str('subtitle');
        $footer   = Input::str('footer_text');
        if (mb_strlen($title) > 60)    { $errors[] = 'Judul maksimal 60 karakter.'; }
        if (mb_strlen($subtitle) > 80) { $errors[] = 'Sub judul maksimal 80 karakter.'; }
        if (mb_strlen($footer) > 120)  { $errors[] = 'Catatan bawah maksimal 120 karakter.'; }
        $d['title']       = $title;
        $d['subtitle']    = $subtitle !== '' ? $subtitle : null;
        $d['footer_text'] = $footer !== '' ? $footer : null;

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        // Gambar: latar, logo, dan foto tambahan
        $oldFiles = [];
        $newFiles = [];
        $uploadErrors = [];
        $labels = ['background' => 'Gambar latar', 'logo' => 'Logo', 'photo2' => 'Foto 2'];
        foreach (['background' => 'background_path', 'logo' => 'logo_path', 'photo2' => 'photo2_path'] as $kind => $col) {
            $d[$col] = $cur[$col];
            if ($d[$col] !== null && Input::flag('remove_' . $kind)) {
                $oldFiles[] = (string) $d[$col];
                $d[$col] = null;
            }
            $err = null;
            $saved = CardAssetService::save(CardAssetService::upload($kind), $kind, $err);
            if ($err !== null) {
                $uploadErrors[] = $labels[$kind] . ': ' . $err;
            } elseif ($saved !== null) {
                $newFiles[] = $saved;
                if ($d[$col] !== null) {
                    $oldFiles[] = (string) $d[$col];
                }
                $d[$col] = $saved;
            }
        }

        try {
            CardDesign::save($eid, $d);
        } catch (\Throwable $ex) {
            error_log('[card] ' . $ex->getMessage());
            CardAssetService::deleteMany($newFiles);
            flash('error', 'Desain gagal disimpan. Coba lagi.');
            redirect($back);
        }

        \App\Services\CardLayoutService::saveFromPost($eid, (string) ($_POST['layout_json'] ?? ''));   // NESTA-FASE31
        CardAssetService::deleteMany($oldFiles);   // gambar lama dihapus hanya setelah data baru tersimpan
        AuditService::log('card_design_saved', 'election', (string) $eid, 'Menyimpan desain kartu login ' . $e['election_code']);
        flash('success', 'Desain kartu disimpan.');
        if ($uploadErrors) {
            flash('error', implode("\n", $uploadErrors));
        }
        redirect($back);
    }

    public function copy(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/card';
        $srcId = Input::str('source_id');
        $src   = ctype_digit($srcId) && (int) $srcId !== $eid ? CardDesign::forElection((int) $srcId) : null;
        if ($src === null || !$src['exists']) {
            flash('error', 'Pilih pemilihan sumber yang sudah punya desain.');
            redirect($back);
        }

        $cur = CardDesign::forElection($eid);
        $d = $src;
        $d['background_path'] = CardAssetService::copy($src['background_path']);
        $d['logo_path']       = CardAssetService::copy($src['logo_path']);
        $d['photo2_path']     = CardAssetService::copy($src['photo2_path']);
        $new = array_values(array_filter([$d['background_path'], $d['logo_path'], $d['photo2_path']], static fn($f) => $f !== null));

        try {
            CardDesign::save($eid, $d);
        } catch (\Throwable $ex) {
            error_log('[card] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Desain gagal disalin.');
            redirect($back);
        }

        CardAssetService::deleteMany(array_values(array_filter([$cur['background_path'], $cur['logo_path'], $cur['photo2_path']], static fn($f) => $f !== null)));
        \App\Services\CardLayoutService::copy((int) $srcId, $eid);   // NESTA-FASE31
        AuditService::log('card_design_copied', 'election', (string) $eid, 'Menyalin desain kartu ke ' . $e['election_code'] . ' dari pemilihan #' . (int) $srcId);
        flash('success', 'Desain disalin. Anda bisa mengubahnya lagi di bawah.');
        redirect($back);
    }

    public function reset(string $id): void
    {
        $e = $this->election($id);
        $files = CardDesign::delete((int) $e['id']);
        CardAssetService::deleteMany($files);
        AuditService::log('card_design_reset', 'election', (string) $e['id'], 'Mengembalikan desain kartu ke awal ' . $e['election_code']);
        flash('success', 'Desain dikembalikan ke tampilan awal.');
        redirect('/elections/' . (int) $e['id'] . '/card');
    }

    public function printSample(string $id): void
    {
        $e      = $this->election($id);
        $design = CardDesign::forElection((int) $e['id']);
        View::render('cards/print', [
            'title'     => 'Cetak Contoh Kartu',
            'e'         => $e,
            'design'    => $design,
            'cards'     => self::sampleCards(Election::displayName($e), $design['orientation'] === 'portrait' ? 9 : 10),
            'designCss' => url('/elections/' . (int) $e['id'] . '/card.css') . '?v=' . rawurlencode((string) $design['updated_at']),
        ], 'print');
    }

    /** Stylesheet warna desain. Semua nilai warna sudah divalidasi (#rrggbb) sebelum ditulis. */
    public function css(string $id): void
    {
        $e = $this->election($id);
        $d = CardDesign::forElection((int) $e['id']);
        $bg = (string) $d['bg_color'];
        $tx = (string) $d['text_color'];
        $ac = (string) $d['accent_color'];
        $r = hexdec(substr($bg, 1, 2));
        $g = hexdec(substr($bg, 3, 2));
        $b = hexdec(substr($bg, 5, 2));
        $alpha = round(((int) $d['overlay_pct']) / 100, 2);
        $c = '.vcard-e' . (int) $e['id'];

        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: private, no-cache');
        header('X-Content-Type-Options: nosniff');
        echo $c . ' { background-color: ' . $bg . '; color: ' . $tx . '; }' . "\n";
        echo $c . ' .vcard-overlay { background-color: rgba(' . $r . ', ' . $g . ', ' . $b . ', ' . $alpha . '); }' . "\n";
        echo $c . ' .vcard-head { border-bottom-color: ' . $ac . '; }' . "\n";
        echo $c . ' .vcard-qr { border-color: ' . $ac . '; }' . "\n";
        echo $c . ' .vcard-election { color: ' . $ac . '; }' . "\n";
        echo \App\Services\CardLayoutService::css((int) $e['id'], $c);   // NESTA-FASE31
        exit;
    }

    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    // ------------------------------------------------------------------

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function color(string $key, string $label, array &$errors): string
    {
        $v = strtolower(Input::str($key));
        if (!CardDesign::isHex($v)) {
            $errors[] = $label . ' tidak valid.';
            return (string) CardDesign::DEFAULTS[$key];
        }
        return $v;
    }

    private static function sampleCards(string $electionName, int $count): array
    {
        $qr  = CardDesign::placeholderQr();
        $out = [];
        for ($i = 0; $i < $count; $i++) {
            $s = self::SAMPLES[$i % count(self::SAMPLES)];
            $out[] = $s + ['election' => $electionName, 'qr_html' => $qr];
        }
        return $out;
    }
}