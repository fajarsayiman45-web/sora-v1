<?php // NESTA-FASE32 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Arena Perhitungan</h2>
  <p class="text-secondary mb-0">
    Klasemen dinamis, notifikasi perubahan peringkat, suspense countdown, dan grand reveal.
    Angka selalu dari database; admin tidak dapat mengubah jumlah suara atau urutan hasil.
  </p>
</div>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Pengaturan tampilan</h3>
  <form method="post" action="<?= e(url('/arena-pengaturan')) ?>" novalidate>
    <?= csrf_field() ?>
    <div class="row g-3">
      <div class="col-md-4">
        <label class="form-label" for="speed">Kecepatan animasi</label>
        <select class="form-select" id="speed" name="speed">
          <?php foreach (\App\Services\ArenaService::SPEEDS as $k => $l): ?>
            <option value="<?= e($k) ?>"<?= $s['speed'] === $k ? ' selected' : '' ?>><?= e($l) ?></option>
          <?php endforeach; ?>
        </select>
      </div>
      <div class="col-md-4">
        <label class="form-label" for="countdown">Durasi countdown pengumuman (detik)</label>
        <input type="number" class="form-control" id="countdown" name="countdown" min="3" max="60" value="<?= (int) $s['countdown'] ?>">
      </div>
      <div class="col-md-4 pt-md-4">
        <div class="form-check form-switch mb-2">
          <input class="form-check-input" type="checkbox" role="switch" id="music" name="music" value="1"<?= $s['music'] ? ' checked' : '' ?>>
          <label class="form-check-label" for="music">Musik suspense dan lagu pemenang</label>
        </div>
        <div class="form-check form-switch">
          <input class="form-check-input" type="checkbox" role="switch" id="reveal" name="reveal" value="1"<?= $s['reveal'] ? ' checked' : '' ?>>
          <label class="form-check-label" for="reveal">Suspense dan Grand Reveal</label>
        </div>
      </div>
    </div>
    <button type="submit" class="btn btn-nesta mt-3" data-loading-text="Menyimpan...">Simpan Pengaturan</button>
  </form>
  <p class="small text-secondary mt-3 mb-0">Publikasi hasil (publik atau khusus panitia) diatur per pemilihan di halaman Ubah Pemilihan.</p>
</div>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Simulasi (data acak)</h3>
  <p class="small text-secondary">Untuk latihan dan melihat tampilan. Tidak memakai suara asli dan diberi label SIMULASI.</p>
  <form method="get" action="<?= e(url('/arena-demo')) ?>" class="row g-2 align-items-end">
    <div class="col-auto">
      <label class="form-label small" for="n">Jumlah kandidat</label>
      <select class="form-select" id="n" name="n"><?php for ($i = 2; $i <= 12; $i++): ?><option value="<?= $i ?>"<?= $i === 8 ? ' selected' : '' ?>><?= $i ?></option><?php endfor; ?></select>
    </div>
    <div class="col-auto">
      <label class="form-label small" for="c">Jumlah kategori</label>
      <select class="form-select" id="c" name="c"><?php for ($i = 1; $i <= 3; $i++): ?><option value="<?= $i ?>"><?= $i ?></option><?php endfor; ?></select>
    </div>
    <div class="col-auto"><button type="submit" class="btn btn-nesta">Buka Simulasi</button></div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <h3 class="h5 px-2 pt-2">Pemilihan</h3>
  <div class="alert alert-warning mx-2" role="alert">
    <strong>Live counting menampilkan hasil sementara sebelum pembukaan resmi.</strong> Bawaannya MATI. Bila dinyalakan, hanya Super Admin
    dan Kepala Sekolah yang bisa melihat, dan setiap pembukaan tercatat di Audit. Untuk pemilihan sungguhan sebaiknya jangan dinyalakan.
  </div>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th>Arena</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="3" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $id = (int) $r['id']; $on = !empty($live[$id]); ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td>
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/arena/' . $id)) ?>">Buka Arena (hasil resmi)</a>
            <?php elseif ($r['status'] === 'active'): ?>
              <form method="post" action="<?= e(url('/arena-live/' . $id)) ?>" class="d-flex flex-wrap gap-2 align-items-center">
                <?= csrf_field() ?>
                <?php if ($on): ?>
                  <a class="btn btn-sm btn-nesta" href="<?= e(url('/arena/' . $id . '/live')) ?>">Buka Arena Live</a>
                  <button type="submit" name="live" value="0" class="btn btn-sm btn-outline-danger">Matikan live</button>
                <?php else: ?>
                  <input type="password" class="form-control form-control-sm" name="password" placeholder="Password Anda" autocomplete="current-password">
                  <button type="submit" name="live" value="1" class="btn btn-sm btn-outline-warning">Aktifkan live</button>
                <?php endif; ?>
              </form>
            <?php else: ?>
              <span class="small text-secondary">Tersedia setelah hasil dibuka Kepala Sekolah</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>