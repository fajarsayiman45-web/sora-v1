<?php // NESTA-FASE04C
/**
 * Satu kartu login. Dipakai oleh editor, halaman cetak contoh, dan (Fase 05) cetak kartu asli.
 * Variabel: $design (CardDesign::forElection), $card (name, class, nis, election, qr_html), $eid, $preview (bool)
 */
$o     = ($design['orientation'] ?? '') === 'portrait' ? 'portrait' : 'landscape';
$side  = ($design['qr_side'] ?? '') === 'left' ? 'left' : 'right';
$bgF   = $design['background_path'] ?? null;
$logoF = $design['logo_path'] ?? null;
$photo2F = $design['photo2_path'] ?? null;
$prev  = !empty($preview);
$meta  = [];
if ((int) $design['show_class'] === 1 && !empty($card['class'])) { $meta[] = (string) $card['class']; }
if ((int) $design['show_nis'] === 1 && !empty($card['nis']))     { $meta[] = 'NISN/NIP ' . $card['nis']; }
$title = (string) $design['title'];
$sub   = (string) ($design['subtitle'] ?? '');
$foot  = (string) ($design['footer_text'] ?? '');
$showElection = (int) $design['show_election'] === 1 && !empty($card['election']);
?>
<div class="vcard vcard-<?= $o ?> vcard-qr-<?= $side ?> vcard-e<?= (int) $eid ?><?= \App\Services\CardLayoutService::isFree((int) $eid, $o) ? ' vcard-free' : '' ?>"<?= $prev ? ' id="vcard-preview" data-name="' . e($card['name']) . '" data-class="' . e($card['class']) . '" data-nis="' . e($card['nis']) . '" data-election="' . e($card['election']) . '"' : '' ?>>
  <?php if ($bgF || $prev): ?>
    <img class="vcard-bgimg" alt="" data-role="bgimg"<?= $bgF ? ' src="' . e(url('/cards/media/' . $bgF)) . '"' : ' hidden' ?>>
  <?php endif; ?>
  <div class="vcard-overlay" data-role="overlay"></div>
  <div class="vcard-body">
    <div class="vcard-head" data-role="head">
      <?php if ($logoF || $prev): ?>
        <img class="vcard-logo" alt="" data-role="logo"<?= $logoF ? ' src="' . e(url('/cards/media/' . $logoF)) . '"' : ' hidden' ?>>
      <?php endif; ?>
      <?php if ($photo2F || $prev): ?>
        <img class="vcard-photo2" alt="" data-role="photo2"<?= $photo2F ? ' src="' . e(url('/cards/media/' . $photo2F)) . '"' : ' hidden' ?>>
      <?php endif; ?>
      <div class="vcard-titles">
        <div class="vcard-title" data-role="title"<?= $title === '' ? ' hidden' : '' ?>><?= e($title) ?></div>
        <div class="vcard-sub" data-role="subtitle"<?= $sub === '' ? ' hidden' : '' ?>><?= e($sub) ?></div>
      </div>
    </div>
    <div class="vcard-main">
      <div class="vcard-info">
        <div class="vcard-name" data-role="name"<?= (int) $design['show_name'] === 1 ? '' : ' hidden' ?>><?= e($card['name']) ?></div>
        <div class="vcard-meta" data-role="meta"<?= $meta ? '' : ' hidden' ?>><?= e(implode(' | ', $meta)) ?></div>
        <div class="vcard-election" data-role="election"<?= $showElection ? '' : ' hidden' ?>><?= e($card['election']) ?></div>
      </div>
      <div class="vcard-qr" data-role="qr"><?= $card['qr_html'] ?></div>
    </div>
    <div class="vcard-foot" data-role="footer"<?= $foot === '' ? ' hidden' : '' ?>><?= e($foot) ?></div>
  </div>
</div>