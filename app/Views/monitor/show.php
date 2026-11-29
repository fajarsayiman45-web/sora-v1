<?php // NESTA-FASE15
$id   = (int) $e['id'];
$list = url('/elections/' . $id . '/participants');
$pend = url('/elections/' . $id . '/pending');
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/vote.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e(\App\Models\Election::displayName($e)) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Monitoring Partisipasi</h2>
    <p class="text-secondary mb-0">
      <?= e(\App\Models\Election::displayName($e)) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>" data-bind="status_label"><?= e($d['status_label']) ?></span>
      &middot; <span class="small">Diperbarui <span data-bind="updated"><?= e($d['updated']) ?></span> (otomatis tiap 10 detik)</span>
    </p>
  </div>
</div>

<div id="monitor" data-url="<?= e(url('/elections/' . $id . '/monitor.json')) ?>" data-list="<?= e($list) ?>">
  <div class="row g-3 mb-3">
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($list . '?f=active') ?>">
        <div class="stat-value" data-bind="active"><?= (int) $d['active'] ?></div>
        <div class="stat-label">Pemilih aktif</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($list . '?f=voted') ?>">
        <div class="stat-value" data-bind="voted"><?= (int) $d['voted'] ?></div>
        <div class="stat-label">Sudah memilih</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($pend) ?>">
        <div class="stat-value" data-bind="not_voted"><?= (int) $d['not_voted'] ?></div>
        <div class="stat-label">Belum memilih</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <div class="glass stat-tile h-100">
        <div class="stat-value"><span data-bind="pct"><?= e((string) $d['pct']) ?></span>%</div>
        <div class="stat-label">Partisipasi</div>
      </div>
    </div>
  </div>

  <div class="glass p-3 mb-3">
    <progress id="mon-bar" class="monitor-progress" max="100" value="<?= e((string) $d['pct']) ?>"></progress>
  </div>

  <div class="row g-3">
    <div class="col-lg-7">
      <div class="glass p-3 h-100">
        <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
          <h3 class="h5 mb-0">Per kelas <span class="small text-secondary">(klik nama kelas untuk melihat daftarnya)</span></h3>
          <a class="btn btn-sm btn-nesta" href="<?= e($pend) ?>">Daftar yang belum memilih (<span data-bind="not_voted"><?= (int) $d['not_voted'] ?></span>)</a>
        </div>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-0">
            <thead><tr><th>Kelas</th><th class="text-end">Memilih</th><th class="text-end">Total</th><th class="text-end">%</th></tr></thead>
            <tbody id="mon-classes">
            <?php if (!$d['classes']): ?>
              <tr><td colspan="4" class="text-center text-secondary py-3">Belum ada pemilih.</td></tr>
            <?php endif; ?>
            <?php foreach ($d['classes'] as $c): ?>
              <tr>
                <td><a class="mon-link" href="<?= e($list . '?f=active&class=' . rawurlencode((string) $c['name'])) ?>"><?= e($c['name']) ?></a></td>
                <td class="text-end"><?= (int) $c['voted'] ?></td><td class="text-end"><?= (int) $c['total'] ?></td><td class="text-end"><?= e((string) $c['pct']) ?></td>
              </tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    <div class="col-lg-5">
      <div class="glass p-3 h-100">
        <h3 class="h5 mb-1">Pemeriksaan konsistensi</h3>
        <p class="small text-secondary">Jumlah surat suara yang masuk di tiap kategori harus sama dengan jumlah pemilih yang sudah memilih.</p>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-2">
            <thead><tr><th>Kategori</th><th class="text-end">Suara masuk</th><th class="text-end">Cocok</th></tr></thead>
            <tbody id="mon-cats">
            <?php foreach ($d['categories'] as $c): ?>
              <tr><td><?= e($c['name']) ?></td><td class="text-end"><?= (int) $c['count'] ?></td><td class="text-end"><?= $c['ok'] ? '&#10003;' : '&#10007;' ?></td></tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
        <div id="mon-integrity" class="alert <?= $d['consistent'] ? 'alert-success' : 'alert-danger' ?> py-2 mb-0" role="status">
          <?= $d['consistent'] ? 'Konsisten: jumlah suara sesuai jumlah pemilih.' : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.' ?>
        </div>
      </div>
    </div>
  </div>

  <p class="small text-secondary mt-3 mb-0">Halaman ini tidak menampilkan pilihan siapa pun dan tidak menampilkan perolehan suara calon. Hasil hanya dibuka oleh Kepala Sekolah.</p>
</div>

<script src="<?= e(url('/assets/js/monitor.js')) ?>?v=2"></script>