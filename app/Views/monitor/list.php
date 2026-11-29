<?php // NESTA-FASE15
$id   = (int) $e['id'];
$base = '/elections/' . $id . '/participants';
$qs   = static function (array $p): string {
    $p = array_filter($p, static fn($v) => $v !== '');
    return $p ? '?' . http_build_query($p) : '';
};
$title2 = $f === 'voted' ? 'Pemilih yang Sudah Memilih' : 'Semua Pemilih Aktif';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3 d-flex flex-wrap gap-3 small">
  <a href="<?= e(url('/elections/' . $id . '/monitor')) ?>">&larr; Kembali ke Monitoring</a>
  <a href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
</div>

<div class="mb-3">
  <h2 class="h3 mb-1"><?= e($title2) ?></h2>
  <p class="text-secondary mb-0">
    <?= e(\App\Models\Election::displayName($e)) ?> &middot;
    <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
    &middot; <span class="small">Diperbarui otomatis tiap 30 detik</span>
  </p>
</div>

<div class="glass p-3 mb-3">
  <div class="pend-chips">
    <a class="pend-chip<?= $f === 'active' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => 'active'])) ?>">Pemilih aktif <strong><?= (int) $counts['active'] ?></strong></a>
    <a class="pend-chip<?= $f === 'voted' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => 'voted'])) ?>">Sudah memilih <strong><?= (int) $counts['voted'] ?></strong></a>
    <a class="pend-chip" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum memilih <strong><?= (int) $counts['pending'] ?></strong></a>
  </div>
</div>

<?php if ($names): ?>
<div class="glass p-3 mb-3">
  <div class="small text-secondary mb-2">Saring per kelas</div>
  <div class="pend-chips">
    <a class="pend-chip<?= $class === '' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => $f, 'q' => $q])) ?>">Semua kelas</a>
    <?php foreach ($names as $n): ?>
      <a class="pend-chip<?= $class === $n ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => $f, 'q' => $q, 'class' => $n])) ?>"><?= e($n) ?></a>
    <?php endforeach; ?>
  </div>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url($base)) ?>" class="row g-2 align-items-center">
    <input type="hidden" name="f" value="<?= e($f) ?>">
    <?php if ($class !== ''): ?><input type="hidden" name="class" value="<?= e($class) ?>"><?php endif; ?>
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NISN/NIP">
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url($base) . $qs(['f' => $f])) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3" data-autorefresh="30000">
  <div class="small text-secondary mb-2 px-1"><?= count($rows) ?> pemilih ditampilkan<?= $class !== '' ? ' (kelas ' . e($class) . ')' : '' ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th class="text-center">No.</th><th>NISN/NIP</th><th>Nama</th><th>Kelas</th><th>Status</th><th>QR Code</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Tidak ada data yang cocok.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $i => $r): ?>
        <tr>
          <td class="text-center text-secondary"><?= $i + 1 ?></td>
          <td><code><?= e($r['student_number'] ?? '-') ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ((int) $r['has_voted'] === 1): ?><span class="badge text-bg-primary">Sudah memilih</span>
            <?php elseif ((int) $r['is_active'] === 1): ?><span class="badge text-bg-warning">Belum memilih</span>
            <?php else: ?><span class="badge text-bg-secondary">Nonaktif</span><?php endif; ?>
          </td>
          <td>
            <?php if ((int) $r['has_qr'] === 1): ?><span class="badge text-bg-success">QR aktif</span>
            <?php else: ?><span class="badge text-bg-secondary">Belum ada QR</span><?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">Halaman ini hanya menunjukkan sudah atau belum memilih. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.</p>

<script src="<?= e(url('/assets/js/pending.js')) ?>?v=2"></script>