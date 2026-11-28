<?php // NESTA-FASE03
$pageUrl = static function (int $n) use ($q): string {
    $params = ['page' => $n];
    if ($q !== '') { $params['q'] = $q; }
    return url('/audit') . '?' . http_build_query($params);
};
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Riwayat Aktivitas</h2>
  <p class="text-secondary mb-0">Setiap login, kegagalan, dan perubahan akun tercatat di sini. Catatan tidak dapat diubah dari aplikasi.</p>
</div>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/audit')) ?>" class="row g-2 align-items-center">
    <div class="col-sm">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100"
             placeholder="Cari username, aktivitas, keterangan, atau IP">
    </div>
    <div class="col-sm-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/audit')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> catatan ditemukan. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>Waktu</th><th>Pengguna</th><th>Aktivitas</th><th>Keterangan</th><th>IP</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Tidak ada catatan.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td class="text-nowrap"><?= e($r['created_at']) ?></td>
          <td><?= e($r['username'] ?? '-') ?></td>
          <td><span class="badge <?= e(\App\Models\AuditLog::badgeClass($r['action'])) ?>"><?= e($r['action']) ?></span></td>
          <td class="text-secondary"><?= e($r['description'] ?? '') ?></td>
          <td class="text-nowrap small text-secondary"><?= e($r['ip_address'] ?? '') ?></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<?php if ($pages > 1): ?>
  <nav class="d-flex justify-content-between align-items-center mt-3" aria-label="Halaman">
    <?php if ($page > 1): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page - 1)) ?>">&larr; Sebelumnya</a>
    <?php else: ?><span></span><?php endif; ?>
    <?php if ($page < $pages): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page + 1)) ?>">Berikutnya &rarr;</a>
    <?php else: ?><span></span><?php endif; ?>
  </nav>
<?php endif; ?>