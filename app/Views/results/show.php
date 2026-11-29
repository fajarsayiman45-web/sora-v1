<?php // NESTA-FASE07
$id = (int) $e['id'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/results.css')) ?>">

<?php if ($backUrl !== ''): ?>
  <div class="mb-3 d-flex flex-wrap gap-3 align-items-center">
    <a class="small" href="<?= e(url($backUrl)) ?>">&larr; Kembali</a>
    <?php if (!$locked && (auth_user()['role'] ?? '') === 'kepala_sekolah'): ?>
      <a class="btn btn-sm btn-outline-warning" href="<?= e(url('/ceremony/' . $id . '/replay')) ?>">Ulangi Pembukaan Hasil</a>
    <?php elseif (!$locked): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>?c=1">Putar Animasi Perhitungan</a>
    <?php endif; ?>
  </div>
<?php endif; ?>

<?php if ($locked): ?>
  <section class="glass res-head text-center">
    <div class="res-kicker">HASIL TERKUNCI</div>
    <h1 class="h4 mb-2"><?= e(\App\Models\Election::displayName($e)) ?></h1>
    <p class="text-secondary mb-0">Hasil belum dibuka. Hasil hanya dibuka oleh Kepala Sekolah setelah pemilihan ditutup.</p>
  </section>
<?php else: ?>
<div id="results" data-animate="<?= $animate ? '1' : '0' ?>" data-effects="<?= (int) $settings['enable_effects'] ?>">
  <div id="confetti" class="confetti-layer" aria-hidden="true"></div>

  <section class="glass res-head">
    <div class="res-kicker"><?= (int) ($e['is_demo'] ?? 0) === 1 ? 'HASIL DEMO' : 'HASIL RESMI' ?></div>
    <h1 class="h3 mb-1"><?= e(\App\Models\Election::displayName($e)) ?></h1>
    <div class="text-secondary small">
      Dibuka <?= $opened ? e(date('d/m/Y H:i', strtotime($opened))) : '-' ?> &middot;
      <?= (int) $t['voted'] ?> dari <?= (int) $t['active'] ?> pemilih ikut memilih (<?= e((string) $t['pct']) ?>%)
    </div>
  </section>

  <?php foreach ($t['categories'] as $c): ?>
    <?php
    $chart = ['labels' => [], 'votes' => [], 'winners' => []];
    foreach ($c['options'] as $o) {
        $chart['labels'][]  = 'No. ' . $o['number'] . ' ' . $o['name'];
        $chart['votes'][]   = $o['votes'];
        $chart['winners'][] = $o['winner'];
    }
    ?>
    <section class="glass res-cat">
      <div class="d-flex flex-wrap justify-content-between align-items-baseline gap-2 mb-3">
        <h2 class="h4 mb-0"><?= e($c['name']) ?></h2>
        <span class="small text-secondary"><?= (int) $c['total'] ?> suara sah</span>
      </div>

      <?php if ($c['total'] === 0): ?>
        <div class="winner-banner none">Belum ada suara masuk di kategori ini.</div>
      <?php elseif ($c['tie']): ?>
        <div class="winner-banner tie"><div class="wb-label">SERI</div><div class="wb-name"><?= e(implode(' / ', $c['winner_names'])) ?></div></div>
      <?php else: ?>
        <div class="winner-banner"><div class="wb-label">PEMENANG</div><div class="wb-name"><?= e($c['winner_names'][0]) ?></div></div>
      <?php endif; ?>

      <div class="chart-box"><canvas class="result-chart" data-chart="<?= e((string) json_encode($chart, JSON_UNESCAPED_UNICODE)) ?>" aria-label="Grafik perolehan suara <?= e($c['name']) ?>"></canvas></div>

      <div class="table-responsive">
        <table class="table table-nesta align-middle mb-0">
          <thead><tr><th>No.</th><th>Calon</th><th class="text-end">Suara</th><th class="res-col-bar">Persentase</th></tr></thead>
          <tbody>
          <?php foreach ($c['options'] as $o): ?>
            <tr class="<?= $o['winner'] ? 'res-win' : '' ?>">
              <td><span class="ballot-no ballot-no-sm"><?= (int) $o['number'] ?></span></td>
              <td>
                <div class="d-flex align-items-center gap-2">
                  <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
                    <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
                    <?php if (!empty($m['photo'])): ?>
                      <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="" width="40" height="40">
                    <?php endif; ?>
                  <?php endforeach; ?>
                  <span><?= e($o['name']) ?></span>
                </div>
              </td>
              <td class="text-end fw-semibold"><span data-count="<?= (int) $o['votes'] ?>"><?= (int) $o['votes'] ?></span></td>
              <td class="res-col-bar">
                <progress class="res-bar" max="100" value="<?= e((string) $o['pct']) ?>" data-value="<?= e((string) $o['pct']) ?>"></progress>
                <span class="small text-secondary"><?= e((string) $o['pct']) ?>%</span>
              </td>
            </tr>
          <?php endforeach; ?>
          </tbody>
        </table>
      </div>
    </section>
  <?php endforeach; ?>

  <p class="small text-secondary mt-3 mb-0">Suara bersifat rahasia: sistem tidak menyimpan siapa memilih siapa.</p>
</div>

<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.3/dist/chart.umd.min.js"></script>
<script src="<?= e(url('/assets/js/results.js')) ?>"></script>
<?php endif; ?>