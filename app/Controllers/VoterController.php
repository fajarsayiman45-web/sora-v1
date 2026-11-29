<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Voter;
use App\Services\AuditService;

final class VoterController
{
    private const MAX_IMPORT_ROWS  = 2000;
    private const MAX_IMPORT_BYTES = 1048576;   // 1 MB

    public function index(): void
    {
        $q      = self::get('q', 100);
        $class  = self::get('class', 30);
        $status = self::get('status', 10);
        if (!in_array($status, ['active', 'inactive'], true)) {
            $status = '';
        }

        $total = Voter::count($q, $class, $status);
        $pages = max(1, (int) ceil($total / Voter::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        View::render('voters/index', [
            'title'   => 'Data Pemilih',
            'rows'    => Voter::search($q, $class, $status, Voter::PER_PAGE, ($page - 1) * Voter::PER_PAGE),
            'classes' => Voter::classes(),
            'summary' => Voter::summary(),
            'q'       => $q,
            'class'   => $class,
            'status'  => $status,
            'total'   => $total,
            'page'    => $page,
            'pages'   => $pages,
        ], 'main');
    }

    public function create(): void
    {
        View::render('voters/form', [
            'title'   => 'Tambah Pemilih',
            'row'     => null,
            'classes' => Voter::classes(),
            'action'  => '/voters',
            'returnTo' => '/voters',
        ], 'main');
    }

    public function store(): void
    {
        $errors = [];
        [$nis, $name, $class] = self::readForm($errors);
        if (!$errors && $nis !== null && Voter::numberExists($nis, null)) {
            $errors[] = 'NISN/NIP ' . $nis . ' sudah terdaftar.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/voters/create');
        }

        try {
            $id = Voter::create($nis, $name, $class);
        } catch (\Throwable $e) {
            error_log('[voter] ' . $e->getMessage());
            flash('error', 'Data pemilih gagal disimpan. NISN/NIP mungkin sudah dipakai.');
            redirect('/voters/create');
        }

        unset($_SESSION['_old']);
        AuditService::log(
            'voter_created',
            'voter',
            (string) $id,
            'Menambah pemilih' . ($nis !== null ? ' dengan NISN/NIP ' . $nis : ' tanpa NISN/NIP')
        );
        flash('success', 'Pemilih ' . $name . ' ditambahkan.');
        redirect('/voters');
    }

    public function edit(string $id): void
    {
        $row = $this->find($id);
        $returnTo = self::returnTo(self::get('return_to', 100));
        View::render('voters/form', [
            'title'   => 'Ubah Pemilih',
            'row'     => $row,
            'classes' => Voter::classes(),
            'action'  => '/voters/' . (int) $row['id'] . '/update',
            'returnTo' => $returnTo,
        ], 'main');
    }

    public function update(string $id): void
    {
        $row    = $this->find($id);
        $returnTo = self::returnTo(Input::str('return_to'));
        $errors = [];
        [$nis, $name, $class] = self::readForm($errors);
        if (!$errors && $nis !== null && Voter::numberExists($nis, (int) $row['id'])) {
            $errors[] = 'NISN/NIP ' . $nis . ' sudah dipakai pemilih lain.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect(self::editPath((int) $row['id'], $returnTo));
        }

        try {
            Voter::update((int) $row['id'], $nis, $name, $class);
        } catch (\Throwable $e) {
            error_log('[voter] ' . $e->getMessage());
            flash('error', 'Perubahan gagal disimpan.');
            redirect(self::editPath((int) $row['id'], $returnTo));
        }

        unset($_SESSION['_old']);
        AuditService::log(
            'voter_updated',
            'voter',
            (string) $row['id'],
            'Mengubah pemilih' . ($nis !== null ? ' dengan NISN/NIP ' . $nis : ' tanpa NISN/NIP')
        );
        flash('success', 'Data pemilih disimpan.');
        redirect($returnTo);
    }

    public function toggle(string $id): void
    {
        $row    = $this->find($id);
        $enable = (int) $row['is_active'] !== 1;
        Voter::setActive((int) $row['id'], $enable);
        AuditService::log(
            $enable ? 'voter_activated' : 'voter_deactivated',
            'voter',
            (string) $row['id'],
            ($enable ? 'Mengaktifkan' : 'Menonaktifkan') . ' pemilih'
                . (!empty($row['student_number']) ? ' dengan NISN/NIP ' . $row['student_number'] : ' tanpa NISN/NIP')
        );
        flash('success', $row['full_name'] . ($enable ? ' diaktifkan.' : ' dinonaktifkan. Pemilih ini tidak dapat memilih.'));
        redirect('/voters');
    }

    public function destroy(string $id): void
    {
        $row = $this->find($id);
        if (!Voter::delete((int) $row['id'])) {
            flash('error', 'Pemilih sudah terdaftar di sebuah pemilihan sehingga tidak boleh dihapus. Nonaktifkan saja.');
            redirect('/voters');
        }
        AuditService::log(
            'voter_deleted',
            'voter',
            (string) $row['id'],
            'Menghapus pemilih' . (!empty($row['student_number']) ? ' dengan NISN/NIP ' . $row['student_number'] : ' tanpa NISN/NIP')
        );
        flash('success', 'Pemilih ' . $row['full_name'] . ' dihapus.');
        redirect('/voters');
    }

    public function deleteAll(): void
    {
        if (Input::str('confirmation') !== 'HAPUS SEMUA PEMILIH') {
            flash('error', 'Konfirmasi tidak sesuai. Tidak ada data yang dihapus.');
            redirect('/voters');
        }

        try {
            $counts = Voter::deleteAll();
        } catch (\Throwable $e) {
            error_log('[voter-delete-all] ' . $e->getMessage());
            flash('error', 'Semua pemilih gagal dihapus. Transaksi dibatalkan dan data tetap utuh.');
            redirect('/voters');
        }

        AuditService::log(
            'voters_deleted_all',
            'voter',
            null,
            'Menghapus semua pemilih: ' . $counts['voters'] . ' pemilih, ' . $counts['registrations'] . ' pendaftaran, '
                . $counts['qr_tokens'] . ' QR, ' . $counts['participation'] . ' catatan partisipasi'
        );
        flash(
            'success',
            'Semua pemilih dihapus (' . $counts['voters'] . ' pemilih). Data suara dan hasil pemilihan tetap tersimpan.'
        );
        redirect('/voters');
    }

    // ------------------------------------------------------------------
    //  Impor dan template CSV
    // ------------------------------------------------------------------

    public function importForm(): void
    {
        View::render('voters/import', ['title' => 'Impor Pemilih'], 'main');
    }

    public function template(): void
    {
        session_write_close();
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="template-pemilih.csv"');
        echo "\xEF\xBB\xBF" . "NISN/NIP;nama;kelas\r\n2025-0001;Contoh Siswa Satu;X IPA 1\r\n2025-0002;Contoh Siswa Dua;X IPS 2\r\n";
        exit;
    }

    public function import(): void
    {
        $back = '/voters/import';
        $f = $_FILES['csv'] ?? null;
        if (!is_array($f) || !isset($f['error']) || is_array($f['error']) || (int) $f['error'] === UPLOAD_ERR_NO_FILE) {
            flash('error', 'Pilih berkas CSV terlebih dahulu.');
            redirect($back);
        }
        if ((int) $f['error'] !== UPLOAD_ERR_OK) {
            flash('error', 'Berkas gagal diunggah (kode ' . (int) $f['error'] . '). Periksa batas upload_max_filesize di php.ini.');
            redirect($back);
        }
        $size = (int) ($f['size'] ?? 0);
        if ($size < 1 || $size > self::MAX_IMPORT_BYTES) {
            flash('error', 'Ukuran berkas harus antara 1 byte dan 1 MB.');
            redirect($back);
        }
        $ext = strtolower(pathinfo((string) ($f['name'] ?? ''), PATHINFO_EXTENSION));
        if (!in_array($ext, ['csv', 'txt'], true)) {
            flash('error', 'Berkas harus berekstensi .csv. Di Excel pilih "Save As" lalu jenis "CSV (Comma delimited)".');
            redirect($back);
        }
        if (!is_uploaded_file((string) $f['tmp_name'])) {
            flash('error', 'Berkas unggahan tidak valid.');
            redirect($back);
        }

        $parsed = self::parseCsv((string) $f['tmp_name']);
        if ($parsed['error'] !== null) {
            flash('error', $parsed['error']);
            redirect($back);
        }

        $added = 0;
        $updated = 0;
        $same = 0;
        $bad = [];
        $seen = [];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            foreach ($parsed['rows'] as $r) {
                $nis = (string) $r['nis'];
                $name = (string) $r['name'];
                $class = (string) $r['class'];
                $problem = null;
                if (!self::validNis($nis)) {
                    $problem = 'NISN/NIP tidak valid (3-30 karakter: huruf, angka, titik, strip, garis miring)';
                } elseif (mb_strlen($name) < 3 || mb_strlen($name) > 120) {
                    $problem = 'nama harus 3-120 karakter';
                } elseif (mb_strlen($class) > 30) {
                    $problem = 'kelas maksimal 30 karakter';
                } elseif (isset($seen[strtolower($nis)])) {
                    $problem = 'NISN/NIP ' . $nis . ' muncul dua kali di berkas';
                }
                if ($problem !== null) {
                    $bad[] = 'Baris ' . (int) $r['line'] . ': ' . $problem . '.';
                    continue;
                }
                $seen[strtolower($nis)] = true;
                $res = Voter::upsert($nis, $name, $class !== '' ? $class : null);
                if ($res === 'added') {
                    $added++;
                } elseif ($res === 'updated') {
                    $updated++;
                } else {
                    $same++;
                }
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            error_log('[voter-import] ' . $e->getMessage());
            flash('error', 'Impor gagal dan dibatalkan seluruhnya. Tidak ada data yang berubah.');
            redirect($back);
        }

        AuditService::log('voters_imported', 'voter', null, "Impor CSV: {$added} baru, {$updated} diperbarui, {$same} tidak berubah, " . count($bad) . ' dilewati');
        flash('success', "Impor selesai: {$added} pemilih baru, {$updated} diperbarui, {$same} tidak berubah, " . count($bad) . ' baris dilewati.');
        if ($bad) {
            $shown = array_slice($bad, 0, 10);
            if (count($bad) > 10) {
                $shown[] = '... dan ' . (count($bad) - 10) . ' baris lainnya.';
            }
            flash('error', implode("\n", $shown));
        }
        redirect('/voters');
    }

    // ------------------------------------------------------------------

    private function find(string $id): array
    {
        $row = ctype_digit($id) ? Voter::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilih tidak ditemukan.');
        }
        return $row;
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    private static function returnTo(string $path): string
    {
        return preg_match('#^/elections/[1-9][0-9]*/voters$#D', $path) ? $path : '/voters';
    }

    private static function editPath(int $id, string $returnTo): string
    {
        $path = '/voters/' . $id . '/edit';
        return $returnTo === '/voters' ? $path : $path . '?return_to=' . rawurlencode($returnTo);
    }

    private static function validNis(string $nis): bool
    {
        return (bool) preg_match('#^[A-Za-z0-9._/-]{3,30}$#', $nis);
    }

    /** @return array{0:?string,1:string,2:?string} */
    private static function readForm(array &$errors): array
    {
        $nis   = Input::str('student_number');
        $name  = (string) preg_replace('/\s+/u', ' ', Input::str('full_name'));
        $class = (string) preg_replace('/\s+/u', ' ', Input::str('class_name'));
        $_SESSION['_old'] = ['student_number' => $nis, 'full_name' => $name, 'class_name' => $class];

        if ($nis !== '' && !self::validNis($nis)) {
            $errors[] = 'NISN/NIP harus 3-30 karakter: huruf, angka, titik, strip, atau garis miring.';
        }
        $len = mb_strlen($name);
        if ($len < 3 || $len > 120) {
            $errors[] = 'Nama lengkap 3-120 karakter.';
        }
        if (mb_strlen($class) > 30) {
            $errors[] = 'Kelas maksimal 30 karakter.';
        }
        return [$nis !== '' ? $nis : null, $name, $class !== '' ? $class : null];
    }

    /** @return array{rows:array<int,array<string,mixed>>,error:?string} */
    private static function parseCsv(string $path): array
    {
        $raw = @file_get_contents($path);
        if ($raw === false || trim($raw) === '') {
            return ['rows' => [], 'error' => 'Berkas kosong atau tidak bisa dibaca.'];
        }
        if (str_starts_with($raw, "\xEF\xBB\xBF")) {
            $raw = substr($raw, 3);
        }
        if (!mb_check_encoding($raw, 'UTF-8')) {
            $raw = mb_convert_encoding($raw, 'UTF-8', 'Windows-1252');
        }

        $lines = preg_split('/\r\n|\r|\n/', $raw) ?: [];
        $delim = null;
        $first = true;
        $rows  = [];
        foreach ($lines as $i => $line) {
            if (trim($line) === '') {
                continue;
            }
            if ($delim === null) {
                $delim = substr_count($line, ';') > substr_count($line, ',') ? ';' : ',';
                if (substr_count($line, "\t") > substr_count($line, $delim)) {
                    $delim = "\t";
                }
            }
            $cols = array_map(static fn($c) => trim((string) $c), str_getcsv($line, $delim, '"', ''));
            if ($first) {
                $first = false;
                if (preg_match('/nama|name/i', $cols[1] ?? '')) {
                    continue;   // baris judul kolom dilewati
                }
            }
            $rows[] = [
                'line'  => $i + 1,
                'nis'   => $cols[0] ?? '',
                'name'  => (string) preg_replace('/\s+/u', ' ', $cols[1] ?? ''),
                'class' => (string) preg_replace('/\s+/u', ' ', $cols[2] ?? ''),
            ];
            if (count($rows) > self::MAX_IMPORT_ROWS) {
                return ['rows' => [], 'error' => 'Maksimal ' . self::MAX_IMPORT_ROWS . ' baris per impor. Pecah berkas menjadi beberapa bagian.'];
            }
        }
        if (!$rows) {
            return ['rows' => [], 'error' => 'Tidak ada baris data di berkas.'];
        }
        return ['rows' => $rows, 'error' => null];
    }
}