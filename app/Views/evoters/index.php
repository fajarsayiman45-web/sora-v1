<?php // NESTA-FASE05
$id   = (int) $e['id'];
$noQr = max(0, (int) $stats['active_total'] - (int) $stats['with_qr']);
$pageUrl = static function (int $n) use ($id, $q, $filter): string {
    $params = ['page' => $n];
    if ($q !== '')      { $params['q'] = $q; }
    if ($filter !== '') { $params['filter'] = $filter; }
    return url('/elections/' . $id . '/voters') . '?' . http_build_query($params);
};
$isLocal = (bool) preg_match('#^https?://(localhost|127\.|10\.|192\.168\.|[^/]*\.test)#i', $baseUrl);
$filters = ['' => 'Semua', 'noqr' => 'Belum punya QR', 'hasqr' => 'Sudah punya QR', 'voted' => 'Sudah memilih', 'notvoted' => 'Belum memilih'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e(\App\Models\Election::displayName($e)) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilih dan QR Code</h2>
    <p class="text-secondary mb-0">
      <?= e(\App\Models\Election::displayName($e)) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
    </p>
  </div>
  <?php if ($open): ?>
    <a class="btn btn-nesta" href="<?= e(url('/elections/' . $id . '/voters/add')) ?>">+ Tambah Pemilih</a>
  <?php endif; ?>
</div>

<?php if (!$open): ?>
  <div class="alert alert-secondary" role="alert">Pemilihan sudah ditutup. Daftar pemilih dan QR Code terkunci.</div>
<?php endif; ?>

<div class="row g-3 mb-3">
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['total'] ?></div><div class="stat-label">Terdaftar di pemilihan ini</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['active_total'] ?></div><div class="stat-label">Pemilih aktif</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['with_qr'] ?></div><div class="stat-label">Sudah punya QR (belum: <?= $noQr ?>)</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['voted'] ?></div><div class="stat-label">Sudah memilih</div></div></div>
</div>

<?php if ($open && (auth_user()['role'] ?? '') !== 'admin'): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Buat dan cetak QR Code</h3>
  <p class="text-secondary small">
    Setelah klik tombol, halaman cetak kartu tampil <strong>satu kali saja</strong>. QR tidak bisa ditampilkan lagi
    (demi keamanan, server hanya menyimpan kode acak yang sudah diacak). Jika kartu hilang, gunakan "Terbitkan ulang" pada pemilih itu.
    <?php if (!$design['exists']): ?>
      Desain kartu belum pernah disimpan, jadi kartu memakai desain awal.
      <a href="<?= e(url('/elections/' . $id . '/card')) ?>">Atur desain kartu</a> terlebih dahulu bila perlu.
    <?php else: ?>
      <a href="<?= e(url('/elections/' . $id . '/card')) ?>">Lihat / ubah desain kartu</a>.
    <?php endif; ?>
  </p>
  <form id="gen-form" method="post" action="<?= e(url('/elections/' . $id . '/qr/generate')) ?>"
        data-confirm="Terbitkan QR Code sekarang? Halaman cetak hanya tampil sekali. QR lama dari pemilih yang dipilih tidak berlaku lagi.">
    <?= csrf_field() ?>
    <input type="hidden" name="batch" value="<?= e($batch) ?>">
    <div class="row g-3 align-items-end">
      <div class="col-lg-6">
        <label for="base_url" class="form-label">Alamat website yang ditulis di QR</label>
        <input type="text" class="form-control base-url-input" id="base_url" name="base_url" maxlength="200" value="<?= e($baseUrl) ?>" required>
        <div class="form-text<?= $isLocal ? ' text-warning' : '' ?>">
          <?php if ($isLocal): ?>
            Alamat ini hanya bisa dibuka dari komputer/jaringan lokal. Untuk pemilihan sungguhan, isi dengan alamat website resmi sekolah (contoh: https://evoting.sekolah.sch.id).
          <?php else: ?>
            QR akan membuka: <?= e($baseUrl) ?>/v/(kode rahasia)
          <?php endif; ?>
        </div>
      </div>
      <div class="col-lg-4">
        <label for="scope" class="form-label">Yang dibuatkan QR</label>
        <select class="form-select" id="scope" name="scope">
          <option value="missing">Hanya yang belum punya QR (<?= $noQr ?> orang)</option>
          <option value="all">Semua yang belum memilih (terbitkan ulang)</option>
        </select>
      </div>
      <div class="col-lg-2">
        <button type="submit" class="btn btn-nesta w-100">Buat QR</button>
      </div>
    </div>
  </form>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/elections/' . $id . '/voters')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama, NISN/NIP, atau kelas">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="filter">
        <?php foreach ($filters as $k => $label): ?>
          <option value="<?= e($k) ?>"<?= $filter === $k ? ' selected' : '' ?>><?= e($label) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $filter !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> pemilih. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>NISN/NIP</th><th>Nama</th><th>Kelas</th><th>QR Code</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">
          Belum ada pemilih di pemilihan ini.<?= $open ? ' Klik "Tambah Pemilih".' : '' ?>
        </td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $evid = (int) $r['ev_id']; $voterId = (int) $r['voter_id']; $voted = (int) $r['has_voted'] === 1; $hasQr = $r['qr_at'] !== null; ?>
        <tr>
          <td><code><?= e($r['student_number'] ?? '-') ?></code></td>
          <td><?= e($r['full_name']) ?><?= (int) $r['is_active'] === 1 ? '' : ' <span class="badge text-bg-secondary">Nonaktif</span>' ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ($voted): ?><span class="badge text-bg-primary">Sudah memilih</span>
            <?php elseif ($hasQr): ?><span class="badge text-bg-success">QR aktif</span> <span class="small text-secondary"><?= e(date('d/m H:i', strtotime((string) $r['qr_at']))) ?></span>
            <?php else: ?><span class="badge text-bg-warning">Belum ada QR</span><?php endif; ?>
          </td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/voters/' . $voterId . '/edit')) ?>?return_to=<?= rawurlencode('/elections/' . $id . '/voters') ?>">Ubah</a>
            <?php if ($open && !$voted): ?>
              <?php if ((int) $r['is_active'] === 1): ?>
                <form method="post" action="<?= e(url('/elections/' . $id . '/qr/generate')) ?>" class="d-inline" data-copy-base
                      data-confirm="<?= $hasQr ? 'Terbitkan ulang QR untuk ' . e($r['full_name']) . '? QR lama tidak berlaku lagi.' : 'Buat QR untuk ' . e($r['full_name']) . '?' ?>">
                  <?= csrf_field() ?>
                  <input type="hidden" name="batch" value="<?= e($batch) ?>">
                  <input type="hidden" name="scope" value="one">
                  <input type="hidden" name="ev_id" value="<?= $evid ?>">
                  <input type="hidden" name="base_url" value="<?= e($baseUrl) ?>">
                  <button type="submit" class="btn btn-sm btn-outline-warning"><?= $hasQr ? 'Terbitkan ulang' : 'Buat QR' ?></button>
                </form>
              <?php endif; ?>
              <form method="post" action="<?= e(url('/elections/' . $id . '/voters/' . $evid . '/remove')) ?>" class="d-inline"
                    data-confirm="Keluarkan <?= e($r['full_name']) ?> dari pemilihan ini? QR miliknya ikut terhapus.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-danger">Keluarkan</button>
              </form>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<?php if ($pages > 1): ?>
  <nav class="d-flex justify-content-between align-items-center mt-3" aria-label="Halaman">
    <?php if ($page > 1): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page - 1)) ?>">&larr; Sebelumnya</a><?php else: ?><span></span><?php endif; ?>
    <?php if ($page < $pages): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page + 1)) ?>">Berikutnya &rarr;</a><?php else: ?><span></span><?php endif; ?>
  </nav>
<?php endif; ?>

<script src="<?= e(url('/assets/js/voters.js')) ?>"></script>