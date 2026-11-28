<?php // NESTA-FASE10
$A = \App\Services\AreaBgService::class;
?>
<div class="row justify-content-center">
  <div class="col-lg-10">
    <div class="mb-3">
      <h2 class="h3 mb-1">Latar per Halaman</h2>
      <p class="text-secondary mb-0">
        Atur gambar latar untuk setiap bagian aplikasi, terpisah untuk komputer dan HP.
        Area yang tidak diberi gambar memakai tema dari menu Tampilan.
        Ukuran ideal: komputer 1920 x 1080, HP 1080 x 1920 (tegak). Maksimal 3 MB per gambar.
      </p>
    </div>

    <div class="alert alert-secondary small" role="alert">
      Jika hanya satu gambar yang diunggah, gambar itu dipakai di komputer dan HP.
      Jika muncul pesan "Sesi formulir berakhir" saat menyimpan, unggah 2-3 gambar saja per kali simpan (batas total unggah PHP).
    </div>

    <form method="post" action="<?= e(url('/backgrounds')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <?php foreach ($A::AREAS as $key => $info): ?>
        <?php $cfg = $A::get($key); ?>
        <div class="glass p-4 mb-3">
          <h3 class="h5 mb-1"><?= e($info[0]) ?></h3>
          <p class="small text-secondary"><?= e($info[1]) ?></p>

          <div class="row g-3">
            <?php foreach ($A::DEVICES as $dev => $devLabel): ?>
              <?php $u = $A::fileUrl((string) $cfg[$dev]); ?>
              <div class="col-md-6">
                <label class="form-label" for="bg_<?= e($key . '_' . $dev) ?>"><?= e($devLabel) ?></label>
                <?php if ($u !== null): ?>
                  <div><div class="logo-preview"><img class="bg-preview" src="<?= e($u) ?>" alt="Latar <?= e($info[0] . ' ' . $devLabel) ?>"></div></div>
                  <div class="form-check mb-2">
                    <input class="form-check-input" type="checkbox" id="remove_<?= e($key . '_' . $dev) ?>" name="remove_<?= e($key . '_' . $dev) ?>" value="1">
                    <label class="form-check-label" for="remove_<?= e($key . '_' . $dev) ?>">Hapus gambar ini</label>
                  </div>
                <?php else: ?>
                  <div class="small text-secondary mb-2">Belum ada gambar.</div>
                <?php endif; ?>
                <input type="file" class="form-control" id="bg_<?= e($key . '_' . $dev) ?>" name="bg_<?= e($key . '_' . $dev) ?>" accept="image/jpeg,image/png,image/webp">
              </div>
            <?php endforeach; ?>
          </div>

          <div class="mt-3">
            <label for="overlay_<?= e($key) ?>" class="form-label">Kegelapan lapisan di atas gambar: <span data-out="overlay_<?= e($key) ?>"><?= (int) $cfg['overlay'] ?></span>%</label>
            <input type="range" class="form-range" id="overlay_<?= e($key) ?>" name="overlay_<?= e($key) ?>" min="0" max="80" step="5" value="<?= (int) $cfg['overlay'] ?>" data-range-out="overlay_<?= e($key) ?>">
          </div>
        </div>
      <?php endforeach; ?>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Latar</button>
        <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
      </div>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-2">Kembalikan ke tema bawaan</h3>
      <p class="small text-secondary">Menghapus kedua gambar pada area yang dipilih.</p>
      <div class="d-flex flex-wrap gap-2">
        <?php foreach ($A::AREAS as $key => $info): ?>
          <form method="post" action="<?= e(url('/backgrounds/reset')) ?>" data-confirm="Hapus gambar latar &quot;<?= e($info[0]) ?>&quot;?" class="m-0">
            <?= csrf_field() ?>
            <input type="hidden" name="area" value="<?= e($key) ?>">
            <button type="submit" class="btn btn-sm btn-outline-danger">Reset <?= e($info[0]) ?></button>
          </form>
        <?php endforeach; ?>
      </div>
    </div>
  </div>
</div>
<script src="<?= e(url('/assets/js/backgrounds.js')) ?>"></script>