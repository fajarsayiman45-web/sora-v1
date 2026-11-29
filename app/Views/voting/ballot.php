<?php // NESTA-FASE17
$cls   = (string) ($row['class_name'] ?? '');
$total = count($categories);
$dlgs  = [];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-fit.css')) ?>?v=20">

<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-vis.css')) ?>?v=19">
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-phone.css')) ?>?v=21">
<link rel="stylesheet" href="<?= e(url('/assets/css/plaque.css')) ?>?v=34">
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-pramuka.css')) ?>?v=35.1">
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-pramuka-fix.css')) ?>?v=37">
<link rel="stylesheet" href="<?= e(url('/assets/css/vm-list.css')) ?>?v=37">
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-mobile.css')) ?>?v=1">
<div id="ballot" class="bl" data-total="<?= (int) $total ?>">

    <header class="bl-head bl-panel">
    <?php $logoKiri  = \App\Services\BrandService::fileUrl('logo_school'); ?>
    <?php $logoKanan = \App\Services\BrandService::fileUrl('logo_app'); ?>
    <?php if ($logoKiri !== null): ?><span class="logo-shine"><img class="bl-logo" src="<?= e($logoKiri) ?>" alt="Logo kiri"></span><?php endif; ?>

    <div class="bl-head-main">
      <div class="bl-kicker">Surat Suara Elektronik</div>
      <h1 class="bl-title"><?= e(\App\Models\Election::displayName($row)) ?></h1>
      <?php if (!empty($row['election_desc'])): ?><p class="bl-desc" title="<?= e($row['election_desc']) ?>"><?= e(mb_strimwidth((string) $row['election_desc'], 0, 220, '...')) ?></p><?php endif; ?>
    </div>

    <?php if ($logoKanan !== null): ?><span class="logo-shine"><img class="bl-logo" src="<?= e($logoKanan) ?>" alt="Logo kanan"></span><?php endif; ?>
    <div class="bl-voter">
      <span class="bl-voter-l">Pemilih</span>
      <strong class="bl-voter-n"><?= e($row['full_name']) ?></strong>
      <?php if ($cls !== ''): ?><span class="bl-voter-c"><?= e($cls) ?></span><?php endif; ?>
    </div>
  </header>

  <form id="vote-form" class="bl-form" method="post" action="<?= e(url('/vote')) ?>" novalidate>
    <?= csrf_field() ?>

    <div id="bl-cats" class="bl-cats">
      <?php foreach ($categories as $c): ?>
        <?php
        $cid = (int) $c['id'];
        $pairCat = false;
        foreach ($c['options'] as $o0) { if (count($o0['members']) > 1) { $pairCat = true; } }
        ?>
        <section class="bl-cat bl-panel" data-cat-name="<?= e($c['category_name']) ?>" aria-labelledby="cat<?= $cid ?>">
          <header class="bl-cat-head">
            <h2 id="cat<?= $cid ?>" class="bl-cat-title"><?= e($c['category_name']) ?></h2>
            <span class="bl-cat-sub"><?= e(\App\Models\Category::typeLabel((string) $c['category_type'])) ?> &middot; pilih satu</span>
            <span class="bl-state" data-state>Belum dipilih</span>
          </header>

          <div class="bl-cands" role="radiogroup" aria-labelledby="cat<?= $cid ?>" data-ar="<?= $pairCat ? '1.1' : '0.8' ?>">
            <div class="bl-grid">
              <?php foreach ($c['options'] as $o): ?>
                <?php
                $oid = (int) $o['id'];
                $mem = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
                }
                $pair = count($mem) > 1;
                $more = !empty($o['vision']) || !empty($o['mission']);
                foreach ($mem as $m) { if (!empty($m['biography'])) { $more = true; } }
                if ($more) { $dlgs[] = [$oid, $o, $mem, (string) $c['category_name']]; }
                ?>
                <div class="cand">
                  <input class="bl-radio" type="radio" name="choice[<?= $cid ?>]" id="opt<?= $oid ?>" value="<?= $oid ?>"
                         data-label="No. <?= (int) $o['ballot_number'] ?> - <?= e($o['option_name']) ?>">
                  <label class="cand-card" for="opt<?= $oid ?>">
                    <div class="cand-photos<?= $pair ? ' pair' : '' ?>">
                      <?php foreach ($mem as $m): ?>
                        <div class="cand-ph">
                          <?php if (!empty($m['photo'])): ?>
                            <img src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" loading="lazy" decoding="async">
                          <?php else: ?>
                            <div class="cand-ph-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                          <?php endif; ?>
                        </div>
                      <?php endforeach; ?>
                    </div>
                    <span class="cand-no"><?= (int) $o['ballot_number'] ?></span>
                    <div class="cand-info">
                      <span class="cand-sel">&#10003; Dipilih</span>
                      <?php if (!empty($o['vision'])): ?><span class="cand-vis"><?= e(mb_strimwidth((string) $o['vision'], 0, 300, '...')) ?></span><?php endif; ?>
                      <?php foreach ($mem as $pos => $m): ?>
                        <div class="cand-m">
                          <?php if ($pair): ?><span class="cand-role"><?= e(\App\Models\Candidate::positionLabel($pos)) ?></span><?php endif; ?>
                          <span class="cand-mname"><?= e($m['full_name']) ?></span>
                          <?php if (!empty($m['class_name'])): ?><span class="cand-mclass"><?= e($m['class_name']) ?></span><?php endif; ?>
                        </div>
                      <?php endforeach; ?>
                    </div>
                  </label>
                  <?php if ($more): ?>
                    <button type="button" class="cand-vm-btn" data-dlg="dlg<?= $oid ?>">Visi &amp; Misi</button>
                  <?php endif; ?>
                </div>
              <?php endforeach; ?>
            </div>
          </div>
        </section>
      <?php endforeach; ?>
    </div>

    <div class="bl-nav bl-panel" aria-label="Navigasi kategori">
      <button type="button" id="bl-prev" class="bl-nav-btn">&#8592; Sebelumnya</button>
      <strong id="bl-page-text" class="bl-page-text">Kategori 1 dari <?= (int) $total ?></strong>
      <button type="button" id="bl-next" class="bl-nav-btn bl-nav-next">Kategori Berikutnya &#8594;</button>
    </div>

    <div class="bl-bar bl-panel">
      <div class="bl-prog">
        <div class="bl-prog-line"><span id="vote-progress-text">Terpilih 0 dari <?= (int) $total ?> kategori</span></div>
        <progress id="vote-progress" class="bl-progress" max="<?= (int) $total ?>" value="0"></progress>
      </div>
      <div id="vote-error" class="bl-error" role="alert" hidden></div>
      <button type="button" id="vote-submit" class="btn btn-nesta btn-lg bl-send">Simpan Suara</button>
    </div>
  </form>
