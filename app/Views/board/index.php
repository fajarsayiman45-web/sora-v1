<?php // NESTA-FASE12 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3">
  <div class="d-flex flex-wrap justify-content-between align-items-center gap-2">
    <div>
      <h2 class="h3 mb-1">Dashboard Pemilihan</h2>
      <p class="text-secondary mb-0">
        Tampilan layar penuh untuk proyektor atau layar besar: jadwal, partisipasi langsung, dan seluruh calon.
        Perolehan suara tidak ditampilkan di sini dan tetap terkunci sampai Anda membukanya dengan PIN.
      </p>
    </div>
  </div>
</div>

<?php if (!$rows): ?>
  <div class="glass p-4 text-center text-secondary">Belum ada pemilihan yang dijadwalkan atau berlangsung.</div>
<?php endif; ?>

<div class="row g-3">
  <?php foreach ($rows as $r): ?>
    <div class="col-md-6 col-lg-4">
      <div class="glass p-4 h-100 d-flex flex-column">
        <div class="d-flex justify-content-between align-items-start gap-2 mb-1">
          <h3 class="h5 mb-0"><?= e($r['name']) ?></h3>
          <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
        </div>
        <div class="small text-secondary mb-3"><code><?= e($r['code']) ?></code> &middot; <?= (int) $r['categories'] ?> kategori</div>
        <progress class="pend-bar" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
        <div class="small text-secondary mt-1 mb-3"><?= (int) $r['voted'] ?> dari <?= (int) $r['active'] ?> pemilih sudah memilih (<?= e((string) $r['pct']) ?>%)</div>
        <a class="btn btn-nesta w-100 mt-auto" href="<?= e(url('/board/' . (int) $r['id'])) ?>">Buka Layar Penuh</a>
      </div>
    </div>
  <?php endforeach; ?>
</div>