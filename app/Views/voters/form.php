<?php // NESTA-FASE05
$isEdit = $row !== null;
$hasOld = !empty($_SESSION['_old']);
$nisVal   = $hasOld ? old('student_number') : (string) ($row['student_number'] ?? '');
$nameVal  = $hasOld ? old('full_name')      : (string) ($row['full_name'] ?? '');
$classVal = $hasOld ? old('class_name')     : (string) ($row['class_name'] ?? '');
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/voters')) ?>">&larr; Kembali ke data pemilih</a></div>
    <div class="glass p-4">
      <h2 class="h4 mb-3"><?= $isEdit ? 'Ubah Pemilih' : 'Tambah Pemilih' ?></h2>
      <form method="post" action="<?= e(url($action)) ?>" novalidate>
        <?= csrf_field() ?>
        <input type="hidden" name="return_to" value="<?= e($returnTo) ?>">
        <div class="mb-3">
          <label for="student_number" class="form-label">NISN/NIP <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="student_number" name="student_number" maxlength="30"
                 value="<?= e($nisVal) ?>" autofocus autocomplete="off">
          <div class="form-text">Isi jika tersedia. Jika diisi, gunakan 3-30 karakter: huruf, angka, titik, strip, atau garis miring; nilainya harus unik.</div>
        </div>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120" value="<?= e($nameVal) ?>" required>
        </div>
        <div class="mb-4">
          <label for="class_name" class="form-label">Kelas <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control w-input-md" id="class_name" name="class_name" maxlength="30"
                 value="<?= e($classVal) ?>" list="class-list" autocomplete="off">
          <datalist id="class-list">
            <?php foreach ($classes as $c): ?><option value="<?= e($c) ?>"><?php endforeach; ?>
          </datalist>
          <div class="form-text">Tulis kelas dengan format yang sama untuk semua siswa (contoh: X IPA 1) agar fitur "tambah per kelas" bekerja.</div>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan</button>
          <a class="btn btn-outline-light" href="<?= e(url($returnTo)) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>