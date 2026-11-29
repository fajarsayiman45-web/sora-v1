<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Category;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\UploadService;

final class CandidateController
{
    public function create(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        View::render('candidates/form', [
            'title'     => 'Tambah Pilihan',
            'e'         => $e,
            'cat'       => $cat,
            'option'    => null,
            'positions' => Candidate::positionsFor((string) $cat['category_type']),
            'nextNo'    => Candidate::nextNumber((int) $cat['id']),
            'action'    => '/elections/' . (int) $e['id'] . '/categories/' . (int) $cat['id'] . '/options',
        ], 'main');
    }

    public function store(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $eid   = (int) $e['id'];
        $catId = (int) $cat['id'];
        $back  = '/elections/' . $eid . '/categories/' . $catId . '/options/create';
        $positions = Candidate::positionsFor((string) $cat['category_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $this->readNumber($catId, null, $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, [], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            $oid = Candidate::createOption($eid, $catId, $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Pilihan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        unset($_SESSION['_old']);
        AuditService::log('option_created', 'ballot_option', (string) $oid, 'Menambah pilihan no. ' . $number . ' (' . $cat['category_name'] . ') di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' ditambahkan di kategori ' . $cat['category_name'] . '.');
        redirect('/elections/' . $eid);
    }

    public function edit(string $id, string $oid): void
    {
        $e   = $this->editableElection($id);
        $o   = $this->option($e, $oid);
        $cat = $this->categoryOf($e, $o);
        View::render('candidates/form', [
            'title'     => 'Ubah Pilihan',
            'e'         => $e,
            'cat'       => $cat,
            'option'    => $o,
            'positions' => Candidate::positionsFor((string) $cat['category_type']),
            'nextNo'    => (int) $o['ballot_number'],
            'action'    => '/elections/' . (int) $e['id'] . '/options/' . (int) $o['id'] . '/update',
        ], 'main');
    }

    public function update(string $id, string $oid): void
    {
        $e    = $this->editableElection($id);
        $o    = $this->option($e, $oid);
        $cat  = $this->categoryOf($e, $o);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/options/' . (int) $o['id'] . '/edit';
        $positions = Candidate::positionsFor((string) $cat['category_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $e['status'] === 'active'
            ? (int) $o['ballot_number']
            : $this->readNumber((int) $cat['id'], (int) $o['id'], $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, $o['members'], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            Candidate::updateOption((int) $o['id'], $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Perubahan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        self::dropFiles($oldFiles);   // foto lama dihapus hanya setelah data baru tersimpan
        unset($_SESSION['_old']);
        AuditService::log('option_updated', 'ballot_option', (string) $o['id'], 'Mengubah pilihan no. ' . $number . ' (' . $cat['category_name'] . ') di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' diperbarui.');
        redirect('/elections/' . $eid);
    }

    public function destroy(string $id, string $oid): void
    {
        $e = $this->draftElection($id);
        $o = $this->option($e, $oid);
        $photos = Candidate::deleteOption((int) $e['id'], (int) $o['id']);
        self::dropFiles($photos);
        AuditService::log('option_deleted', 'ballot_option', (string) $o['id'], 'Menghapus pilihan no. ' . $o['ballot_number'] . ' di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $o['ballot_number'] . ' dihapus.');
        redirect('/elections/' . (int) $e['id']);
    }

    // ------------------------------------------------------------------

    /** Calon hanya boleh diubah saat pemilihan masih Draf. */
    private function draftElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if ($e['status'] !== 'draft') {
            flash('error', 'Calon hanya dapat diubah saat pemilihan berstatus Draf. Kembalikan ke Draf lebih dulu bila perlu.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    private function editableElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if (!in_array((string) $e['status'], ['draft', 'active'], true)) {
            flash('error', 'Data calon hanya dapat diubah saat pemilihan berstatus Draf atau Berlangsung.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    /** @return array{0:array,1:array} pemilihan dan kategorinya */
    private function context(string $id, string $cid): array
    {
        $e   = $this->draftElection($id);
        $cat = ctype_digit($cid) ? Category::find((int) $e['id'], (int) $cid) : null;
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return [$e, $cat];
    }

    private function option(array $e, string $oid): array
    {
        $o = ctype_digit($oid) ? Candidate::findOption((int) $e['id'], (int) $oid) : null;
        if (!$o) {
            abort(404, 'Pilihan tidak ditemukan.');
        }
        return $o;
    }

    private function categoryOf(array $e, array $o): array
    {
        $cat = Category::find((int) $e['id'], (int) $o['category_id']);
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return $cat;
    }

    /** Nomor urut hanya perlu unik di dalam satu kategori. */
    private function readNumber(int $categoryId, ?int $exceptId, array &$errors): int
    {
        $raw = Input::str('ballot_number');
        if ($raw === '' || !ctype_digit($raw) || (int) $raw < 1 || (int) $raw > 99) {
            $errors[] = 'Nomor urut harus angka 1-99.';
            return 0;
        }
        $n = (int) $raw;
        if (Candidate::numberTaken($categoryId, $n, $exceptId)) {
            $errors[] = 'Nomor urut ' . $n . ' sudah dipakai pilihan lain di kategori ini.';
        }
        return $n;
    }

    /** @return array{0:?string,1:?string} */
    private function readText(array &$errors): array
    {
        $vision  = Input::str('vision');
        $mission = Input::str('mission');
        if (mb_strlen($vision) > 2000 || mb_strlen($mission) > 2000) {
            $errors[] = 'Visi dan misi masing-masing maksimal 2000 karakter.';
        }
        return [$vision !== '' ? $vision : null, $mission !== '' ? $mission : null];
    }

    /**
     * @param string[] $positions
     * @param array<string,array> $existing anggota yang sudah tersimpan (kunci = posisi)
     * @param string[] $newFiles foto baru yang tersimpan (dihapus bila ada kegagalan)
     * @param string[] $oldFiles foto lama yang digantikan (dihapus setelah berhasil)
     */
    private function readMembers(array $positions, array $existing, array &$errors, array &$newFiles, array &$oldFiles): array
    {
        $members = [];
        foreach ($positions as $pos) {
            $label = Candidate::positionLabel($pos);
            $name  = Input::nested('m_name', $pos);
            $class = Input::nested('m_class', $pos);
            $bio   = Input::nested('m_bio', $pos);

            $len = mb_strlen($name);
            if ($len < 3 || $len > 120) {
                $errors[] = 'Nama ' . $label . ' 3-120 karakter.';
            }
            if (mb_strlen($class) > 30) {
                $errors[] = 'Kelas ' . $label . ' maksimal 30 karakter.';
            }
            if (mb_strlen($bio) > 1000) {
                $errors[] = 'Biografi ' . $label . ' maksimal 1000 karakter.';
            }

            $photo = isset($existing[$pos]['photo']) ? (string) $existing[$pos]['photo'] : null;
            if ($photo !== null && Input::nestedFlag('m_remove', $pos)) {
                $oldFiles[] = $photo;
                $photo = null;
            }

            $upErr = null;
            $saved = UploadService::savePhoto(Input::file('m_photo', $pos), $upErr);
            if ($upErr !== null) {
                $errors[] = 'Foto ' . $label . ': ' . $upErr;
            } elseif ($saved !== null) {
                $newFiles[] = $saved;
                if ($photo !== null) {
                    $oldFiles[] = $photo;
                }
                $photo = $saved;
            }

            $members[$pos] = [
                'full_name'  => $name,
                'class_name' => $class !== '' ? $class : null,
                'biography'  => $bio !== '' ? $bio : null,
                'photo'      => $photo,
            ];
        }
        return $members;
    }

    private static function oldInput(array $positions): array
    {
        $old = [
            'ballot_number' => Input::str('ballot_number'),
            'vision'        => Input::str('vision'),
            'mission'       => Input::str('mission'),
        ];
        foreach ($positions as $pos) {
            $old['name_' . $pos]  = Input::nested('m_name', $pos);
            $old['class_' . $pos] = Input::nested('m_class', $pos);
            $old['bio_' . $pos]   = Input::nested('m_bio', $pos);
        }
        return $old;
    }

    private static function dropFiles(array $files): void
    {
        foreach ($files as $f) {
            UploadService::delete((string) $f);
        }
    }
}