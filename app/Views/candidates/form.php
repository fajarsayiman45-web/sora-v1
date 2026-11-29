<?php // NESTA-FASE04
$isEdit = $option !== null;
$hasOld = !empty($_SESSION['_old']);
$val = static fn(string $k, string $d): string => $hasOld ? old($k) : $d;
$isPair = $cat['category_type'] === 'pair';
$numberLocked = $isEdit && $e['status'] === 'active';
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke <?= e(\App\Models\Election::displayName($e)) ?></a></div>
    <h2 class="h3 mb-1"><?= $isEdit ? 'Ubah Pilihan' : 'Tambah Pilihan' ?> <span class="text-secondary">&middot; <?= e($cat['category_name']) ?></span></h2>
    <p class="text-secondary">
      Pemilihan <?= $isPair ? 'berpasangan: isi data Ketua dan Wakil.' : 'perorangan: isi data satu calon.' ?>
      Foto opsional (JPG, PNG, atau WEBP, maksimal 2 MB).
    </p>

    <form method="post" action="<?= e(url($action)) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <label for="ballot_number" class="form-label">Nomor urut di surat suara</label>
        <input type="number" class="form-control w-input-sm" id="ballot_number" name="ballot_number" min="1" max="99" required
               value="<?= e($numberLocked ? (string) $option['ballot_number'] : $val('ballot_number', (string) $nextNo)) ?>"<?= $numberLocked ? ' readonly aria-readonly="true"' : '' ?>>
        <?php if ($numberLocked): ?><div class="form-text">Nomor urut terkunci selama pemilihan berlangsung.</div><?php endif; ?>
      </div>

      <?php foreach ($positions as $pos):
          $m = $isEdit ? ($option['members'][$pos] ?? []) : [];
          $label = \App\Models\Candidate::positionLabel($pos);
      ?>
        <div class="glass p-4 mb-3">
          <h3 class="h5 mb-3"><?= e($label) ?></h3>
          <div class="mb-3">
            <label class="form-label" for="m_name_<?= e($pos) ?>">Nama lengkap <?= e($label) ?></label>
            <input type="text" class="form-control" id="m_name_<?= e($pos) ?>" name="m_name[<?= e($pos) ?>]" maxlength="120" required
                   value="<?= e($val('name_' . $pos, (string) ($m['full_name'] ?? ''))) ?>">
          </div>
          <div class="mb-3">
            <label class="form-label" for="m_class_<?= e($pos) ?>">Kelas <span class="text-secondary">(boleh kosong)</span></label>
            <input type="text" class="form-control w-input-md" id="m_class_<?= e($pos) ?>" name="m_class[<?= e($pos) ?>]" maxlength="30"
                   value="<?= e($val('class_' . $pos, (string) ($m['class_name'] ?? ''))) ?>">
          </div>
          <div class="mb-3">
            <label class="form-label" for="m_bio_<?= e($pos) ?>">Biografi singkat <span class="text-secondary">(boleh kosong)</span></label>
            <textarea class="form-control" id="m_bio_<?= e($pos) ?>" name="m_bio[<?= e($pos) ?>]" rows="3" maxlength="1000"><?= e($val('bio_' . $pos, (string) ($m['biography'] ?? ''))) ?></textarea>
          </div>
          <div>
            <label class="form-label" for="m_photo_<?= e($pos) ?>">Foto</label>
            <?php if (!empty($m['photo'])): ?>
              <div class="d-flex align-items-center gap-3 mb-2">
                <img class="avatar avatar-lg" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto saat ini" width="80" height="80">
                <div class="form-check">
                  <input class="form-check-input" type="checkbox" id="m_remove_<?= e($pos) ?>" name="m_remove[<?= e($pos) ?>]" value="1">
                  <label class="form-check-label" for="m_remove_<?= e($pos) ?>">Hapus foto ini</label>
                </div>
              </div>
              <div class="form-text mb-2">Pilih berkas baru di bawah untuk mengganti foto.</div>
            <?php endif; ?>
            <input type="file" class="form-control" id="m_photo_<?= e($pos) ?>" name="m_photo[<?= e($pos) ?>]" accept="image/jpeg,image/png,image/webp">
          </div>
        </div>
      <?php endforeach; ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Visi dan misi</h3>
        <div class="mb-3">
          <label for="vision" class="form-label">Visi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="vision" name="vision" rows="3" maxlength="2000"><?= e($val('vision', (string) ($option['vision'] ?? ''))) ?></textarea>
        </div>
        <div>
          <label for="mission" class="form-label">Misi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="mission" name="mission" rows="4" maxlength="2000"><?= e($val('mission', (string) ($option['mission'] ?? ''))) ?></textarea>
        </div>
      </div>

      <div class="d-flex gap-2">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Pilihan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">Batal</a>
      </div>
      <?php if ($hasOld): ?>
        <p class="small text-secondary mt-3">Jika Anda sebelumnya memilih foto, pilih ulang berkas fotonya.</p>
      <?php endif; ?>
    </form>
  </div>
</div>