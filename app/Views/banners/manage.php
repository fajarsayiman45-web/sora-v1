<?php // NESTA-FASE32
$id = (int) $e['id'];
$kinds = \App\Services\BannerService::KINDS;
?>
<div class="mb-3"><a class="small" href="<?= e(url('/banners')) ?>">&larr; Kembali ke daftar pemilihan</a></div>
<h2 class="h3 mb-1">Banner: <?= e(\App\Models\Election::displayName($e)) ?></h2>
<p class="text-secondary">
  Gambar tampil bergerak ke samping di Dashboard Pemilihan, berurutan seperti daftar di bawah (setelah papan judul pemilihan).
  Ukuran ideal banner lebar sekitar 1600 x 800 piksel. JPG, PNG, atau WEBP, maksimal 3 MB per gambar.
  Jika belum ada gambar, dashboard menampilkan kartu calon otomatis.
</p>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Tambah gambar</h3>
  <form method="post" action="<?= e(url('/banners/' . $id)) ?>" enctype="multipart/form-data" novalidate>
    <?= csrf_field() ?>
    <div class="row g-3 align-items-end">
      <div class="col-md-3">
        <label for="kind" class="form-label">Jenis</label>
        <select class="form-select" id="kind" name="kind">
          <?php foreach ($kinds as $k => $l): ?><option value="<?= e($k) ?>"><?= e($l) ?></option><?php endforeach; ?>
        </select>
      </div>
      <div class="col-md-4">
        <label for="caption" class="form-label">Keterangan <span class="text-secondary">(boleh kosong)</span></label>
        <input type="text" class="form-control" id="caption" name="caption" maxlength="80" placeholder="Contoh: Calon Pratama Putri">
      </div>
      <div class="col-md-5">
        <label for="banner" class="form-label">Pilih gambar (boleh banyak sekaligus)</label>
        <input type="file" class="form-control" id="banner" name="banner[]" multiple accept="image/jpeg,image/png,image/webp">
      </div>
    </div>
    <div class="form-text mt-2">Jika muncul "Sesi formulir berakhir", unggah 2 sampai 3 gambar saja per kali (batas total unggah PHP).</div>
    <button type="submit" class="btn btn-nesta mt-3" data-loading-text="Mengunggah...">Unggah</button>
  </form>
</div>

<div class="glass p-3">
  <h3 class="h5 mb-3">Daftar gambar (<?= count($items) ?>)</h3>
  <?php if (!$items): ?><p class="text-secondary mb-0">Belum ada gambar.</p><?php endif; ?>
  <div class="bn-grid">
    <?php foreach ($items as $i => $it): ?>
      <div class="bn-item">
        <img class="bn-thumb" src="<?= e(\App\Services\BannerService::url($it['file'])) ?>" alt="">
        <div class="bn-meta">
          <span class="badge <?= $it['kind'] === 'ballot' ? 'text-bg-info' : 'text-bg-warning' ?>"><?= e($kinds[$it['kind']]) ?></span>
          <span class="small text-secondary">#<?= $i + 1 ?></span>
        </div>
        <?php if ($it['caption'] !== ''): ?><div class="small"><?= e($it['caption']) ?></div><?php endif; ?>
        <div class="bn-btns">
          <form method="post" action="<?= e(url('/banners/' . $id . '/move')) ?>" class="d-inline">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>"><input type="hidden" name="dir" value="up">
            <button type="submit" class="btn btn-sm btn-outline-light" title="Geser maju"<?= $i === 0 ? ' disabled' : '' ?>>&larr;</button>
          </form>
          <form method="post" action="<?= e(url('/banners/' . $id . '/move')) ?>" class="d-inline">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>"><input type="hidden" name="dir" value="down">
            <button type="submit" class="btn btn-sm btn-outline-light" title="Geser mundur"<?= $i === count($items) - 1 ? ' disabled' : '' ?>>&rarr;</button>
          </form>
          <form method="post" action="<?= e(url('/banners/' . $id . '/remove')) ?>" class="d-inline" data-confirm="Hapus gambar ini?">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>">
            <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
          </form>
        </div>
      </div>
    <?php endforeach; ?>
  </div>
</div>