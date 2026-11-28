<?php // NESTA-FASE04
$mode = 'create'; $lock = []; $e = [];
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections')) ?>">&larr; Kembali ke daftar pemilihan</a></div>
    <h2 class="h3 mb-1">Buat Pemilihan</h2>
    <p class="text-secondary">Pemilihan baru berstatus Draf. Setelah ini Anda menambahkan calon di surat suara.</p>
    <?php require base_path('app/Views/elections/_form.php'); ?>
  </div>
</div>