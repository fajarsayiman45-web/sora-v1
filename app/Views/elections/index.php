<?php // NESTA-FASE04 ?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilihan</h2>
    <p class="text-secondary mb-0">Satu aplikasi dapat menjalankan banyak pemilihan, termasuk yang waktunya berbeda.</p>
  </div>
  <?php if ((auth_user()['role'] ?? '') !== 'admin'): ?><a class="btn btn-nesta" href="<?= e(url('/elections/create')) ?>">+ Buat Pemilihan</a><?php endif; ?>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Kode</th><th>Nama</th><th>Kategori</th><th>Jadwal</th><th>Status</th><th class="text-center">Pilihan</th><th class="text-center">Pemilih</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="8" class="text-center text-secondary py-4">Belum ada pemilihan. Klik "Buat Pemilihan" untuk memulai.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <tr>
          <td><code><?= e($r['election_code']) ?></code></td>
          <td><?= e($r['election_name']) ?></td>
          <td><?= count(\App\Models\Category::forElection((int) $r['id'])) ?> kategori</td>
          <td class="small text-secondary">
            <?= e(date('d/m/Y H:i', strtotime($r['start_at']))) ?><br>s/d <?= e(date('d/m/Y H:i', strtotime($r['end_at']))) ?>
          </td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['option_count'] ?></td>
          <td class="text-center"><?= (int) $r['voter_count'] ?></td>
          <td class="text-end"><a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . (int) $r['id'])) ?>">Buka</a></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>