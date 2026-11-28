<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\ElectionService;
use App\Services\UploadService;

final class ElectionController
{
    public function index(): void
    {
        View::render('elections/index', [
            'title'     => 'Pemilihan',
            'elections' => Election::all(),
        ], 'main');
    }

    public function create(): void
    {
        View::render('elections/create', [
            'title'    => 'Buat Pemilihan',
            'settings' => Election::SETTING_DEFAULTS,
        ], 'main');
    }

    public function store(): void
    {
        $_SESSION['_old'] = self::oldInput();
        $errors = [];
        $name = Input::str('election_name');
        $type = Input::str('election_type');
        $desc = Input::str('description');
        $start = Election::parseInput(Input::str('start_at'));
        $end   = Election::parseInput(Input::str('end_at'));

        self::validateCommon($name, $desc, $errors);
        if (!isset(Election::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis pemilihan tidak valid.';
        }
        self::validateDates($start, $end, $errors);
        $settings = self::readSettings($errors);

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/create');
        }

        try {
            $id = Election::create([
                'name' => $name, 'type' => $type, 'description' => $desc !== '' ? $desc : null,
                'start' => $start->format('Y-m-d H:i:s'), 'end' => $end->format('Y-m-d H:i:s'),
            ], $settings, (int) auth_user()['id']);
        } catch (\Throwable $e) {
            error_log('[election] ' . $e->getMessage());
            flash('error', 'Pemilihan gagal disimpan. Coba lagi.');
            redirect('/elections/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('election_created', 'election', (string) $id, 'Membuat pemilihan ' . $name);
        flash('success', 'Pemilihan dibuat. Sekarang tambahkan kategori (misalnya Pratama dan Pratami), lalu calon di tiap kategori.');
        redirect('/elections/' . $id);
    }

    public function show(string $id): void
    {
        $row     = $this->find($id);
        $options = Candidate::options((int) $row['id']);
        View::render('elections/show', [
            'title'    => $row['election_name'],
            'e'        => $row,
            'options'  => $options,
            'categories' => \App\Models\Category::forElection((int) $row['id']),
            'ready'    => Election::readiness($row, $options),
            'settings' => Election::settings((int) $row['id']),
        ], 'main');
    }

    public function edit(string $id): void
    {
        $row = $this->find($id);
        if ($row['status'] === 'published') {
            flash('error', 'Pemilihan yang hasilnya sudah dibuka tidak dapat diubah.');
            redirect('/elections/' . (int) $row['id']);
        }
        View::render('elections/edit', [
            'title'    => 'Ubah Pemilihan',
            'e'        => $row,
            'lock'     => Election::locks($row),
            'settings' => Election::settings((int) $row['id']),
        ], 'main');
    }

    public function update(string $id): void
    {
        $row  = $this->find($id);
        $back = '/elections/' . (int) $row['id'] . '/edit';
        if ($row['status'] === 'published') {
            flash('error', 'Pemilihan yang hasilnya sudah dibuka tidak dapat diubah.');
            redirect('/elections/' . (int) $row['id']);
        }
        $lock = Election::locks($row);
        $_SESSION['_old'] = self::oldInput();

        $name = $lock['name'] ? (string) $row['election_name'] : Input::str('election_name');
        $desc = $lock['description'] ? (string) ($row['description'] ?? '') : Input::str('description');
        $type = $lock['type'] ? (string) $row['election_type'] : Input::str('election_type');
        $startStr = $lock['start'] ? date('Y-m-d\TH:i', strtotime((string) $row['start_at'])) : Input::str('start_at');
        $endStr   = $lock['end']   ? date('Y-m-d\TH:i', strtotime((string) $row['end_at']))   : Input::str('end_at');
        $start = Election::parseInput($startStr);
        $end   = Election::parseInput($endStr);

        $errors = [];
        self::validateCommon($name, $desc, $errors);
        if (!isset(Election::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis pemilihan tidak valid.';
        }
        self::validateDates($start, $end, $errors);
        if (!$lock['end'] && $row['status'] === 'active' && $end !== null && $end->getTimestamp() <= time()) {
            $errors[] = 'Waktu selesai pemilihan yang sedang berlangsung harus di masa depan.';
        }
        $settings = $lock['settings'] ? Election::settings((int) $row['id']) : self::readSettings($errors);

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            Election::update((int) $row['id'], [
                'name' => $name, 'type' => $type, 'description' => $desc !== '' ? $desc : null,
                'start' => $start->format('Y-m-d H:i:s'), 'end' => $end->format('Y-m-d H:i:s'),
            ], $settings);
        } catch (\Throwable $e) {
            error_log('[election] ' . $e->getMessage());
            flash('error', 'Perubahan gagal disimpan. Coba lagi.');
            redirect($back);
        }

        unset($_SESSION['_old']);
        AuditService::log('election_updated', 'election', (string) $row['id'], 'Mengubah pemilihan ' . $row['election_code']);
        flash('success', 'Perubahan pemilihan disimpan.');
        redirect('/elections/' . (int) $row['id']);
    }

    public function status(string $id): void
    {
        $row = $this->find($id);
        $err = ElectionService::transition($row, Input::str('to'));
        if ($err !== null) {
            flash('error', $err);
        } else {
            flash('success', 'Status pemilihan diperbarui.');
        }
        redirect('/elections/' . (int) $row['id']);
    }

    public function destroy(string $id): void
    {
        $row = $this->find($id);
        if ($row['status'] !== 'draft') {
            flash('error', 'Hanya pemilihan berstatus Draf yang boleh dihapus.');
            redirect('/elections/' . (int) $row['id']);
        }
        $photos = Candidate::photosOfElection((int) $row['id']);
        $cardFiles = \App\Models\CardDesign::files((int) $row['id']);
        if (!Election::deleteDraft((int) $row['id'])) {
            flash('error', 'Pemilihan tidak dapat dihapus.');
            redirect('/elections/' . (int) $row['id']);
        }
        foreach ($photos as $p) {
            UploadService::delete($p);
        }
        AuditService::log('election_deleted', 'election', (string) $row['id'], 'Menghapus pemilihan ' . $row['election_code'] . ' (' . $row['election_name'] . ')');
        \App\Services\CardAssetService::deleteMany($cardFiles);
        flash('success', 'Pemilihan dihapus.');
        redirect('/elections');
    }

    private function find(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function oldInput(): array
    {
        return [
            'election_name'     => Input::str('election_name'),
            'election_type'     => Input::str('election_type'),
            'description'       => Input::str('description'),
            'start_at'          => Input::str('start_at'),
            'end_at'            => Input::str('end_at'),
            'countdown_seconds' => Input::str('countdown_seconds'),
            'result_public'     => Input::flag('result_public') ? '1' : '',
            'enable_scan_sound' => Input::flag('enable_scan_sound') ? '1' : '',
            'enable_music'      => Input::flag('enable_music') ? '1' : '',
            'enable_effects'    => Input::flag('enable_effects') ? '1' : '',
            'show_winner_anim'  => Input::flag('show_winner_anim') ? '1' : '',
            'fullscreen_mode'   => Input::flag('fullscreen_mode') ? '1' : '',
        ];
    }

    private static function validateCommon(string $name, string $desc, array &$errors): void
    {
        $len = mb_strlen($name);
        if ($len < 3 || $len > 150) {
            $errors[] = 'Nama pemilihan 3-150 karakter.';
        }
        if (mb_strlen($desc) > 1000) {
            $errors[] = 'Deskripsi maksimal 1000 karakter.';
        }
    }

    private static function validateDates(?\DateTimeImmutable $start, ?\DateTimeImmutable $end, array &$errors): void
    {
        if ($start === null || $end === null) {
            $errors[] = 'Waktu mulai dan selesai wajib diisi dengan benar.';
            return;
        }
        if ($end <= $start) {
            $errors[] = 'Waktu selesai harus setelah waktu mulai.';
        }
    }

    private static function readSettings(array &$errors): array
    {
        $cd = Input::str('countdown_seconds');
        if ($cd === '' || !ctype_digit($cd) || (int) $cd < 3 || (int) $cd > 60) {
            $errors[] = 'Durasi countdown harus 3-60 detik.';
            $cd = '10';
        }
        return [
            'result_public'     => Input::flag('result_public') ? 1 : 0,
            'countdown_seconds' => (int) $cd,
            'enable_scan_sound' => Input::flag('enable_scan_sound') ? 1 : 0,
            'enable_music'      => Input::flag('enable_music') ? 1 : 0,
            'enable_effects'    => Input::flag('enable_effects') ? 1 : 0,
            'show_winner_anim'  => Input::flag('show_winner_anim') ? 1 : 0,
            'fullscreen_mode'   => Input::flag('fullscreen_mode') ? 1 : 0,
        ];
    }
}