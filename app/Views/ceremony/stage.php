<?php // NESTA-FASE07
$id = (int) $e['id'];
?>
<div id="stage" class="stage"
     data-authorize-url="<?= e(url('/ceremony/' . $id . '/authorize')) ?>"
     data-open-url="<?= e(url('/ceremony/' . $id . '/open')) ?>"
     data-countdown="<?= (int) $settings['countdown_seconds'] ?>"
     data-sound="<?= (int) $settings['enable_scan_sound'] ?>"
     data-music="<?= (int) $settings['enable_music'] ?>"
     data-effects="<?= (int) $settings['enable_effects'] ?>"
     data-fullscreen="<?= (int) $settings['fullscreen_mode'] ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>">
  <div class="stage-bg"></div>
  <header class="stage-top">
    <div class="stage-brand">
      <?= \App\Services\BrandService::navMarks() ?>
      <span><?= e(\App\Services\BrandService::APP_NAME) ?><small><?= e(\App\Services\BrandService::APP_TAGLINE) ?></small></span>
    </div>
    <div class="stage-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="btn-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/ceremony')) ?>">Keluar</a>
    </div>
  </header>

  <main class="stage-main">
    <div class="stage-kicker"><?= !empty($replay) ? 'PEMUTARAN ULANG' : 'OFFICIAL RESULT' ?></div>
    <h1 class="stage-election"><?= e($e['election_name']) ?></h1>

    <section class="panel" data-panel="locked">
      <div class="lock-ring">
        <svg class="lock-svg" viewBox="0 0 64 64" aria-hidden="true">
          <rect x="14" y="28" width="36" height="28" rx="6"/>
          <path d="M22 28v-8a10 10 0 0 1 20 0v8" fill="none"/>
        </svg>
      </div>
      <div class="stage-state">RESULT LOCKED</div>
      <p class="stage-sub">Menunggu otorisasi Kepala Sekolah</p>
      <form id="pin-form" class="pin-form" method="post" action="<?= e(url('/ceremony/' . $id . '/authorize')) ?>" novalidate autocomplete="off">
        <?= csrf_field() ?>
        <label for="pin" class="visually-hidden">PIN rahasia</label>
        <input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="6"
               class="pin-input pin-mask" placeholder="PIN 6 angka" autocomplete="one-time-code"
               autocapitalize="off" autocorrect="off" spellcheck="false"
               data-lpignore="true" data-1p-ignore="true" data-form-type="other" autofocus>
        <button type="submit" id="btn-auth" class="btn btn-nesta btn-lg">Otorisasi</button>
        <div id="pin-error" class="pin-error" role="alert" hidden></div>
      </form>
    </section>

    <section class="panel" data-panel="scan" hidden>
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanhand.css')) ?>?v=23">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanhold.css')) ?>?v=24">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanlock.css')) ?>?v=25">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanfix.css')) ?>?v=26">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanquiet.css')) ?>?v=27">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanfinger.css')) ?>?v=28">
      <div class="stage-state scanning">FINGER SCAN</div>
      <div class="hx-wrap">
        <svg class="hx-svg" viewBox="0 0 400 400" aria-hidden="true">
          <defs>
            <radialGradient id="hxBg" cx="50%" cy="50%" r="50%">
              <stop offset="0" stop-color="#1d4ed8" stop-opacity=".6"/>
              <stop offset="1" stop-color="#050816" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="hxHand" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stop-color="#7dd3fc"/>
              <stop offset="1" stop-color="#0ea5e9"/>
            </linearGradient>
            <filter id="hxGlow" x="-30%" y="-30%" width="160%" height="160%">
              <feGaussianBlur stdDeviation="6" result="b"/>
              <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
            </filter>
          </defs>
          <circle cx="200" cy="200" r="198" fill="url(#hxBg)"/>

          <g class="hx-circuit">
            <polyline points="4,70 60,70 88,98 150,98"/>
            <polyline points="4,120 40,120 62,142"/>
            <polyline points="396,60 340,60 312,88 262,88"/>
            <polyline points="396,330 350,330 322,302"/>
            <polyline points="4,330 56,330 84,302 130,302"/>
            <polyline points="396,150 366,150 346,170"/>
            <polyline points="120,396 120,360 150,336"/>
            <polyline points="290,396 290,364 262,338"/>
            <circle class="hx-node" cx="150" cy="98" r="3"/>
            <circle class="hx-node" cx="62" cy="142" r="3"/>
            <circle class="hx-node" cx="262" cy="88" r="3"/>
            <circle class="hx-node" cx="322" cy="302" r="3"/>
            <circle class="hx-node" cx="130" cy="302" r="3"/>
            <circle class="hx-node" cx="346" cy="170" r="3"/>
          </g>

          <circle class="hx-ring hx-r1" cx="200" cy="200" r="178" stroke-dasharray="560 560"/>
          <circle class="hx-ring hx-r2" cx="200" cy="200" r="160" stroke-dasharray="14 10"/>
          <circle class="hx-ring hx-r3" cx="200" cy="200" r="142" stroke-dasharray="300 600"/>
          <circle class="hx-ring hx-r4" cx="200" cy="200" r="124"/>

          <defs>
            <linearGradient id="hxHandG" gradientUnits="userSpaceOnUse" x1="0" y1="100" x2="0" y2="320">
              <stop offset="0" stop-color="#bae6fd"/>
              <stop offset="1" stop-color="#0ea5e9"/>
            </linearGradient>
          </defs>
          <g class="hx-handg hx-fp" filter="url(#hxGlow)" fill="none" stroke="url(#hxHandG)" stroke-width="5" stroke-linecap="round">
            <path pathLength="100" stroke-dasharray="78 22" d="M212 205 A12 15 0 1 1 188 205 A12 15 0 1 1 212 205"/>
            <path pathLength="100" stroke-dasharray="84 16" d="M225 205 A25 31 0 1 1 175 205 A25 31 0 1 1 225 205"/>
            <path pathLength="100" stroke-dasharray="72 28" d="M238 205 A38 47 0 1 1 162 205 A38 47 0 1 1 238 205"/>
            <path pathLength="100" stroke-dasharray="88 12" d="M251 205 A51 64 0 1 1 149 205 A51 64 0 1 1 251 205"/>
            <path pathLength="100" stroke-dasharray="70 30" d="M264 205 A64 80 0 1 1 136 205 A64 80 0 1 1 264 205"/>
            <path pathLength="100" stroke-dasharray="82 18" d="M277 205 A77 96 0 1 1 123 205 A77 96 0 1 1 277 205"/>
            <path pathLength="100" stroke-dasharray="76 24" d="M290 205 A90 112 0 1 1 110 205 A90 112 0 1 1 290 205"/>
          </g>

          <g>
            <circle class="hx-dot" cx="200" cy="84" r="5"/>
            <circle class="hx-dot" cx="112" cy="132" r="5"/>
            <circle class="hx-dot" cx="288" cy="132" r="5"/>
            <circle class="hx-dot" cx="104" cy="250" r="5"/>
            <circle class="hx-dot" cx="296" cy="250" r="5"/>
            <circle class="hx-dot" cx="200" cy="326" r="5"/>
          </g>
        </svg>
        <div class="hx-line"></div>
      </div>
      <div class="hx-pct"><span id="hx-pct">0</span><small>%</small></div>
      <progress id="hx-prog" class="hx-prog" max="100" value="0"></progress>
      <p id="scan-text" class="stage-sub">Tempelkan dan TAHAN jari di mana saja pada layar</p>
    </section>

    <section class="panel" data-panel="count" hidden>
      <div id="count-label" class="count-label">PEMBUKAAN HASIL DALAM</div>
      <div id="count-num" class="count-num">10</div>
    </section>

    <section class="panel" data-panel="open" hidden>
      <div class="stage-state open">RESULT OPENED</div>
      <p class="stage-sub">Hasil pemilihan resmi ditampilkan...</p>
    </section>

    <section class="panel" data-panel="choose" hidden>
      <div class="stage-state open">PILIH TAMPILAN HASIL</div>
      <p class="stage-sub">Hasil sudah dibuka. Pilih cara menampilkannya.</p>
      <a class="btn btn-nesta btn-lg" href="<?= e(url('/arena/' . $id)) ?>">Arena Perhitungan (klasemen dan grand reveal)</a>
      <a id="choose-classic" class="btn btn-outline-light btn-lg" href="<?= e(url('/results/' . $id)) ?>?c=1">Perhitungan Klasik (per kategori)</a>
    </section>

    <section class="panel" data-panel="fail" hidden>
      <div class="stage-state fail">GAGAL</div>
      <p id="fail-text" class="stage-sub"></p>
      <a class="btn btn-nesta" href="<?= e(url('/ceremony/' . $id)) ?>">Ulangi</a>
    </section>
  </main>
</div>