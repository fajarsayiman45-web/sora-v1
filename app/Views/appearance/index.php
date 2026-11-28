<?php // NESTA-FASE09
$B     = \App\Services\BrandService::class;
$mode  = (string) $b['bg_mode'];
$logos = ['logo_school' => 'Logo 1', 'logo_app' => 'Logo 2'];
$bgUrl = $B::fileUrl('bg_image');
$modes = [
    'preset' => 'Satu tema pilihan saya',
    'rotate' => 'Ganti tema otomatis tiap hari (supaya tidak bosan)',
    'image'  => 'Gambar sendiri',
];
?>
<div class="row justify-content-center">
  <div class="col-lg-9">
    <div class="mb-3">
      <h2 class="h3 mb-1">Tampilan dan Identitas</h2>
      <p class="text-secondary mb-0">Logo, tagline, dan latar berlaku di semua halaman. Identitas sekolah dipakai pada kop laporan dan berita acara.</p>
    </div>

    <form method="post" action="<?= e(url('/appearance')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Identitas</h3>
        <div class="mb-3">
          <label for="tagline" class="form-label">Tagline <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="tagline" name="tagline" maxlength="80" value="<?= e($b['tagline']) ?>">
          <div class="form-text">Contoh: Suaraku, Masa Depan Sekolahku. Tampil di halaman login dan halaman memilih.</div>
        </div>
        <div class="mb-3">
          <label for="school_name" class="form-label">Nama sekolah</label>
          <input type="text" class="form-control" id="school_name" name="school_name" maxlength="100" value="<?= e($b['school_name']) ?>">
        </div>
        <div class="row g-3">
          <div class="col-md-4">
            <label for="school_city" class="form-label">Kota</label>
            <input type="text" class="form-control" id="school_city" name="school_city" maxlength="60" value="<?= e($b['school_city']) ?>">
            <div class="form-text">Untuk tempat tanda tangan berita acara.</div>
          </div>
          <div class="col-md-4">
            <label for="principal_name" class="form-label">Nama Kepala Sekolah</label>
            <input type="text" class="form-control" id="principal_name" name="principal_name" maxlength="100" value="<?= e($b['principal_name']) ?>">
          </div>
          <div class="col-md-4">
            <label for="committee_chair" class="form-label">Nama Ketua Panitia</label>
            <input type="text" class="form-control" id="committee_chair" name="committee_chair" maxlength="100" value="<?= e($b['committee_chair']) ?>">
          </div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Logo</h3>
        <p class="small text-secondary">JPG, PNG, atau WEBP, maksimal 3 MB. Logo 1 tampil di kiri dan Logo 2 di kanan. Logo otomatis memenuhi bingkai kaca dan ikut membesar mengikuti ukuran bingkainya. Disarankan PNG berlatar transparan dan berbentuk mendekati persegi.</p>
        <div class="row g-3">
          <?php foreach ($logos as $key => $label): ?>
            <?php $u = $B::fileUrl($key); ?>
            <div class="col-md-6">
              <label class="form-label" for="<?= e($key) ?>"><?= e($label) ?></label>
              <?php if ($u !== null): ?>
                <div><div class="logo-preview"><img src="<?= e($u) ?>" alt="<?= e($label) ?>"></div></div>
                <div class="form-check mb-2">
                  <input class="form-check-input" type="checkbox" id="remove_<?= e($key) ?>" name="remove_<?= e($key) ?>" value="1">
                  <label class="form-check-label" for="remove_<?= e($key) ?>">Hapus logo ini</label>
                </div>
              <?php endif; ?>
              <input type="file" class="form-control" id="<?= e($key) ?>" name="<?= e($key) ?>" accept="image/jpeg,image/png,image/webp">
            </div>
          <?php endforeach; ?>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Latar halaman</h3>
        <?php foreach ($modes as $k => $label): ?>
          <div class="form-check mb-2">
            <input class="form-check-input" type="radio" name="bg_mode" id="mode_<?= e($k) ?>" value="<?= e($k) ?>"<?= $mode === $k ? ' checked' : '' ?>>
            <label class="form-check-label" for="mode_<?= e($k) ?>"><?= e($label) ?></label>
          </div>
        <?php endforeach; ?>

        <h4 class="h6 text-secondary text-uppercase mt-4 mb-2">Pilihan tema</h4>
        <div class="row g-3">
          <?php foreach ($presets as $k => $p): ?>
            <div class="col-6 col-md-4 col-lg-3">
              <input class="preset-radio" type="radio" name="bg_preset" id="p_<?= e($k) ?>" value="<?= e($k) ?>"<?= $b['bg_preset'] === $k ? ' checked' : '' ?>>
              <label class="preset-card" for="p_<?= e($k) ?>">
                <span class="preset-swatch bgp-<?= e($k) ?>"></span>
                <span class="small"><?= e($p[0]) ?></span>
              </label>
            </div>
          <?php endforeach; ?>
        </div>

        <h4 class="h6 text-secondary text-uppercase mt-4 mb-2">Gambar sendiri</h4>
        <?php if ($bgUrl !== null): ?>
          <div><div class="logo-preview"><img class="bg-preview" src="<?= e($bgUrl) ?>" alt="Gambar latar saat ini"></div></div>
          <div class="form-check mb-2">
            <input class="form-check-input" type="checkbox" id="remove_bg_image" name="remove_bg_image" value="1">
            <label class="form-check-label" for="remove_bg_image">Hapus gambar latar ini</label>
          </div>
        <?php endif; ?>
        <input type="file" class="form-control mb-3" id="bg_image" name="bg_image" accept="image/jpeg,image/png,image/webp">
        <label for="bg_overlay" class="form-label">Kegelapan lapisan di atas gambar: <span data-out="bg_overlay"><?= (int) $b['bg_overlay'] ?></span>%</label>
        <input type="range" class="form-range" id="bg_overlay" name="bg_overlay" min="0" max="80" step="5" value="<?= (int) $b['bg_overlay'] ?>">
        <div class="form-text">Makin besar, gambar makin gelap sehingga tulisan lebih mudah dibaca. Pilih gambar yang tidak terlalu ramai.</div>
      </div>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Tampilan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
      </div>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-2">Kembalikan ke bawaan</h3>
      <p class="small text-secondary">Menghapus logo, tagline, dan gambar latar, lalu memakai tema Samudra. Nama sekolah dan nama penanda tangan tidak berubah.</p>
      <form method="post" action="<?= e(url('/appearance/reset')) ?>" data-confirm="Kembalikan tampilan ke bawaan? Logo dan gambar latar akan dihapus.">
        <?= csrf_field() ?>
        <button type="submit" class="btn btn-sm btn-outline-danger">Kembalikan ke bawaan</button>
      </form>
    </div>
    <p class="small text-secondary mt-3 mb-0">Footer "&copy; <?= e(\App\Services\BrandService::FOOTER) ?>" tampil di semua halaman.</p>
  </div>
</div>
<script src="<?= e(url('/assets/js/appearance.js')) ?>"></script>