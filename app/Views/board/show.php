<?php // NESTA-FASE13
$eid    = (int) $e['id'];
$status = (string) $e['status'];
$fmt    = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));
$n      = count($cats);
$nCand  = 0;
foreach ($cats as $c) { $nCand += count($c['options']); }

// Susunan kategori di layar: [kolom, baris]
if     ($n <= 1) { $cc = 1; $rr = 1; }
elseif ($n === 2) { $cc = 2; $rr = 1; }
elseif ($n === 3) { $cc = 3; $rr = 1; }
elseif ($n === 4) { $cc = 2; $rr = 2; }
elseif ($n <= 6)  { $cc = 3; $rr = 2; }
elseif ($n <= 8)  { $cc = 4; $rr = 2; }
else              { $cc = 4; $rr = (int) ceil($n / 4); }
$rr = min(4, max(1, $rr));

// Tombol Lihat Hasil
$resultHref = null;
if ($status === 'closed')    { $resultHref = url('/ceremony/' . $eid); }
if ($status === 'published') { $resultHref = url('/results/' . $eid); }
?>
<div class="board" id="board"
     data-url="<?= e($dataUrl) ?>"
     data-status="<?= e($status) ?>"
     data-init="<?= e((string) json_encode($live, JSON_UNESCAPED_UNICODE)) ?>">

  <header class="bd-top bd-panel">
    <div class="bd-brand"><?= \App\Services\BrandService::identity('board') ?></div>
    <div class="bd-headtext">
      <div class="bd-kicker">DASHBOARD PEMILIHAN</div>
      <h1 class="bd-title"><?= e(\App\Models\Election::displayName($e)) ?></h1>
      <?php $dsc2 = trim((string) ($e['description'] ?? '')); if ($dsc2 !== ''): ?><div class="bd-desc2" title="<?= e($dsc2) ?>"><?= e($dsc2) ?></div><?php endif; ?>
      <div class="bd-meta">
        <span id="bd-status" class="badge <?= e($live['status_badge']) ?>"><?= e($live['status_label']) ?></span>
        <span><?= e($fmt((string) $e['start_at'])) ?> s/d <?= e($fmt((string) $e['end_at'])) ?></span>
        <span><?= (int) $n ?> kategori &middot; <?= (int) $nCand ?> calon</span>
      </div>
    </div>
    <div class="bd-timer">
      <div class="bd-timer-label" id="bd-timer-label">&nbsp;</div>
      <div class="bd-timer-time" id="bd-timer-time">--:--:--</div>
    </div>
    <div class="bd-tools">
      <?php if ($resultHref !== null): ?>
        <a class="btn btn-sm btn-nesta bd-result" href="<?= e($resultHref) ?>"><?= $status === 'closed' ? 'Lihat Hasil' : 'Lihat Hasil' ?></a>
      <?php else: ?>
        <button type="button" class="btn btn-sm btn-outline-light bd-result" disabled title="Hasil terkunci sampai pemilihan ditutup oleh panitia">Lihat Hasil (terkunci)</button>
      <?php endif; ?>
      <button type="button" class="btn btn-sm btn-outline-light" id="bd-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/board')) ?>">Keluar</a>
    </div>
  </header>

  <?php require base_path('app/Views/board/_marquee.php'); ?>

  <footer class="bd-bottom bd-panel">
    <div class="bd-pct"><span data-bind="pct"><?= e((string) $live['pct']) ?></span>%</div>
    <div class="bd-bar-wrap">
      <div class="bd-bar-label">
        <span>Partisipasi pemilih</span>
        <span>Sudah <b data-bind="voted"><?= (int) $live['voted'] ?></b>
          dari <b data-bind="active"><?= (int) $live['active'] ?></b> &middot;
          Belum <b data-bind="not_voted"><?= (int) $live['not_voted'] ?></b></span>
      </div>
      <progress class="bd-bar" id="bd-bar" max="100" value="<?= e((string) $live['pct']) ?>"></progress>
    </div>
    <div class="bd-credit">&copy; <?= e(\App\Services\BrandService::FOOTER) ?><br>Diperbarui <span data-bind="updated"><?= e($live['updated']) ?></span></div>
  </footer>
</div>

<?php foreach ($cats as $c): ?>
  <?php foreach ($c['options'] as $o): ?>
    <?php
    $oid = (int) $o['id'];
    $mem = [];
    foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
        if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
    }
    $hasMore = !empty($o['vision']) || !empty($o['mission']);
    foreach ($mem as $m) { if (!empty($m['biography'])) { $hasMore = true; } }
    if (!$hasMore) { continue; }
    ?>
    <dialog class="bd-dialog" id="dlg<?= $oid ?>">
      <div class="bd-dlg-head">
        <span class="bd-no-static"><?= (int) $o['ballot_number'] ?></span>
        <div>
          <div class="bd-dlg-cat"><?= e($c['category_name']) ?></div>
          <div class="bd-dlg-name"><?= e($o['option_name']) ?></div>
        </div>
      </div>
      <div class="bd-dlg-body">
        <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= vm_lines($o['vision']) ?></div><?php endif; ?>
        <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= vm_lines($o['mission']) ?></div><?php endif; ?>
        <?php foreach ($mem as $m): ?>
          <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
        <?php endforeach; ?>
      </div>
      <form method="dialog" class="bd-dlg-foot"><button type="submit" class="btn btn-nesta">Tutup</button></form>
    </dialog>
  <?php endforeach; ?>
<?php endforeach; ?>