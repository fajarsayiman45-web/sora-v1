<?php // NESTA-FASE22
$eid = (int) $e['id'];
$n   = count($reveal['cats']);
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal.css')) ?>?v=40">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-grid.css')) ?>?v=24">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fit.css')) ?>?v=25">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fix.css')) ?>?v=26">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-say.css')) ?>?v=27">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-winner.css')) ?>?v=29">
<link rel="stylesheet" href="<?= e(url('/assets/css/crown.css')) ?>?v=37">

<div id="reveal" class="rv"
     data-json="<?= e((string) json_encode($reveal, JSON_UNESCAPED_UNICODE)) ?>"
     data-final="<?= e($finalUrl) ?>"
     data-effects="<?= (int) $settings['enable_effects'] ?>"
     data-sound="<?= (int) $settings['enable_scan_sound'] ?>"
     data-music="<?= (int) $settings['enable_music'] ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>"
     data-win-src="<?= e(url('/assets/sounds/winner.mp3')) ?>"
     data-champ-src="<?= e(url('/assets/sounds/champions.mp3')) ?>">
  <div class="rv-bg"></div>
  <div class="rv-flash" id="rv-flash"></div>
  <div class="rv-confetti" id="rv-confetti" aria-hidden="true"></div>

  <header class="rv-top">
    <?= \App\Services\BrandService::identity('results') ?>
    <div class="rv-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="rv-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e($finalUrl) ?>">Lewati animasi</a>
    </div>
  </header>

  <main class="rv-main">

    <section class="rv-panel" data-step="intro">
      <div class="rv-kicker"><?= (int) ($e['is_demo'] ?? 0) === 1 ? 'HASIL DEMO' : 'HASIL RESMI' ?></div>
      <h1 class="rv-election"><?= e(\App\Models\Election::displayName($e)) ?></h1>
      <p class="rv-sub">
        <?= $n > 1
            ? 'Terdapat ' . $n . ' kategori. Setiap kategori dihitung satu per satu.'
            : 'Perhitungan suara akan dimulai.' ?>
      </p>
      <button type="button" id="rv-start" class="btn btn-nesta btn-lg rv-btn">
        <?= $n > 1 ? 'Mulai Perhitungan 1' : 'Mulai Perhitungan' ?>
      </button>
    </section>

    <section class="rv-panel" data-step="title" hidden>
      <div class="rv-round" id="rv-round"></div>
      <h2 class="rv-bigtitle" id="rv-title"></h2>
      <p class="rv-sub" id="rv-title-sub"></p>
    </section>

    <section class="rv-panel rv-wide" data-step="count" hidden>
      <div class="rv-count-head">
        <div>
          <div class="rv-round rv-round-s" id="rv-round2"></div>
          <h2 class="rv-cat" id="rv-cat"></h2>
        </div>
        <div class="rv-total">Surat suara dihitung <b id="rv-counted">0</b> / <span id="rv-all">0</span></div>
      </div>
      <div class="rv-prog"><span id="rv-prog"></span></div>
      <div class="rv-cands" id="rv-cands"></div>
    </section>

    <section class="rv-panel" data-step="drum" hidden>
      <div class="rv-round" id="rv-drum-cat"></div>
      <h2 class="rv-bigtitle rv-say" id="rv-drum-text">Dan pemenangnya adalah</h2>
      <div class="rv-dots"><span></span><span></span><span></span></div>
    </section>

    <section class="rv-panel" data-step="winner" hidden>
      <div class="rv-win" id="rv-win"></div>
      <button type="button" id="rv-next" class="btn btn-nesta btn-lg rv-btn">Lanjut</button>
    </section>

    <section class="rv-panel" data-step="final" hidden>
      <div class="rv-kicker">PERHITUNGAN SELESAI</div>
      <h2 class="rv-bigtitle">Ringkasan Pemenang</h2>
      <div class="rv-summary" id="rv-summary"></div>
      <div class="rv-final-btns">
        <a class="btn btn-nesta btn-lg rv-btn" href="<?= e($finalUrl) ?>">Lihat Rincian dan Grafik</a>
        <button type="button" id="rv-again" class="btn btn-outline-light btn-lg rv-btn">Putar Ulang Animasi</button>
      </div>
    </section>

  </main>
</div>
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=30"></script>