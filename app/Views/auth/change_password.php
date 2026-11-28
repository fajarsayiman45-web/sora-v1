<?php // NESTA-FASE02 ?>
<div class="row justify-content-center">
  <div class="col-lg-6">
    <div class="glass p-4">
      <h2 class="h4 mb-1">Ganti Password</h2>
      <?php if (!empty($mustChange)): ?>
        <div class="alert alert-warning mt-3" role="alert">
          Demi keamanan, Anda wajib mengganti password awal sebelum melanjutkan.
        </div>
      <?php else: ?>
        <p class="text-secondary">Gunakan password yang kuat dan belum pernah dipakai di tempat lain.</p>
      <?php endif; ?>

      <form method="post" action="<?= e(url('/password/change')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="current_password" class="form-label">Password saat ini</label>
          <input type="password" class="form-control" id="current_password" name="current_password" required autocomplete="current-password">
        </div>
        <div class="mb-2">
          <label for="new_password" class="form-label">Password baru</label>
          <div class="input-group">
            <input type="password" class="form-control" id="new_password" name="new_password" required autocomplete="new-password" data-strength-target="#strength-bar">
            <button class="btn btn-outline-light" type="button" data-toggle-password="#new_password">Lihat</button>
          </div>
          <div class="strength mt-2"><span id="strength-bar"></span></div>
          <div class="form-text">Minimal <?= (int) $minLength ?> karakter, kombinasi huruf dan angka.</div>
        </div>
        <div class="mb-4">
          <label for="confirm_password" class="form-label">Ulangi password baru</label>
          <input type="password" class="form-control" id="confirm_password" name="confirm_password" required autocomplete="new-password">
        </div>
        <button type="submit" class="btn btn-nesta w-100" data-loading-text="Menyimpan...">Simpan Password</button>
      </form>
    </div>
  </div>
</div>