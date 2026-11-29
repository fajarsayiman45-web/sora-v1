<?php // NESTA-FASE33
$defEnd = date('Y-m-d\TH:i', strtotime('+1 day'));
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Kelola Pemilihan</h2>
  <p class="text-secondary mb-0">
    Ubah data pemilihan, lanjutkan pemilihan yang sudah ditutup, atau hapus pemilihan (yang sedang berlangsung maupun sudah selesai).
  </p>
</div>

<div class="alert alert-warning" role="alert">
  <strong>Hati-hati:</strong> <u>Hapus</u> menghapus PERMANEN semua suara, calon, daftar pemilih, QR, dan desain kartu pemilihan itu.
  Data master siswa tidak ikut terhapus. Buat <a class="alert-link" href="<?= e(url('/backup')) ?>">cadangan</a> lebih dulu bila ragu.
  <u>Lanjutkan</u> hanya untuk pemilihan berstatus Ditutup. Semua tindakan tercatat di Audit.
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th><th>Jadwal</th><th>Tindakan</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $id = (int) $r['id']; ?>
        <tr>
          <td><?= e(\App\Models\Election::displayName($r)) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?> / <?= (int) $r['voter_count'] ?></td>
          <td class="small text-secondary text-nowrap"><?= e(date('d/m/Y H:i', strtotime((string) $r['start_at']))) ?><br>s/d <?= e(date('d/m/Y H:i', strtotime((string) $r['end_at']))) ?></td>
          <td>
            <div class="d-flex flex-column gap-2">
              <div><a class="btn btn-sm btn-outline-light" href="<?= e(url('/kelola-pemilihan/' . $id . '/edit')) ?>">Ubah</a></div>

              <?php if ($r['status'] === 'closed'): ?>
                <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/resume')) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                      data-confirm="Lanjutkan pemilihan ini? Pemilih yang belum memilih bisa memilih lagi sampai waktu selesai yang baru.">
                  <?= csrf_field() ?>
                  <label class="small text-secondary" for="end<?= $id ?>">Lanjut sampai</label>
                  <input type="datetime-local" class="form-control form-control-sm w-input-md" id="end<?= $id ?>" name="end_at" value="<?= e($defEnd) ?>" required>
                  <button type="submit" class="btn btn-sm btn-success">Lanjutkan</button>
                </form>
              <?php endif; ?>

              <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/delete')) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                    data-confirm="HAPUS PERMANEN pemilihan ini beserta semua suaranya? Tindakan ini tidak dapat dibatalkan.">
                <?= csrf_field() ?>
                <input type="password" class="form-control form-control-sm w-input-md" name="password" placeholder="Password Anda" autocomplete="current-password" required>
                <input type="text" class="form-control form-control-sm w-input-sm" name="confirm" placeholder="ketik HAPUS" autocomplete="off" required>
                <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
              </form>
            </div>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>