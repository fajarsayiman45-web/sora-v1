<?php // NESTA-FASE04
$id     = (int) $e['id'];
$status = (string) $e['status'];
$isDraft = $status === 'draft';
$isSuperAdmin = (auth_user()['role'] ?? '') === 'super_admin';
$canEditCandidates = $isSuperAdmin && in_array($status, ['draft', 'active'], true);
$scheduleMode = (string) ($_SESSION['_schedule_mode'] ?? 'real');
unset($_SESSION['_schedule_mode']);
$fmt = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));

// tombol perpindahan status: [nilai tujuan, teks tombol, kelas tombol, pesan konfirmasi]
$moves = [
    'draft'     => [],
    'scheduled' => [
        ['active', 'Mulai Pemilihan', 'btn-success', (int) ($e['is_demo'] ?? 0) === 1
            ? 'Mulai pemilihan DEMO? QR tidak menerima suara nyata.'
            : 'Mulai pemilihan sekarang? Pemilih dapat mulai memberikan suara.'],
        ['draft',  'Kembalikan ke Draf', 'btn-outline-light', 'Kembalikan ke Draf agar calon dapat diubah?'],
    ],
    'active'    => [['closed', 'Tutup Pemilihan', 'btn-warning', 'Tutup pemilihan? Setelah ditutup tidak ada suara yang dapat masuk dan tidak bisa dibuka kembali.']],
];
$settingLabels = [
    'result_public'     => 'Hasil publik setelah dibuka',
    'enable_scan_sound' => 'Suara pemindaian',
    'enable_music'      => 'Musik latar',
    'enable_effects'    => 'Efek cahaya',
    'show_winner_anim'  => 'Animasi pemenang',
    'fullscreen_mode'   => 'Layar penuh',
];
?>
<?php if ((auth_user()['role'] ?? '') !== 'admin'): ?><div class="mb-3"><a class="small" href="<?= e(url('/elections')) ?>">&larr; Kembali ke daftar pemilihan</a></div><?php endif; ?>

<div class="glass p-4 mb-3">
  <div class="d-flex flex-wrap justify-content-between align-items-start gap-3">
    <div>
      <h2 class="h3 mb-1"><?= e(\App\Models\Election::displayName($e)) ?></h2>
      <div class="text-secondary">
        <code><?= e($e['election_code']) ?></code> &middot;
        <?= count($categories) ?> kategori &middot;
        <span class="badge <?= e(\App\Models\Election::statusBadge($status)) ?>"><?= e(\App\Models\Election::statusLabel($status)) ?></span>
        <?php if ((int) ($e['is_demo'] ?? 0) === 1): ?> <span class="badge text-bg-warning">DEMO</span><?php endif; ?>
      </div>
      <div class="small text-secondary mt-2">
        <?= e($fmt($e['start_at'])) ?> s/d <?= e($fmt($e['end_at'])) ?> &middot;
        <?= (int) $e['voter_count'] ?> pemilih terdaftar
      </div>
      <?php if (!empty($e['description'])): ?>
        <p class="mt-3 mb-0"><?= nl2br(e($e['description'])) ?></p>
      <?php endif; ?>
    </div>
    <div class="d-flex flex-wrap gap-2">
      <?php if ((auth_user()['role'] ?? '') !== 'admin'): ?><a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/card')) ?>">Kartu Login</a><?php endif; ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum Memilih</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>">Hasil</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports')) ?>">Laporan</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/attendance')) ?>" target="_blank" rel="noopener">Daftar Hadir</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/recap')) ?>" target="_blank" rel="noopener">Rekap</a>
      <?php if ($status !== 'published'): ?>
        <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/edit')) ?>">Ubah</a>
      <?php endif; ?>
      <?php if ($status === 'draft'): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/status')) ?>" class="m-0 d-flex flex-wrap gap-2 align-items-center">
          <?= csrf_field() ?>
          <input type="hidden" name="to" value="scheduled">
          <label for="schedule-mode" class="visually-hidden">Jenis pemilihan</label>
          <select id="schedule-mode" name="mode" class="form-select form-select-sm w-auto" required>
            <option value="real"<?= $scheduleMode === 'real' ? ' selected' : '' ?>>Pemilihan sebenarnya</option>
            <option value="demo"<?= $scheduleMode === 'demo' ? ' selected' : '' ?>>Demo (DEMO)</option>
          </select>
          <button type="submit" class="btn btn-sm btn-nesta">Jadwalkan</button>
        </form>
      <?php endif; ?>
      <?php foreach (($moves[$status] ?? []) as $m): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/status')) ?>" data-confirm="<?= e($m[3]) ?>" class="m-0">
          <?= csrf_field() ?>
          <input type="hidden" name="to" value="<?= e($m[0]) ?>">
          <button type="submit" class="btn btn-sm <?= e($m[2]) ?>"><?= e($m[1]) ?></button>
        </form>
      <?php endforeach; ?>
      <?php if ($isSuperAdmin && $status === 'active' && (int) ($e['is_demo'] ?? 0) === 1): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/demo-election/randomize')) ?>"
              data-confirm="<?= e($demoGenerated ? 'Acak ulang suara DEMO? Hasil sebelumnya diganti dan sekitar 10% pemilih tetap belum memilih.' : 'Acak suara DEMO dan sisakan sekitar 10% pemilih aktif belum memilih?') ?>" class="m-0">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-warning">Acak Suara DEMO (sisakan 10%)</button>
        </form>
      <?php endif; ?>
      <?php if ($isDraft && !\App\Models\Election::isPramukaDemo($e)): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/delete')) ?>" data-confirm="Hapus pemilihan ini beserta semua calonnya? Tindakan ini tidak dapat dibatalkan." class="m-0">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
        </form>
      <?php endif; ?>
    </div>
  </div>
