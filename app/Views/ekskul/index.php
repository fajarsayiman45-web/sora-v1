<?php // NESTA-FASE31
$T    = \App\Services\ThemeService::class;
$keys = ['p', 'p2', 's', 'a', 'bg', 'ink', 'onbtn', 'ons', 'nav1', 'nav2', 'onnav', 'dark', 'glow'];
$cur  = $current !== '' ? ($themes[$current]['name'] ?? '') : '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/tema-admin.css')) ?>?v=31">

<div class="mb-3">
  <h2 class="h3 mb-1">Tema Ekstrakurikuler</h2>
  <p class="text-secondary mb-0">
    Pilih satu tema. Menu atas, tombol, kartu, halaman login, dashboard, halaman memilih, countdown, dan hasil
    otomatis memakai warna ekskul yang dipilih. Sistem voting dan data tidak berubah.
    Tema aktif: <strong><?= $cur !== '' ? e($cur) : 'belum ada (tampilan bawaan)' ?></strong>.
  </p>
</div>

<form method="post" action="<?= e(url('/ekskul-tema')) ?>" id="tm-form" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-3 mb-3">
    <div class="small text-secondary mb-2">Pratinjau tema yang sedang Anda pilih</div>
    <div id="tm-prev" class="tm-prev">
      <div class="tm-prev-nav">
        <span class="tm-prev-brand"><?= e(\App\Services\BrandService::APP_NAME) ?></span>
        <span class="tm-prev-pills"><i></i><i></i><i></i></span>
        <span class="tm-prev-name" id="tm-prev-name">Pilih tema di bawah</span>
      </div>
      <div class="tm-prev-page">
        <div class="tm-prev-title">Selamat datang</div>
        <div class="tm-prev-panel">
          <div class="tm-prev-h">Pemilihan Contoh</div>
          <div class="tm-prev-bar"><span></span></div>
          <div class="tm-prev-btns">
            <span class="tm-b1">Tombol Utama</span>
            <span class="tm-b2">Tombol Sekunder</span>
            <span class="tm-chip">Aksen</span>
          </div>
        </div>
      </div>
    </div>
  </div>

  <div class="tm-grid">
    <?php foreach ($themes as $slug => $t): ?>
      <?php $v = $t['v']; ?>
      <div class="tm-item">
        <input class="tm-radio" type="radio" name="theme" id="th_<?= e($slug) ?>" value="<?= e($slug) ?>"<?= $current === $slug ? ' checked' : '' ?>>
        <label class="tm-card" for="th_<?= e($slug) ?>" data-name="<?= e($t['name']) ?>"<?php foreach ($keys as $k): ?> data-<?= $k ?>="<?= e($v[$k]) ?>"<?php endforeach; ?>>
          <span class="tm-banner" data-grad="<?= e($v['nav1'] . ',' . $v['nav2']) ?>">
            <span class="tm-ico" data-color="<?= e($v['onnav']) ?>"><?= $T::iconSvg($t['icons'][0], 24) ?></span>
            <span class="tm-nm" data-color="<?= e($v['onnav']) ?>"><?= e($t['name']) ?></span>
          </span>
          <span class="tm-body">
            <span class="tm-tag"><?= e($t['tag']) ?></span>
            <span class="tm-icons">
              <?php foreach (array_slice($t['icons'], 0, 4) as $ic): ?><span class="tm-mini" data-color="<?= e($v['link']) ?>"><?= $T::iconSvg($ic, 18) ?></span><?php endforeach; ?>
            </span>
            <span class="tm-sw">
              <i data-bg="<?= e($t['p']) ?>" title="Primary"></i><i data-bg="<?= e($t['s']) ?>" title="Secondary"></i><i data-bg="<?= e($t['a']) ?>" title="Accent"></i><i data-bg="<?= e($t['bg']) ?>" title="Background"></i>
            </span>
          </span>
          <?php if ($current === $slug): ?><span class="tm-on">Aktif</span><?php endif; ?>
        </label>
      </div>
    <?php endforeach; ?>
  </div>

  <div class="d-flex flex-wrap gap-2 mt-3">
    <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Tema</button>
    <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
  </div>
</form>

<?php if ($current !== ''): ?>
  <form method="post" action="<?= e(url('/ekskul-tema/reset')) ?>" class="mt-4"
        data-confirm="Nonaktifkan tema ekskul dan kembali ke tampilan bawaan?">
    <?= csrf_field() ?>
    <button type="submit" class="btn btn-sm btn-outline-danger">Nonaktifkan tema (kembali ke tampilan bawaan)</button>
  </form>
<?php endif; ?>

<p class="small text-secondary mt-3 mb-0">
  Font judul dimuat dari internet. Jika offline, dipakai font bawaan dan tampilan tetap rapi.
  Gambar latar dari menu "Latar Halaman" tetap dipakai dan hanya diberi lapisan warna lembut tema.
</p>
<script src="<?= e(url('/assets/js/tema-admin.js')) ?>?v=31"></script>