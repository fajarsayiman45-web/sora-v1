<?php // NESTA-FASE03 ?>
<div class="row justify-content-center">
  <div class="col-lg-6">
    <div class="glass p-4">
      <h2 class="h4 mb-1">PIN Rahasia</h2>
      <p class="text-secondary">
        PIN dipakai untuk mengotorisasi pembukaan hasil pemilihan.
        Status: <strong><?= $hasPin ? 'sudah diatur' : 'belum diatur' ?></strong>.
        Hanya Anda yang mengetahui PIN ini. Super Admin dan panitia tidak dapat melihatnya.
      </p>

      <form method="post" action="<?= e(url('/pin')) ?>" novalidate autocomplete="off">
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="password" class="form-label">Password akun Anda</label>
          <input type="password" class="form-control" id="password" name="password" required autocomplete="current-password">
          <div class="form-text">Dibutuhkan untuk memastikan ini benar-benar Anda.</div>
        </div>
        <div class="mb-3">
          <label for="pin" class="form-label"><?= $hasPin ? 'PIN baru' : 'PIN' ?> (6 angka)</label>
          <div class="input-group">
            <input type="password" class="form-control" id="pin" name="pin" inputmode="numeric"
                   pattern="[0-9]*" maxlength="6" required autocomplete="off">
            <button class="btn btn-outline-light" type="button" data-toggle-password="#pin">Lihat</button>
          </div>
        </div>
        <div class="mb-4">
          <label for="pin_confirm" class="form-label">Ulangi PIN</label>
          <input type="password" class="form-control" id="pin_confirm" name="pin_confirm" inputmode="numeric"
                 pattern="[0-9]*" maxlength="6" required autocomplete="off">
        </div>
        <button type="submit" class="btn btn-nesta w-100" data-loading-text="Menyimpan...">Simpan PIN</button>
      </form>
    </div>
  </div>
</div>