<?php // NESTA-FASE30
$idleMin = (int) round($idle / 60);
$stale   = static fn(array $r): bool => (int) $r['has_token'] === 1 && (int) $r['busy'] === 0;
$anyHeld = false;
foreach ($rows as $r) { if ((int) $r['has_token'] === 1) { $anyHeld = true; break; } }
?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Reset Login</h2>
    <p class="text-secondary mb-0">
      Satu akun Panitia atau Kepala Sekolah hanya bisa dipakai di satu perangkat. Jika seseorang lupa logout atau
      perangkatnya mati, tekan <strong>Reset Login</strong> agar akunnya bisa dipakai lagi. Perangkat lama otomatis keluar.
    </p>
  </div>
  <?php if ($enabled && $anyHeld): ?>
    <form method="post" action="<?= e(url('/login-reset-all')) ?>" class="m-0"
          data-confirm="Reset login SEMUA akun Panitia dan Kepala Sekolah? Semua perangkat yang sedang login akan keluar.">
      <?= csrf_field() ?>
      <button type="submit" class="btn btn-outline-warning">Reset semua</button>
    </form>
  <?php endif; ?>
</div>

<?php if (!$enabled): ?>
  <div class="alert alert-warning" role="alert">
    Aturan 1 akun 1 perangkat belum aktif karena kolom database belum ada.
    Jalankan ulang <code>setup-fase30-monitoring-panitia.ps1</code>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Nama</th><th>Username</th><th>Peran</th><th>Status login</th><th>Terakhir aktif</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Belum ada akun Panitia atau Kepala Sekolah.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e($r['full_name']) ?><?= (int) $r['is_active'] === 1 ? '' : ' <span class="badge text-bg-secondary">Nonaktif</span>' ?></td>
          <td><code><?= e($r['username']) ?></code></td>
          <td><?= e(\App\Services\AuthService::roleLabel($r['role_code'])) ?></td>
          <td>
            <?php if ((int) $r['busy'] === 1): ?>
              <span class="badge text-bg-warning">Sedang login</span>
            <?php elseif ($stale($r)): ?>
              <span class="badge text-bg-secondary">Sesi lama</span>
              <span class="small text-secondary">sudah lewat <?= $idleMin ?> menit, bisa login lagi</span>
            <?php else: ?>
              <span class="badge text-bg-success">Tidak login</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap small text-secondary"><?= e($r['session_seen_at'] ?? '-') ?></td>
          <td class="text-end">
            <?php if ($enabled && (int) $r['has_token'] === 1): ?>
              <form method="post" action="<?= e(url('/login-reset/' . (int) $r['id'])) ?>" class="d-inline"
                    data-confirm="Reset login <?= e($r['full_name']) ?>? Perangkat yang sedang memakai akun ini akan keluar.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-warning">Reset Login</button>
              </form>
            <?php else: ?>
              <span class="text-secondary">-</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">
  Catatan: login yang dibiarkan (tab ditutup tanpa logout) otomatis dianggap mati setelah <?= $idleMin ?> menit tanpa aktivitas.
  Akun Super Admin tidak dibatasi satu perangkat.
</p>