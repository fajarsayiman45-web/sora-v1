<?php // NESTA-FASE08 ?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Backup Database</h2>
    <p class="text-secondary mb-0">Salinan seluruh data aplikasi. Buat cadangan sebelum pemilihan dimulai, setelah ditutup, dan sebelum hasil dibuka.</p>
  </div>
  <form method="post" action="<?= e(url('/backup/create')) ?>" class="m-0">
    <?= csrf_field() ?>
    <button type="submit" class="btn btn-nesta" data-loading-text="Membuat cadangan...">+ Buat Cadangan Sekarang</button>
  </form>
</div>

<div class="alert alert-warning" role="alert">
  Berkas cadangan berisi <strong>seluruh data</strong>, termasuk hash password dan data suara. Simpan di tempat aman,
  jangan dikirim lewat grup atau diunggah ke layanan umum. Pemulihan dilakukan manual (lihat DEPLOY.md), bukan dari halaman ini.
</div>

<div class="glass p-2 p-md-3 mb-4">
  <h3 class="h5 px-1 pt-1">Berkas cadangan di server</h3>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Berkas</th><th>Dibuat</th><th class="text-end">Ukuran</th><th></th></tr></thead>
      <tbody>
      <?php if (!$files): ?>
        <tr><td colspan="4" class="text-center text-secondary py-4">Belum ada berkas cadangan.</td></tr>
      <?php endif; ?>
      <?php foreach ($files as $f): ?>
        <tr>
          <td><code><?= e($f['name']) ?></code></td>
          <td class="small text-secondary"><?= e(date('d/m/Y H:i', $f['time'])) ?></td>
          <td class="text-end"><?= e(\App\Services\BackupService::humanSize($f['size'])) ?></td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/backup/download/' . rawurlencode($f['name']))) ?>">Unduh</a>
            <form method="post" action="<?= e(url('/backup/delete/' . rawurlencode($f['name']))) ?>" class="d-inline"
                  data-confirm="Hapus berkas cadangan ini dari server? Pastikan Anda sudah mengunduh salinannya.">
              <?= csrf_field() ?>
              <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
            </form>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<div class="glass p-2 p-md-3 mb-4">
  <h3 class="h5 px-1 pt-1">Riwayat terakhir</h3>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>Waktu</th><th>Berkas</th><th>Oleh</th><th class="text-end">Ukuran</th><th>Hasil</th></tr></thead>
      <tbody>
      <?php if (!$logs): ?>
        <tr><td colspan="5" class="text-center text-secondary py-3">Belum ada riwayat.</td></tr>
      <?php endif; ?>
      <?php foreach ($logs as $l): ?>
        <tr>
          <td class="text-nowrap small"><?= e($l['created_at']) ?></td>
          <td><code><?= e($l['file_name']) ?></code></td>
          <td><?= e($l['username'] ?? 'otomatis') ?></td>
          <td class="text-end"><?= e(\App\Services\BackupService::humanSize((int) $l['file_size'])) ?></td>
          <td><span class="badge <?= $l['status'] === 'success' ? 'text-bg-success' : 'text-bg-danger' ?>"><?= $l['status'] === 'success' ? 'Berhasil' : 'Gagal' ?></span></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<div class="glass p-4">
  <h3 class="h5">Cadangan otomatis</h3>
  <p class="small text-secondary mb-2">
    Jalankan perintah ini terjadwal (Task Scheduler di Windows, atau cron di hosting). Angka di belakang = jumlah cadangan otomatis yang disimpan (bawaan 14).
  </p>
  <code>php bin/backup.php 14</code>
</div>