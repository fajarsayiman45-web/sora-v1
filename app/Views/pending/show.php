<?php // NESTA-FASE12
$id   = (int) $e['id'];
$base = '/elections/' . $id . '/pending';
$qs   = static function (array $p): string {
    $p = array_filter($p, static fn($v) => $v !== '');
    return $p ? '?' . http_build_query($p) : '';
};
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3 d-flex flex-wrap gap-3 small">
  <a href="<?= e(url('/pending')) ?>">&larr; Semua pemilihan</a>
  <a href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
  <a href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
</div>

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilih yang Belum Memilih</h2>
    <p class="text-secondary mb-0">
      <?= e(\App\Models\Election::displayName($e)) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
      &middot; <span class="small">Tekan Muat ulang untuk memperbarui data</span>
    </p>
  </div>
  <div class="d-flex gap-2">
    <a class="btn btn-outline-light" href="<?= e(url($base) . $qs(['q' => $q, 'class' => $class])) ?>">Muat ulang</a>
    <a class="btn btn-nesta" href="<?= e(url($base . '.csv') . $qs(['q' => $q, 'class' => $class])) ?>">Unduh CSV</a>
  </div>
</div>

<div class="row g-3 mb-3">
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $s['active'] ?></div><div class="stat-label">Pemilih aktif</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $s['voted'] ?></div><div class="stat-label">Sudah memilih</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value pend-warn"><?= (int) $s['pending'] ?></div><div class="stat-label">Belum memilih</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= e((string) $s['pct']) ?>%</div><div class="stat-label">Partisipasi</div></div></div>
</div>

<div class="glass p-3 mb-3">
  <progress class="pend-bar pend-bar-lg" max="100" value="<?= e((string) $s['pct']) ?>"></progress>
</div>

<?php if ($classes): ?>
<div class="glass p-3 mb-3">
  <div class="small text-secondary mb-2">Belum memilih per kelas (klik untuk menyaring)</div>
  <div class="pend-chips">
    <a class="pend-chip<?= $class === '' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['q' => $q])) ?>">Semua <strong><?= (int) $s['pending'] ?></strong></a>
    <?php foreach ($classes as $c): ?>
      <a class="pend-chip<?= $class === $c['name'] ? ' active' : '' ?><?= (int) $c['pending'] === 0 ? ' done' : '' ?>"
         href="<?= e(url($base) . $qs(['q' => $q, 'class' => (string) $c['name']])) ?>"
         title="<?= (int) $c['voted'] ?> dari <?= (int) $c['total'] ?> sudah memilih">
        <?= e($c['name']) ?> <strong><?= (int) $c['pending'] ?></strong><span class="pend-chip-of">/<?= (int) $c['total'] ?></span>
      </a>
    <?php endforeach; ?>
  </div>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url($base)) ?>" class="row g-2 align-items-center">
    <?php if ($class !== ''): ?><input type="hidden" name="class" value="<?= e($class) ?>"><?php endif; ?>
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NISN/NIP">
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url($base)) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1">
    <?= count($rows) ?> pemilih ditampilkan<?= $class !== '' ? ' (kelas ' . e($class) . ')' : '' ?>.
  </div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th class="text-center">No.</th><th class="d-none d-md-table-cell">NISN/NIP</th><th>Nama</th><th>Kelas</th><th>QR</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center py-4">
          <?php if ((int) $s['pending'] === 0 && $q === '' && $class === ''): ?>
            <span class="text-success fw-semibold">Semua pemilih aktif sudah menggunakan hak pilih.</span>
          <?php else: ?>
            <span class="text-secondary">Tidak ada data yang cocok.</span>
          <?php endif; ?>
        </td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $i => $r): ?>
        <tr>
          <td class="text-center text-secondary"><?= $i + 1 ?></td>
          <td class="d-none d-md-table-cell"><code><?= e($r['student_number'] ?? '-') ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ($canIssueQr): ?>
              <?php $hasQr = (int) $r['has_qr'] === 1; ?>
              <form method="post" action="<?= e(url('/elections/' . $id . '/qr/generate')) ?>" class="m-0"
                    data-confirm="<?= e($hasQr
                        ? 'Terbitkan ulang QR untuk ' . $r['full_name'] . '? QR lama akan langsung tidak berlaku.'
                        : 'Buat QR untuk ' . $r['full_name'] . '?') ?>">
                <?= csrf_field() ?>
                <input type="hidden" name="batch" value="<?= e($batch) ?>">
                <input type="hidden" name="scope" value="one">
                <input type="hidden" name="ev_id" value="<?= (int) $r['ev_id'] ?>">
                <input type="hidden" name="base_url" value="<?= e($baseUrl) ?>">
                <button type="submit" class="btn btn-sm <?= $hasQr ? 'btn-outline-success' : 'btn-outline-warning' ?>"
                        aria-label="<?= e(($hasQr ? 'Terbitkan ulang QR untuk ' : 'Buat QR untuk ') . $r['full_name']) ?>">
                  <?= $hasQr ? 'QR aktif' : 'Buat QR' ?>
                </button>
              </form>
            <?php elseif ((int) $r['has_qr'] === 1): ?>
              <span class="badge text-bg-success">QR aktif</span>
            <?php else: ?>
              <span class="badge text-bg-warning">Belum ada QR</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">Daftar hanya memuat pemilih aktif yang belum memilih. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.</p>

<script src="<?= e(url('/assets/js/pending.js')) ?>?v=2"></script>