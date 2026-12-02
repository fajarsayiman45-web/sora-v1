<?php // NESTA-FASE09
$isAdmin = in_array($role, ['super_admin', 'admin'], true);
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Laporan</h2>
  <?php if ($role === 'super_admin'): // NESTA-FASE37 ?>
    <a class="btn btn-sm btn-outline-light my-2" href="<?= e(url('/minutes-setting')) ?>">Atur Berita Acara (kop, logo, penandatangan)</a>
  <?php endif; ?>
  <p class="text-secondary mb-0">
    Unduh laporan PDF atau Excel. Laporan tidak pernah memuat pilihan individu pemilih dan tidak memuat jam memilih.
    Laporan hasil hanya tersedia setelah hasil dibuka oleh Kepala Sekolah. Berita acara juga tersedia setelah hasil dibuka oleh Kepala Sekolah.
  </p>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr>
          <th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th>
          <?php if ($isAdmin): ?><th>Laporan partisipasi</th><?php endif; ?>
          <th>Laporan hasil</th>
          <th>Berita acara</th>
          <?php if ($isAdmin): ?><th>Daftar hadir</th><?php endif; ?>
          <th>Rekap</th>
        </tr>
      </thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="8" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <?php $id = (int) $r['id']; ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?> / <?= (int) $r['voter_count'] ?></td>
          <?php if ($isAdmin): ?>
            <td class="text-nowrap">
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.xlsx')) ?>">Excel</a>
            </td>
          <?php endif; ?>
          <td class="text-nowrap">
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.xlsx')) ?>">Excel</a>
            <?php else: ?>
              <span class="small text-secondary">Belum dibuka</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap">
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/minutes.pdf')) ?>">PDF</a>
            <?php else: ?>
              <span class="small text-secondary">Belum dibuka</span>
            <?php endif; ?>
          </td>
          <?php if ($isAdmin): // NESTA-FASE41 ?>
            <td class="text-nowrap"><a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/attendance')) ?>" target="_blank" rel="noopener">Cetak</a></td>
          <?php endif; ?>
          <td class="text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/recap')) ?>" target="_blank" rel="noopener">Lihat</a>
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/recap.pdf')) ?>">PDF</a>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">
  Nama sekolah, kota, Kepala Sekolah, Ketua Panitia, dan logo pada kop diatur Super Admin di menu Tampilan.
  
</p>