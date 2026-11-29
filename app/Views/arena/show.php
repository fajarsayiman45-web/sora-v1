<?php // NESTA-FASE32
$mode = (string) $payload['mode'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/arena.css')) ?>?v=36">
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-fix.css')) ?>?v=36">
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-polish.css')) ?>?v=34">
<link rel="stylesheet" href="<?= e(url('/assets/css/crown.css')) ?>?v=37">
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-crown.css')) ?>?v=38">

<div id="arena" class="ar ar-<?= e($mode) ?>"
     data-json="<?= e((string) json_encode($payload, JSON_UNESCAPED_UNICODE)) ?>"
     data-live-url="<?= e($liveUrl) ?>"
     data-final="<?= e($finalUrl) ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>"
     data-champ-src="<?= e(url('/assets/sounds/champions.mp3')) ?>"
     data-win-src="<?= e(url('/assets/sounds/winner.mp3')) ?>">
  <div class="ar-bg"></div>
  <div class="ar-flash" id="ar-flash"></div>
  <div class="ar-confetti" id="ar-confetti" aria-hidden="true"></div>

  <header class="ar-top">
    <div class="ar-brand">SORA ELECTION ARENA</div>
    <?php if ($mode === 'demo'): ?><div class="ar-ribbon">DATA SIMULASI &bull; BUKAN HASIL RESMI</div>
    <?php elseif ($mode === 'live'): ?><div class="ar-ribbon">HASIL SEMENTARA &bull; BUKAN HASIL RESMI</div><?php endif; ?>
    <div class="ar-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="ar-mute">Suara: Hidup</button>
      <button type="button" class="btn btn-sm btn-outline-light" id="ar-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e($backUrl) ?>">Keluar</a>
    </div>
  </header>

  <main class="ar-main">

    <section class="ar-panel ar-center" data-step="intro">
      <div class="ar-kicker">DRAMATIC ELECTION ARENA</div>
      <h1 class="ar-election"><?= e($payload['election']) ?></h1>
      <p class="ar-sub" id="ar-intro-sub">
        <?php if ($mode === 'live'): ?>Penghitungan langsung. Angka dan klasemen diperbarui otomatis tiap beberapa detik.
        <?php elseif ($mode === 'demo'): ?>Simulasi dengan data acak untuk latihan. Tidak memakai suara asli.
        <?php else: ?>Hasil resmi dihitung kategori demi kategori, lalu diumumkan dari peringkat terbawah sampai juara 1.<?php endif; ?>
      </p>
      <button type="button" id="ar-start" class="btn btn-nesta btn-lg ar-btn"><?= $mode === 'live' ? 'Buka Arena Live' : 'Mulai Perhitungan' ?></button>
    </section>

    <section class="ar-panel ar-board-panel" data-step="board" hidden>
      <div class="ar-head">
        <span class="ar-badge" id="ar-badge">LIVE</span>
        <span class="ar-modebadge" id="ar-modebadge"></span>
        <div class="ar-head-txt">
          <div class="ar-title" id="ar-title"></div>
          <div class="ar-catline" id="ar-catline"></div>
        </div>
      </div>
      <div class="ar-tabs" id="ar-tabs" hidden></div>
      <div class="ar-stats">
        <div class="ar-stat"><span>TOTAL SUARA MASUK</span><b id="ar-total">0</b><small id="ar-part"></small></div>
        <div class="ar-stat"><span>PARTISIPASI</span><b id="ar-pct">0%</b><small>dari pemilih aktif</small></div>
        <div class="ar-stat ar-stat-gap"><span>SELISIH JUARA 1 &amp; 2</span><b id="ar-gap">0</b><small>suara</small></div>
        <div class="ar-stat"><span>KANDIDAT UNGGUL</span><b id="ar-lead">-</b><small>sementara</small></div>
      </div>
      <div class="ar-narr" id="ar-narr">&nbsp;</div>
      <div class="ar-boardwrap" id="ar-boardwrap"><div class="ar-board" id="ar-board"></div></div>
      <div class="ar-bnext"><button type="button" id="ar-bnext" class="btn btn-nesta btn-lg ar-btn" hidden>Lanjut</button></div>
      <div class="ar-over" id="ar-over" role="status" aria-live="polite" aria-atomic="true" hidden></div>
    </section>

    <section class="ar-panel ar-center" data-step="suspense" hidden>
      <div class="ar-kicker">FINAL RESULT PREPARATION</div>
      <h2 class="ar-big">HASIL AKHIR SEGERA DIBUKA</h2>
      <div class="ar-cd" id="ar-cd">10</div>
      <div class="ar-sub">HITUNG MUNDUR PENGUMUMAN</div>
      <div class="ar-big ar-small">SIAPAKAH PEMENANGNYA?</div>
      <div class="ar-sub">Seluruh hasil telah dikunci dan diverifikasi.</div>
      <div class="ar-sil" id="ar-sil"></div>
    </section>

    <section class="ar-panel ar-center" data-step="reveal" hidden>
      <div class="ar-rcat" id="ar-rcat"></div>
      <div class="ar-rcard" id="ar-rcard"></div>
      <div class="ar-podium" id="ar-podium"></div>
      <button type="button" id="ar-next" class="btn btn-nesta btn-lg ar-btn" hidden>Lanjut</button>
    </section>

    <section class="ar-panel ar-final" data-step="final" hidden>
      <div class="ar-kicker">SORA ELECTION ARENA &bull; <span id="ar-final-badge">FINAL RESULT</span></div>
      <h2 class="ar-election ar-election-s" id="ar-final-title"></h2>
      <div class="ar-sub" id="ar-final-meta"></div>
      <div id="ar-final-body"></div>
      <div class="ar-final-btns">
        <button type="button" class="btn btn-nesta ar-btn" id="ar-print">Cetak / Simpan PDF</button>
        <a class="btn btn-outline-light ar-btn" id="ar-detail" href="<?= e($finalUrl) ?>"<?= $finalUrl === '' ? ' hidden' : '' ?>>Rincian dan Grafik</a>
        <button type="button" class="btn btn-outline-light ar-btn" id="ar-again">Putar Ulang</button>
      </div>
    </section>

  </main>
</div>
<script src="<?= e(url('/assets/js/arena.js')) ?>?v=36"></script>