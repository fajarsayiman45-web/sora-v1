<?php // NESTA-FASE03 ?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="glass p-4">
      <h2 class="h4 mb-1">Tambah Akun</h2>
      <p class="text-secondary">Password sementara dibuat otomatis dan ditampilkan sekali setelah akun disimpan.</p>

      <form method="post" action="<?= e(url('/users')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120"
                 value="<?= e(old('full_name')) ?>" required autofocus>
        </div>
        <div class="mb-3">
          <label for="username" class="form-label">Username</label>
          <input type="text" class="form-control" id="username" name="username" maxlength="30"
                 value="<?= e(old('username')) ?>" required autocomplete="off">
          <div class="form-text">4-30 karakter: huruf kecil, angka, titik, garis bawah, atau strip.</div>
        </div>
        <div class="mb-3">
          <label for="email" class="form-label">Email <span class="text-secondary">(boleh kosong)</span></label>
          <input type="email" class="form-control" id="email" name="email" maxlength="120"
                 value="<?= e(old('email')) ?>" autocomplete="off">
        </div>
        <div class="mb-4">
          <label for="role" class="form-label">Peran</label>
          <select class="form-select" id="role" name="role" required>
            <option value="">Pilih peran...</option>
            <?php foreach ($roles as $code => $label): ?>
              <option value="<?= e($code) ?>"<?= old('role') === $code ? ' selected' : '' ?>><?= e($label) ?></option>
            <?php endforeach; ?>
          </select>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Akun</button>
          <a class="btn btn-outline-light" href="<?= e(url('/users')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>