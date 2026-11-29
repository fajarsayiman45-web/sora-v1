<?php // NESTA-FASE04B
$isEdit = $cat !== null;
$hasOld = !empty($_SESSION['_old']);
$nameVal    = $hasOld ? old('category_name') : (string) ($cat['category_name'] ?? '');
$typeVal    = $hasOld ? old('category_type') : (string) ($cat['category_type'] ?? 'individual');
$typeLocked = $isEdit && (int) $cat['option_count'] > 0;
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke <?= e(\App\Models\Election::displayName($e)) ?></a></div>
    <h2 class="h3 mb-1"><?= $isEdit ? 'Ubah Kategori' : 'Tambah Kategori' ?></h2>
    <p class="text-secondary">
      Kategori adalah "bagian" dari satu pemilihan, misalnya <strong>Pratama</strong> dan <strong>Pratami</strong>.
      Pemilih memilih satu calon di setiap kategori.
    </p>

    <form method="post" action="<?= e(url($action)) ?>" novalidate>
      <?= csrf_field() ?>
      <div class="glass p-4 mb-3">
        <div class="mb-3">
          <label for="category_name" class="form-label">Nama kategori</label>
          <input type="text" class="form-control" id="category_name" name="category_name" maxlength="80"
                 value="<?= e($nameVal) ?>" required autofocus>
          <div class="form-text">Contoh: Ketua Dewan Penegak Pratama</div>
        </div>
        <div>
          <label for="category_type" class="form-label">Jenis calon</label>
          <select class="form-select" id="category_type" name="category_type"<?= $typeLocked ? ' disabled' : '' ?>>
            <?php foreach (\App\Models\Category::TYPE_LABELS as $code => $label): ?>
              <option value="<?= e($code) ?>"<?= $typeVal === $code ? ' selected' : '' ?>><?= e($label) ?></option>
            <?php endforeach; ?>
          </select>
          <?php if ($typeLocked): ?>
            <div class="form-text">Jenis tidak bisa diubah karena kategori ini sudah punya calon.</div>
          <?php endif; ?>
        </div>
      </div>
      <div class="d-flex gap-2">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Kategori</button>
        <a class="btn btn-outline-light" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">Batal</a>
      </div>
    </form>
  </div>
</div>