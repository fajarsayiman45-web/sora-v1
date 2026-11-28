<?php // NESTA-FASE04
$mode = 'edit';
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke pemilihan</a></div>
    <h2 class="h3 mb-1">Ubah Pemilihan</h2>
    <p class="text-secondary">
      Status: <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>.
      Isian yang tidak bisa diubah pada status ini tampil abu-abu.
    </p>
    <?php require base_path('app/Views/elections/_form.php'); ?>
  </div>
</div>