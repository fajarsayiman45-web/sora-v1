<?php // NESTA-FASE05
$pageUrl = static function (int $n) use ($q, $class, $status): string {
    $params = ['page' => $n];
    if ($q !== '')      { $params['q'] = $q; }
    if ($class !== '')  { $params['class'] = $class; }
    if ($status !== '') { $params['status'] = $status; }
    return url('/voters') . '?' . http_build_query($params);
};
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Data Pemilih</h2>
    <p class="text-secondary mb-0">
      Daftar siswa yang dapat menjadi pemilih. Satu data pemilih bisa dipakai di banyak pemilihan.
      Total <?= (int) $summary['total'] ?> siswa, <?= (int) $summary['active_total'] ?> aktif.
    </p>
  </div>
  <div class="d-flex flex-wrap gap-2">
    <a class="btn btn-outline-light" href="<?= e(url('/voters/import')) ?>">Impor CSV</a>
    <a class="btn btn-nesta" href="<?= e(url('/voters/create')) ?>">+ Tambah Pemilih</a>
  </div>
</div>

<?php if ((auth_user()['role'] ?? '') === 'super_admin' && (int) $summary['total'] > 0): ?>
<div class="alert alert-danger mb-3">
  <h3 class="h6 mb-1">Hapus semua pemilih</h3>
  <p class="small mb-2">Menghapus data pemilih, seluruh pendaftaran pemilihan, QR, dan catatan partisipasi. Data suara dan hasil pemilihan tetap tersimpan. Tindakan ini tidak dapat dibatalkan.</p>
  <form method="post" action="<?= e(url('/voters/delete-all')) ?>" class="row g-2 align-items-end"
        data-confirm="Hapus seluruh data pemilih, pendaftaran, QR, dan catatan partisipasi dari semua pemilihan? Data suara dan hasil tetap tersimpan.">
    <?= csrf_field() ?>
    <div class="col-md">
      <label for="delete_all_confirmation" class="form-label small mb-1">Ketik <code>HAPUS SEMUA PEMILIH</code> untuk melanjutkan</label>
      <input type="text" class="form-control" id="delete_all_confirmation" name="confirmation" autocomplete="off" required>
    </div>
    <div class="col-md-auto">
      <button type="submit" class="btn btn-danger">Hapus Semua Pemilih</button>
    </div>
  </form>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/voters')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NISN/NIP">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="class">
        <option value="">Semua kelas</option>
        <?php foreach ($classes as $c): ?>
          <option value="<?= e($c) ?>"<?= $class === $c ? ' selected' : '' ?>><?= e($c) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-2">
      <select class="form-select" name="status">
        <option value="">Semua status</option>
        <option value="active"<?= $status === 'active' ? ' selected' : '' ?>>Aktif</option>
        <option value="inactive"<?= $status === 'inactive' ? ' selected' : '' ?>>Nonaktif</option>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== '' || $status !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/voters')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> pemilih ditemukan. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>NISN/NIP</th><th>Nama</th><th>Kelas</th><th>Status</th><th class="text-center">Pemilihan</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Belum ada data pemilih. Klik "Tambah Pemilih" atau "Impor CSV".</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $vid = (int) $r['id']; ?>
        <tr>
          <td><code><?= e($r['student_number'] ?? '-') ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ((int) $r['is_active'] === 1): ?><span class="badge text-bg-success">Aktif</span>
            <?php else: ?><span class="badge text-bg-secondary">Nonaktif</span><?php endif; ?>
          </td>
          <td class="text-center"><?= (int) $r['election_count'] ?></td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/voters/' . $vid . '/edit')) ?>">Ubah</a>
            <form method="post" action="<?= e(url('/voters/' . $vid . '/toggle')) ?>" class="d-inline"
                  data-confirm="<?= (int) $r['is_active'] === 1 ? 'Nonaktifkan pemilih ini? Ia tidak akan bisa memilih.' : 'Aktifkan pemilih ini?' ?>">
              <?= csrf_field() ?>
              <button type="submit" class="btn btn-sm <?= (int) $r['is_active'] === 1 ? 'btn-outline-warning' : 'btn-outline-success' ?>">
                <?= (int) $r['is_active'] === 1 ? 'Nonaktifkan' : 'Aktifkan' ?>
              </button>
            </form>
            <?php if ((int) $r['election_count'] === 0): ?>
              <form method="post" action="<?= e(url('/voters/' . $vid . '/delete')) ?>" class="d-inline"
                    data-confirm="Hapus pemilih ini? Tindakan ini tidak dapat dibatalkan.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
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