</div>

<?php foreach ($dlgs as $d): ?>
  <?php [$oid, $o, $mem, $catName] = $d; ?>
  <dialog class="bl-dialog" id="dlg<?= (int) $oid ?>">
    <div class="bl-dlg-head">
      <span class="bl-dlg-no"><?= (int) $o['ballot_number'] ?></span>
      <div>
        <div class="bl-dlg-cat"><?= e($catName) ?></div>
        <div class="bl-dlg-name"><?= e($o['option_name']) ?></div>
      </div>
    </div>
    <div class="bl-dlg-body">
      <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= vm_lines($o['vision']) ?></div><?php endif; ?>
      <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= vm_lines($o['mission']) ?></div><?php endif; ?>
      <?php foreach ($mem as $m): ?>
        <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
      <?php endforeach; ?>
    </div>
    <form method="dialog" class="bl-dlg-foot"><button type="submit" class="btn btn-nesta">Tutup</button></form>
  </dialog>
<?php endforeach; ?>

<div class="modal fade" id="confirmModal" tabindex="-1" aria-labelledby="confirmTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable">
    <div class="modal-content">
      <div class="modal-header">
        <h2 class="modal-title h5" id="confirmTitle">Periksa pilihan Anda</h2>
      </div>
      <div class="modal-body">
        <ul id="confirm-list" class="list-unstyled mb-3"></ul>
        <p class="small text-warning mb-0">Setelah dikirim, suara tidak dapat diubah atau dibatalkan.</p>
      </div>
      <div class="modal-footer">
        <button type="button" class="btn btn-outline-light" data-bs-dismiss="modal">Kembali</button>
        <button type="button" id="confirm-send" class="btn btn-nesta">Ya, kirim suara</button>
      </div>
    </div>
  </div>
</div>