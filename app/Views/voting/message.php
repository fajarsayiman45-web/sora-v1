<?php // NESTA-FASE11 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">
<section class="login-card glass qr-state">
  <div class="qr-icon <?= e($tone) ?>"><?= $icon ?></div>
  <h1 class="h4 mb-2"><?= e($heading) ?></h1>
  <p class="text-secondary mb-0"><?= e($text) ?></p>
  <a class="btn btn-nesta btn-lg w-100 mt-4" href="<?= e(url('/login')) ?>">Kembali ke Halaman Login</a>
  <p class="foot-note mt-3 mb-0"><?= e(\App\Services\BrandService::APP_NAME) ?></p>
</section>