</div>

<?php if ((int) ($e['is_demo'] ?? 0) === 1): ?>
  <div class="alert alert-warning" role="status">
    <strong>Pemilihan DEMO.</strong> QR tidak menerima suara nyata. Pengacakan memberi satu pilihan per kategori kepada sekitar 90% pemilih aktif; jumlah yang disisakan dibulatkan ke atas dan minimal satu suara dibuat.
    <?php if ($demoGenerated): ?>
      Suara DEMO sudah diacak.
    <?php elseif ($status === 'active'): ?>
      Acak suara sebelum pemilihan ditutup.
    <?php endif; ?>
  </div>
<?php endif; ?>

<?php if ($isDraft || $status === 'scheduled'): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Kesiapan pemilihan</h3>
  <ul class="checklist list-unstyled mb-0">
    <?php foreach ($ready['items'] as $it): ?>
      <li class="<?= $it[1] ? 'ok' : 'bad' ?>">
        <span class="mark"><?= $it[1] ? '&#10003;' : '&#10007;' ?></span>
        <?= e($it[0]) ?><?= $it[2] !== '' ? ' <span class="text-secondary small">(' . e($it[2]) . ')</span>' : '' ?>
      </li>
    <?php endforeach; ?>
  </ul>
  <?php if ($isDraft && $ready['ok']): ?>
    <p class="small text-secondary mt-3 mb-0">Semua syarat terpenuhi. Pemilihan dapat dijadwalkan.</p>
  <?php endif; ?>
</div>
<?php endif; ?>

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <h3 class="h5 mb-0">Kategori dan surat suara (<?= count($categories) ?> kategori, <?= count($options) ?> pilihan)</h3>
  <?php if ($isDraft): ?>
    <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/categories/create')) ?>">+ Tambah Kategori</a>
  <?php endif; ?>
</div>
<?php if ($status === 'active'): ?>
  <p class="small text-secondary">Kategori dan jumlah calon terkunci. Super Admin dapat memperbaiki data calon selama pemilihan berlangsung; nomor urut tidak dapat diubah.</p>
<?php elseif (!$isDraft): ?>
  <p class="small text-secondary">Kategori dan calon terkunci. Kembalikan pemilihan ke Draf bila perlu mengubahnya (hanya bisa dari status Terjadwal).</p>
<?php endif; ?>

<?php if (!$categories): ?>
  <div class="glass p-4 text-center text-secondary mb-4">Belum ada kategori. Klik "Tambah Kategori", misalnya "Pratama" dan "Pratami".</div>
<?php endif; ?>

