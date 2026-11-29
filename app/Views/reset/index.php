<?php // NESTA-FASE19 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Reset Pemilihan (Uji Coba)</h2>
  <p class="text-secondary mb-0">
    Mengosongkan semua suara, mengembalikan hak pilih semua pemilih, dan menjadikan pemilihan Berlangsung lagi.
    QR Code yang sudah dicetak tetap bisa dipakai.
  </p>
</div>

<?php if (!$allowed): ?>
  <div class="alert alert-secondary" role="alert">Fitur reset sedang dimatikan (<code>ALLOW_RESET=false</code> di file <code>.env</code>).</div>
<?php else: ?>
  <div class="alert alert-warning" role="alert">
    <strong>Hati-hati:</strong> reset <u>menghapus permanen</u> suara dan catatan pembukaan hasil pemilihan itu.
    Gunakan hanya untuk uji coba, dan buat <a class="alert-link" href="<?= e(url('/backup')) ?>">cadangan</a> lebih dulu bila ragu.
    Untuk pemilihan sungguhan, isi <code>ALLOW_RESET=false</code> di file <code>.env</code>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th><th class="text-center">Baris suara</th><th>Reset</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $can = $allowed && \App\Services\ResetService::canReset($r); ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="text-center"><?= (int) $r['vote_rows'] ?></td>
          <td>
            <?php if ($can): ?>
              <form method="post" action="<?= e(url('/reset/' . (int) $r['id'])) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                    data-confirm="Reset pemilihan ini? Semua suara dihapus dan semua pemilih bisa memilih lagi.">
                <?= csrf_field() ?>
                <input type="password" class="form-control form-control-sm w-input-md" name="password" placeholder="Password Anda" autocomplete="current-password" required>
                <input type="text" class="form-control form-control-sm w-input-sm" name="confirm" placeholder="ketik RESET" autocomplete="off" required>
                <button type="submit" class="btn btn-sm btn-outline-danger">Reset</button>
              </form>
            <?php else: ?>
              <span class="small text-secondary"><?= $allowed ? 'Belum ada suara yang perlu direset' : 'Dimatikan' ?></span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>