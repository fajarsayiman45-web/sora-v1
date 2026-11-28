<?php // NESTA-FASE08
$labels = ['ok' => '&#10003;', 'warn' => '!', 'bad' => '&#10007;'];
$group  = '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/system.css')) ?>">

<div class="mb-3">
  <h2 class="h3 mb-1">Sistem dan Kesiapan Online</h2>
  <p class="text-secondary mb-0">
    Periksa ini sebelum website dibuka untuk umum. Peringatan kuning wajar selama masih di komputer lokal (Laragon);
    semua harus hijau saat pemilihan sungguhan berjalan di server online.
  </p>
</div>

<div class="row g-3 mb-3">
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['ok'] ?></div><div class="stat-label">Baik</div></div></div>
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['warn'] ?></div><div class="stat-label">Perlu perhatian</div></div></div>
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['bad'] ?></div><div class="stat-label">Harus diperbaiki</div></div></div>
</div>

<div class="glass p-4 mb-3">
  <?php foreach ($check['items'] as $it): ?>
    <?php if ($it['group'] !== $group): ?>
      <?php if ($group !== ''): ?></ul><?php endif; ?>
      <?php $group = $it['group']; ?>
      <h3 class="h6 text-secondary text-uppercase mt-3 mb-2"><?= e($group) ?></h3>
      <ul class="checklist list-unstyled mb-0">
    <?php endif; ?>
    <li class="<?= e($it['status']) ?>">
      <span class="mark"><?= $labels[$it['status']] ?></span>
      <span><?= e($it['label']) ?><?= $it['detail'] !== '' ? ' <span class="text-secondary small">(' . e($it['detail']) . ')</span>' : '' ?></span>
    </li>
  <?php endforeach; ?>
  <?php if ($group !== ''): ?></ul><?php endif; ?>
</div>

<div class="glass p-4">
  <h3 class="h5 mb-1">Nama sekolah untuk kop laporan</h3>
  <p class="small text-secondary">Tampil di bagian atas laporan PDF. Boleh dikosongkan.</p>
  <form method="post" action="<?= e(url('/system/school')) ?>" class="row g-2" novalidate>
    <?= csrf_field() ?>
    <div class="col-md">
      <input type="text" class="form-control" name="school_name" maxlength="100" value="<?= e($school) ?>" placeholder="Contoh: SMA Negeri 1 Contoh">
    </div>
    <div class="col-md-auto"><button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan</button></div>
  </form>
</div>