<?php foreach ($categories as $c): ?>
  <?php
  $cid = (int) $c['id'];
  $catOptions = array_values(array_filter($options, static fn($o) => (int) $o['category_id'] === $cid));
  ?>
  <div class="glass p-3 p-md-4 mb-4">
    <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
      <div>
        <h4 class="h5 mb-0"><?= e($c['category_name']) ?></h4>
        <div class="small text-secondary"><?= e(\App\Models\Category::typeLabel($c['category_type'])) ?> &middot; <?= count($catOptions) ?> pilihan</div>
      </div>
      <?php if ($isDraft): ?>
        <div class="d-flex flex-wrap gap-2">
          <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/options/create')) ?>">+ Tambah Pilihan</a>
          <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/edit')) ?>">Ubah Kategori</a>
          <form method="post" action="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/delete')) ?>"
                data-confirm="Hapus kategori ini beserta semua calonnya? Tindakan ini tidak dapat dibatalkan." class="m-0">
            <?= csrf_field() ?>
            <button type="submit" class="btn btn-sm btn-outline-danger">Hapus Kategori</button>
          </form>
        </div>
      <?php endif; ?>
    </div>

    <?php if (!$catOptions): ?>
      <div class="text-center text-secondary small py-3">Belum ada calon di kategori ini.</div>
    <?php endif; ?>

    <div class="row g-3">
      <?php foreach ($catOptions as $o): ?>
        <div class="col-lg-6">
          <div class="glass option-card h-100">
            <div class="d-flex justify-content-between align-items-start mb-3">
              <div class="d-flex align-items-center gap-3">
                <div class="ballot-no"><?= (int) $o['ballot_number'] ?></div>
                <div class="fw-semibold"><?= e($o['option_name']) ?></div>
              </div>
              <?php if ($canEditCandidates || $isDraft): ?>
                <div class="d-flex gap-2">
                  <?php if ($canEditCandidates): ?>
                    <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/edit')) ?>">Ubah</a>
                  <?php endif; ?>
                  <?php if ($isDraft): ?>
                  <form method="post" action="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/delete')) ?>"
                        data-confirm="Hapus pilihan nomor <?= (int) $o['ballot_number'] ?>?" class="m-0">
                    <?= csrf_field() ?>
                    <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
                  </form>
                  <?php endif; ?>
                </div>
              <?php endif; ?>
            </div>

            <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
              <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
              <div class="d-flex align-items-center gap-3 mb-2">
                <?php if (!empty($m['photo'])): ?>
                  <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" width="56" height="56">
                <?php else: ?>
                  <div class="avatar avatar-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                <?php endif; ?>
                <div>
                  <div><?= e($m['full_name']) ?></div>
                  <div class="small text-secondary">
                    <?= e(\App\Models\Candidate::positionLabel($pos)) ?><?= !empty($m['class_name']) ? ' &middot; ' . e($m['class_name']) : '' ?>
                  </div>
                </div>
              </div>
            <?php endforeach; ?>

            <?php if (!empty($o['vision'])): ?>
              <div class="small mt-3"><span class="text-secondary">Visi:</span> <?= e(mb_strimwidth((string) $o['vision'], 0, 160, '...')) ?></div>
            <?php endif; ?>
            <?php if (!empty($o['mission'])): ?>
              <div class="small mt-1"><span class="text-secondary">Misi:</span> <?= e(mb_strimwidth((string) $o['mission'], 0, 160, '...')) ?></div>
            <?php endif; ?>
          </div>
        </div>
      <?php endforeach; ?>
    </div>
  </div>
<?php endforeach; ?>
<?php if ((auth_user()['role'] ?? '') === 'super_admin'): ?>
<?php
$bnAll    = \App\Services\BannerService::list($id);
$bnBanner = array_values(array_filter($bnAll, static fn($r) => $r['kind'] === 'banner'));
$bnFlyer  = array_values(array_filter($bnAll, static fn($r) => $r['kind'] === 'flyer'));
$bnForms  = ['banner' => ['Spanduk pemilihan', 'Tampil PALING AWAL di Dashboard Kepala Sekolah, selebar layar.', $bnBanner],
             'flyer'  => ['Brosur / Flyer calon', 'Tampil setelah semua foto calon (boleh dikosongkan).', $bnFlyer]];
?>
<div class="glass p-4 mb-3">
  <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-2">
    <h3 class="h5 mb-0">Spanduk dan Flyer untuk Dashboard Kepala Sekolah</h3>
    <a class="btn btn-sm btn-outline-light" href="<?= e(url('/banners/' . $id)) ?>">Kelola urutan / hapus</a>
  </div>
  <div class="row g-3">
    <?php foreach ($bnForms as $kind => $f): ?>
      <div class="col-lg-6">
        <form method="post" action="<?= e(url('/banners/' . $id)) ?>" enctype="multipart/form-data" novalidate>
          <?= csrf_field() ?>
          <input type="hidden" name="kind" value="<?= e($kind) ?>">
          <input type="hidden" name="back" value="election">
          <label class="form-label" for="bn_<?= e($kind) ?>"><?= e($f[0]) ?> (<?= count($f[2]) ?> gambar)</label>
          <input type="file" class="form-control" id="bn_<?= e($kind) ?>" name="banner[]" multiple accept="image/jpeg,image/png,image/webp">
          <div class="form-text"><?= e($f[1]) ?> JPG/PNG/WEBP, maks. 3 MB per gambar.</div>
          <button type="submit" class="btn btn-sm btn-nesta mt-2" data-loading-text="Mengunggah...">Unggah</button>
        </form>
        <?php if ($f[2]): ?>
          <div class="bn-grid mt-2">
            <?php foreach (array_slice($f[2], 0, 4) as $it): ?>
              <div class="bn-item"><img class="bn-thumb" src="<?= e(\App\Services\BannerService::url($it['file'])) ?>" alt=""></div>
            <?php endforeach; ?>
          </div>
        <?php endif; ?>
      </div>
    <?php endforeach; ?>
  </div>
</div>
<?php endif; ?>
<div class="glass p-4">
  <h3 class="h5 mb-3">Pengaturan pembukaan hasil</h3>
  <div class="row g-2 small">
    <div class="col-12 col-md-6">Durasi countdown: <strong><?= (int) $settings['countdown_seconds'] ?> detik</strong></div>
    <?php foreach ($settingLabels as $k => $label): ?>
      <div class="col-12 col-md-6"><?= e($label) ?>: <strong><?= (int) $settings[$k] === 1 ? 'Ya' : 'Tidak' ?></strong></div>
    <?php endforeach; ?>
  </div>
</div>