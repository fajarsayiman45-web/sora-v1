<?php // NESTA-FASE02 ?>
<section class="login-card glass text-center">
  <div class="error-code"><?= (int) $code ?></div>
  <h1 class="h4 mb-2"><?= e($title) ?></h1>
  <p class="text-secondary"><?= e($message !== '' ? $message : 'Terjadi kesalahan.') ?></p>
  <a class="btn btn-nesta mt-2" href="<?= e(url('/')) ?>">Kembali ke beranda</a>
</section>