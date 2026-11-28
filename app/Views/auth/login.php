<?php // NESTA-FASE10
$flashError   = flash('error');
$flashSuccess = flash('success');
$b      = \App\Services\BrandService::all();
$school = trim((string) $b['school_name']);
$startAdmin = $flashError !== null || $flashSuccess !== null || old('username') !== '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/scan.css')) ?>">
<section class="login-card glass" id="login-card" data-base="<?= e(url('/')) ?>">
  <div class="brand text-center mb-4">
    <?= \App\Services\BrandService::identity('login') ?>
    <?php if ($school !== ''): ?><p class="brand-school"><?= e($school) ?></p><?php endif; ?>
    <p class="brand-sub">Silakan masuk untuk melanjutkan</p>
  </div>

  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert"><?= e($flashError) ?></div>
  <?php endif; ?>
  <?php if ($flashSuccess): ?>
    <div class="alert alert-success" role="alert"><?= e($flashSuccess) ?></div>
  <?php endif; ?>

  <div class="role-tabs" role="tablist">
    <button type="button" class="role-tab<?= $startAdmin ? '' : ' active' ?>" data-tab="voter" role="tab" aria-selected="<?= $startAdmin ? 'false' : 'true' ?>">Pemilih (Scan QR)</button>
    <button type="button" class="role-tab<?= $startAdmin ? ' active' : '' ?>" data-tab="admin" role="tab" aria-selected="<?= $startAdmin ? 'true' : 'false' ?>">Admin / Panitia</button>
  </div>

  <div data-tab-panel="voter"<?= $startAdmin ? ' hidden' : '' ?>>
    <p class="text-secondary small text-center">Arahkan kamera ke QR Code pada kartu pemilih Anda.</p>

    <div class="scan-box" id="scan-box" hidden>
      <video id="scan-video" class="scan-video" muted playsinline></video>
      <div class="scan-frame"></div>
    </div>
    <canvas id="scan-canvas" hidden></canvas>

    <div id="scan-msg" class="scan-msg" role="status"></div>

    <button type="button" id="scan-start" class="btn btn-nesta btn-lg w-100">Buka Kamera dan Scan QR</button>
    <button type="button" id="scan-stop" class="btn btn-outline-light w-100 mt-2" hidden>Tutup Kamera</button>

    <div class="scan-or"><span>atau</span></div>

    <input type="file" id="scan-file" class="visually-hidden" accept="image/*">
    <label for="scan-file" class="btn btn-outline-light w-100">Pilih / foto gambar QR</label>

    <div class="scan-or"><span>atau tempel kode</span></div>

    <div class="input-group">
      <input type="text" id="scan-code" class="form-control" placeholder="Tempel alamat atau kode dari kartu" autocomplete="off" autocapitalize="off" spellcheck="false" maxlength="300">
      <button type="button" id="scan-go" class="btn btn-nesta">Masuk</button>
    </div>
  </div>

  <div data-tab-panel="admin"<?= $startAdmin ? '' : ' hidden' ?>>
    <form method="post" action="<?= e(url('/login')) ?>" novalidate>
      <?= csrf_field() ?>
      <div class="mb-3">
        <label for="username" class="form-label">Username</label>
        <input type="text" class="form-control form-control-lg" id="username" name="username"
               value="<?= e(old('username')) ?>" maxlength="50" required autocomplete="username">
      </div>
      <div class="mb-4">
        <label for="password" class="form-label">Password</label>
        <div class="input-group input-group-lg">
          <input type="password" class="form-control" id="password" name="password"
                 maxlength="200" required autocomplete="current-password">
          <button class="btn btn-outline-light" type="button" data-toggle-password="#password">Lihat</button>
        </div>
      </div>
      <button type="submit" class="btn btn-nesta btn-lg w-100" data-loading-text="Memeriksa...">Masuk</button>
    </form>
  </div>
</section>
<script src="https://cdn.jsdelivr.net/npm/jsqr@1.4.0/dist/jsQR.js"></script>
<script src="<?= e(url('/assets/js/scan.js')) ?>"></script>