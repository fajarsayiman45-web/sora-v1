<?php // NESTA-FASE32 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Banner Pemilihan</h2>
  <p class="text-secondary mb-0">
    Unggah banner paslon dan gambar surat suara untuk tampilan bergerak di Dashboard Pemilihan (Kepala Sekolah).
    Pilih pemilihan untuk mengelola banner-nya.
  </p>
</div>
<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Jumlah gambar</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?><tr><td colspan="4" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr><?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['bn'] ?></td>
          <td class="text-end"><a class="btn btn-sm btn-nesta" href="<?= e(url('/banners/' . (int) $r['id'])) ?>">Kelola Banner</a></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>