<?php // NESTA-FASE07 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Pembukaan Hasil</h2>
  <p class="text-secondary mb-0">Hasil hanya dapat dibuka oleh Kepala Sekolah dengan PIN rahasia, setelah pemilihan ditutup oleh panitia.</p>
</div>

<?php if (!$hasPin): ?>
  <div class="alert alert-warning" role="alert">
    Anda belum membuat PIN rahasia. <a class="alert-link" href="<?= e(url('/pin')) ?>">Buat PIN sekarang</a>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Suara masuk</th><th>Dibuka</th><th></th></tr></thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan yang berlangsung, ditutup, atau dibuka hasilnya.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="small text-secondary"><?= $r['opened_at'] ? e(date('d/m/Y H:i', strtotime((string) $r['opened_at']))) : '-' ?></td>
          <td class="text-end">
            <?php if ($r['status'] === 'closed'): ?>
              <a class="btn btn-sm btn-nesta<?= $hasPin ? '' : ' disabled' ?>" href="<?= e(url('/ceremony/' . (int) $r['id'])) ?>">Buka Hasil</a>
            <?php elseif ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . (int) $r['id'])) ?>">Lihat Hasil</a>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/arena/' . (int) $r['id'])) ?>">Arena</a>
              <a class="btn btn-sm btn-outline-warning" href="<?= e(url('/ceremony/' . (int) $r['id'] . '/replay')) ?>">Ulangi</a>
            <?php else: ?>
              <span class="small text-secondary">Masih berlangsung. Minta panitia menutup pemilihan.</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>