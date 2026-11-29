<?php // NESTA-FASE04
$isEdit = $mode === 'edit';
$hideResultSettings = $isEdit && (auth_user()['role'] ?? '') === 'admin';
$hasOld = !empty($_SESSION['_old']);
$val = static fn(string $k, string $d): string => $hasOld ? old($k) : $d;
$chk = static fn(string $k, bool $d): bool => $hasOld ? old($k) === '1' : $d;
$dis = static fn(string $k): string => !empty($lock[$k]) ? ' disabled' : '';

if ($isEdit) {
    $dName  = (string) $e['election_name'];
    $dType  = (string) $e['election_type'];
    $dDesc  = (string) ($e['description'] ?? '');
    $dStart = date('Y-m-d\TH:i', strtotime((string) $e['start_at']));
    $dEnd   = date('Y-m-d\TH:i', strtotime((string) $e['end_at']));
} else {
    $dName = ''; $dType = 'individual'; $dDesc = '';
    $dStart = date('Y-m-d\T07:00', strtotime('+1 day'));
    $dEnd   = date('Y-m-d\T12:00', strtotime('+1 day'));
}
?>
<form method="post" action="<?= e(url($isEdit ? '/elections/' . (int) $e['id'] . '/update' : '/elections')) ?>" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-4 mb-3">
    <h3 class="h5 mb-3">Data pemilihan</h3>
    <div class="mb-3">
      <label for="election_name" class="form-label">Nama pemilihan</label>
      <input type="text" class="form-control" id="election_name" name="election_name" maxlength="150"
             value="<?= e($val('election_name', $dName)) ?>" required<?= $dis('name') ?>>
      <div class="form-text">Contoh: Pemilihan Ketua OSIS 2026/2027</div>
    </div>
    <input type="hidden" name="election_type" value="individual">
    <div class="form-text mb-3">Jenis calon (perorangan / pasangan) diatur per kategori setelah pemilihan dibuat.</div>
    <div class="mb-3">
      <label for="description" class="form-label">Deskripsi <span class="text-secondary">(boleh kosong)</span></label>
      <textarea class="form-control" id="description" name="description" rows="3" maxlength="1000"<?= $dis('description') ?>><?= e($val('description', $dDesc)) ?></textarea>
    </div>
    <div class="row g-3">
      <div class="col-md-6">
        <label for="start_at" class="form-label">Waktu mulai</label>
        <input type="datetime-local" class="form-control" id="start_at" name="start_at" value="<?= e($val('start_at', $dStart)) ?>" required<?= $dis('start') ?>>
      </div>
      <div class="col-md-6">
        <label for="end_at" class="form-label">Waktu selesai</label>
        <input type="datetime-local" class="form-control" id="end_at" name="end_at" value="<?= e($val('end_at', $dEnd)) ?>" required<?= $dis('end') ?>>
      </div>
    </div>
  </div>

  <?php if (!$hideResultSettings): ?>
    <div class="glass p-4 mb-3">
      <h3 class="h5 mb-1">Pengaturan pembukaan hasil</h3>
      <p class="text-secondary small">Dipakai pada acara pembukaan hasil oleh Kepala Sekolah (Fase 07).</p>
      <div class="mb-3">
        <label for="countdown_seconds" class="form-label">Durasi countdown (detik)</label>
        <input type="number" class="form-control w-input-sm" id="countdown_seconds" name="countdown_seconds" min="3" max="60"
               value="<?= e($val('countdown_seconds', (string) $settings['countdown_seconds'])) ?>"<?= $dis('settings') ?>>
      </div>
      <?php
      $switches = [
          'result_public'     => 'Hasil dapat dilihat publik setelah dibuka',
          'enable_scan_sound' => 'Suara efek pemindaian tangan',
          'enable_music'      => 'Musik latar pembukaan',
          'enable_effects'    => 'Efek cahaya dan animasi',
          'show_winner_anim'  => 'Animasi pengumuman pemenang',
          'fullscreen_mode'   => 'Mode layar penuh untuk proyektor',
      ];
      foreach ($switches as $k => $label): ?>
        <div class="form-check form-switch mb-2">
          <input class="form-check-input" type="checkbox" role="switch" id="<?= e($k) ?>" name="<?= e($k) ?>" value="1"
                 <?= $chk($k, (int) $settings[$k] === 1) ? 'checked' : '' ?><?= $dis('settings') ?>>
          <label class="form-check-label" for="<?= e($k) ?>"><?= e($label) ?></label>
        </div>
      <?php endforeach; ?>
    </div>
  <?php endif; ?>

  <div class="d-flex gap-2">
    <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan..."><?= $isEdit ? 'Simpan Perubahan' : 'Buat Pemilihan' ?></button>
    <a class="btn btn-outline-light" href="<?= e(url($isEdit ? '/elections/' . (int) $e['id'] : '/elections')) ?>">Batal</a>
  </div>
</form>