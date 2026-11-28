<?php
// NESTA-FASE38 - banner otomatis. Spanduk gambar membawa width/height agar lebarnya pasti sebelum dimuat (tanpa lompatan).
$mq = [];
$mq[] = ['type' => 'election', 'title' => trim((string) ($e['election_name'] ?? '')), 'desc' => trim((string) ($e['description'] ?? ''))];
foreach (\App\Services\BannerService::list((int) $e['id']) as $bn) {
    if ($bn['kind'] !== 'ballot') {
        $dim = @getimagesize(\App\Services\CardAssetService::path($bn['file']));
        $mq[] = [
            'type' => 'image', 'file' => $bn['file'], 'caption' => $bn['caption'],
            'w' => $dim ? (int) $dim[0] : 0, 'h' => $dim ? (int) $dim[1] : 0,
        ];
    }
}
foreach ($cats as $mc) {
    $mq[] = ['type' => 'category', 'title' => (string) ($mc['category_name'] ?? ''), 'count' => count($mc['options'] ?? [])];
    foreach (($mc['options'] ?? []) as $mo) {
        $members = [];
        foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
            if (!empty($mo['members'][$pos])) { $members[$pos] = $mo['members'][$pos]; }
        }
        $mq[] = [
            'type'     => 'candidate',
            'title'    => (string) ($mo['option_name'] ?? 'Calon'),
            'number'   => (int) ($mo['ballot_number'] ?? 0),
            'category' => (string) ($mc['category_name'] ?? ''),
            'members'  => $members,
            'vision'   => trim((string) ($mo['vision'] ?? '')),
            'mission'  => trim((string) ($mo['mission'] ?? '')),
        ];
    }
}
$mq[] = ['type' => 'end', 'title' => 'Surat Suara', 'desc' => count($cats) . ' kategori · ' . (int) $nCand . ' calon'];
?>
<section class="bd-marquee" aria-label="Informasi pemilihan dan calon">
  <div class="bd-marquee-track">
    <?php for ($copy = 0; $copy < 2; $copy++): ?>
      <div class="bd-marquee-group"<?= $copy ? ' aria-hidden="true"' : '' ?>>
        <?php foreach ($mq as $it): ?>

          <?php if ($it['type'] === 'candidate'): ?>
            <?php $pair = count($it['members']) > 1; $both = $it['vision'] !== '' && $it['mission'] !== ''; ?>
            <article class="bd-marquee-slide mq-cand<?= $pair ? ' mq-pair' : '' ?>">
              <div class="mq-photos">
                <?php foreach ($it['members'] as $m): ?>
                  <?php if (!empty($m['photo'])): ?>
                    <img src="<?= e(url('/media/' . $m['photo'])) ?>" alt="" decoding="async">
                  <?php else: ?>
                    <span class="mq-init"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></span>
                  <?php endif; ?>
                <?php endforeach; ?>
              </div>
              <div class="mq-copy"><div class="mq-in">
                <div class="mq-kicker"><?= e($it['category']) ?></div>
                <div class="mq-no"><span>Calon Nomor</span><b><?= (int) $it['number'] ?></b></div>
                <div class="mq-names">
                  <?php if ($it['members']): ?>
                    <?php foreach ($it['members'] as $pos => $m): ?>
                      <div class="mq-mem">
                        <?php if ($pair): ?><small><?= e(\App\Models\Candidate::positionLabel((string) $pos)) ?></small><?php endif; ?>
                        <strong><?= e($m['full_name']) ?></strong>
                        <?php if (!empty($m['class_name'])): ?><em><?= e($m['class_name']) ?></em><?php endif; ?>
                      </div>
                    <?php endforeach; ?>
                  <?php else: ?>
                    <div class="mq-mem"><strong><?= e($it['title']) ?></strong></div>
                  <?php endif; ?>
                </div>
                <?php if ($it['vision'] !== '' || $it['mission'] !== ''): ?>
                  <div class="mq-vm<?= $both ? ' two' : '' ?>">
                    <?php if ($it['vision'] !== ''): ?><section><h5>Visi</h5><?= vm_lines($it['vision']) ?></section><?php endif; ?>
                    <?php if ($it['mission'] !== ''): ?><section><h5>Misi</h5><?= vm_lines($it['mission']) ?></section><?php endif; ?>
                  </div>
                <?php endif; ?>
              </div></div>
            </article>

          <?php elseif ($it['type'] === 'image'): ?>
            <figure class="bd-marquee-slide bd-marquee-img">
              <img src="<?= e(\App\Services\BannerService::url($it['file'])) ?>" alt="<?= e($it['caption']) ?>" decoding="async"<?= $it['w'] > 0 ? ' width="' . (int) $it['w'] . '" height="' . (int) $it['h'] . '"' : '' ?>>
            </figure>

          <?php elseif ($it['type'] === 'election'): ?>
            <article class="bd-marquee-slide mq-election">
              <span class="mq-kicker">Pemilihan Berlangsung</span>
              <h3><?= e($it['title']) ?></h3>
              <?php if ($it['desc'] !== ''): ?><p><?= e($it['desc']) ?></p><?php endif; ?>
            </article>

          <?php elseif ($it['type'] === 'category'): ?>
            <article class="bd-marquee-slide mq-category">
              <span class="mq-kicker">Kategori</span>
              <h3><?= e($it['title']) ?></h3>
              <p><?= (int) $it['count'] ?> calon</p>
            </article>

          <?php else: ?>
            <article class="bd-marquee-slide mq-category mq-end">
              <span class="mq-kicker">E-Voting</span>
              <h3><?= e($it['title']) ?></h3>
              <p><?= e($it['desc']) ?></p>
            </article>
          <?php endif; ?>

        <?php endforeach; ?>
      </div>
    <?php endfor; ?>
  </div>
</section>