<?php // NESTA-FASE12 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3">
  <h2 class="h3 mb-1">Belum Memilih</h2>
  <p class="text-secondary mb-0">
    Pantau berapa pemilih aktif yang belum menggunakan hak pilih pada setiap pemilihan.
    Halaman ini hanya menunjukkan sudah atau belum memilih, tidak pernah menunjukkan pilihan siapa pun.
  </p>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Pemilihan</th><th>Status</th><th class="text-center">Pemilih aktif</th><th class="text-center">Sudah</th><th class="text-center">Belum</th><th class="pend-col-bar">Partisipasi</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="7" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e($r['name']) ?><div class="small text-secondary"><code><?= e($r['code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['active'] ?></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="text-center"><span class="pend-num<?= (int) $r['pending'] === 0 ? ' zero' : '' ?>"><?= (int) $r['pending'] ?></span></td>
          <td class="pend-col-bar">
            <progress class="pend-bar" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <span class="small text-secondary"><?= e((string) $r['pct']) ?>%</span>
          </td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . (int) $r['id'] . '/pending')) ?>">Lihat daftar</a>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>