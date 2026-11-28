<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Category;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\UploadService;

final class CategoryController
{
    public function create(string $id): void
    {
        $e = $this->draftElection($id);
        View::render('categories/form', [
            'title'  => 'Tambah Kategori',
            'e'      => $e,
            'cat'    => null,
            'action' => '/elections/' . (int) $e['id'] . '/categories',
        ], 'main');
    }

    public function store(string $id): void
    {
        $e    = $this->draftElection($id);
        $eid  = (int) $e['id'];
        $name = Input::str('category_name');
        $type = Input::str('category_type');
        $_SESSION['_old'] = ['category_name' => $name, 'category_type' => $type];

        $errors = self::validate($eid, $name, $type, null);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/' . $eid . '/categories/create');
        }

        try {
            $cid = Category::create($eid, $name, $type);
        } catch (\Throwable $ex) {
            error_log('[category] ' . $ex->getMessage());
            flash('error', 'Kategori gagal disimpan. Coba lagi.');
            redirect('/elections/' . $eid . '/categories/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('category_created', 'category', (string) $cid, 'Menambah kategori ' . $name . ' di ' . $e['election_code']);
        flash('success', 'Kategori "' . $name . '" ditambahkan. Sekarang tambahkan calon di kategori ini.');
        redirect('/elections/' . $eid);
    }

    public function edit(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        View::render('categories/form', [
            'title'  => 'Ubah Kategori',
            'e'      => $e,
            'cat'    => $cat,
            'action' => '/elections/' . (int) $e['id'] . '/categories/' . (int) $cat['id'] . '/update',
        ], 'main');
    }

    public function update(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $eid  = (int) $e['id'];
        $name = Input::str('category_name');
        // Jenis hanya boleh diubah selama kategori belum punya calon.
        $type = (int) $cat['option_count'] > 0 ? (string) $cat['category_type'] : Input::str('category_type');
        $_SESSION['_old'] = ['category_name' => $name, 'category_type' => $type];

        $errors = self::validate($eid, $name, $type, (int) $cat['id']);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/' . $eid . '/categories/' . (int) $cat['id'] . '/edit');
        }

        Category::update((int) $cat['id'], $name, $type);
        unset($_SESSION['_old']);
        AuditService::log('category_updated', 'category', (string) $cat['id'], 'Mengubah kategori ' . $name . ' di ' . $e['election_code']);
        flash('success', 'Kategori diperbarui.');
        redirect('/elections/' . $eid);
    }

    public function destroy(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $photos = Category::delete((int) $e['id'], (int) $cat['id']);
        foreach ($photos as $p) {
            UploadService::delete((string) $p);
        }
        AuditService::log('category_deleted', 'category', (string) $cat['id'], 'Menghapus kategori ' . $cat['category_name'] . ' di ' . $e['election_code']);
        flash('success', 'Kategori "' . $cat['category_name'] . '" dihapus beserta calonnya.');
        redirect('/elections/' . (int) $e['id']);
    }

    // ------------------------------------------------------------------

    /** Kategori hanya boleh diubah saat pemilihan masih Draf. */
    private function draftElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if ($e['status'] !== 'draft') {
            flash('error', 'Kategori hanya dapat diubah saat pemilihan berstatus Draf. Kembalikan ke Draf lebih dulu bila perlu.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    /** @return array{0:array,1:array} */
    private function context(string $id, string $cid): array
    {
        $e   = $this->draftElection($id);
        $cat = ctype_digit($cid) ? Category::find((int) $e['id'], (int) $cid) : null;
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return [$e, $cat];
    }

    private static function validate(int $electionId, string $name, string $type, ?int $exceptId): array
    {
        $errors = [];
        $len = mb_strlen($name);
        if ($len < 2 || $len > 80) {
            $errors[] = 'Nama kategori 2-80 karakter.';
        }
        if (!isset(Category::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis calon tidak valid.';
        }
        if (!$errors && Category::nameTaken($electionId, $name, $exceptId)) {
            $errors[] = 'Nama kategori sudah dipakai di pemilihan ini.';
        }
        return $errors;
    }
}