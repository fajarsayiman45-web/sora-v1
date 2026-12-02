<?php
// NESTA-FASE41 - Rekap kehadiran + hasil pemilihan (grafik batang SVG). Variabel: $e, $school, $recap, $back
$eid   = (int) $e['id'];
$ov    = $recap['overview'];
$tally = $recap['tally'];
$ename = \App\Models\Election::displayName($e);
$city  = $school['city'] !== '' ? $school['city'] : '................................';
$demo  = (int) ($e['is_demo'] ?? 0) === 1;
$bar = static function (float $pct, bool $win = false): string {
    $w = max(0.0, min(100.0, $pct));
    return '<svg class="bar" viewBox="0 0 100 6" preserveAspectRatio="none" role="img" aria-label="' . e((string) round($w, 1)) . ' persen">'
        . '<rect class="bg" width="100" height="6" rx="1"/><rect class="' . ($win ? 'win' : 'fg') . '" width="' . $w . '" height="6" rx="1"/></svg>';
};
?>
<div class="toolbar no-print">
  <a class="tb-btn" href="<?= e($back) ?>">&larr; Kembali ke Laporan</a>
  <button type="button" class="tb-btn tb-primary" data-print>Cetak / Simpan PDF</button>
  <a class="tb-btn" href="<?= e(url('/elections/' . $eid . '/recap.pdf')) ?>">Unduh PDF</a>
  <div class="tb-hint">Di dialog cetak pilih <b>Simpan sebagai PDF</b>, kertas <b>A4</b>, orientasi <b>Portrait</b>, skala <b>100%</b>.</div>
</div>

<article class="rp">
  <header class="kop">
    <img src="<?= e(url('/assets/images/sora.png')) ?>" alt="Logo">
    <div>
      <?php if ($school['name'] !== ''): ?><div class="school"><?= e(mb_strtoupper($school['name'])) ?></div><?php endif; ?>
      <h1>REKAPITULASI <?= $demo ? 'HASIL PEMILIHAN DEMO' : 'HASIL PEMILIHAN' ?></h1>
      <div><b><?= e($ename) ?></b> <span class="meta">(<?= e((string) $e['election_code']) ?>)</span></div>
      <div class="meta">Jadwal: <?= e(\App\Services\AttendanceService::dateId((string) $e['start_at'])) ?> s/d <?= e(\App\Services\AttendanceService::dateId((string) $e['end_at'])) ?>
        &middot; Status: <?= e((string) $ov['status_label']) ?></div>
    </div>
  </header>

  <h2>I. Rekapitulasi Kehadiran Pemilih</h2>
  <table class="t uraian">
    <thead><tr><th>NO</th><th>URAIAN</th><th>JUMLAH</th></tr></thead>
    <tbody>
      <tr><td class="no">1</td><td>Jumlah seluruh pemilih terdaftar (aktif)</td><td class="num"><?= (int) $ov['active'] ?></td></tr>
      <tr><td class="no">2</td><td>Jumlah pemilih yang hadir dan menggunakan hak pilih</td><td class="num"><?= (int) $ov['voted'] ?></td></tr>
      <tr><td class="no">3</td><td>Jumlah pemilih yang tidak hadir</td><td class="num"><?= (int) $ov['not_voted'] ?></td></tr>
      <tr><td class="no">4</td><td>Persentase kehadiran</td><td class="num"><?= e((string) $ov['pct']) ?>%</td></tr>
    </tbody>
  </table>

  <h2>Kehadiran per Kelas / Status</h2>
  <table class="t">
    <thead><tr><th>Kelas / Status</th><th class="r">Terdaftar</th><th class="r">Hadir</th><th class="r">Tidak hadir</th><th class="r">%</th><th>Grafik</th></tr></thead>
    <tbody>
      <?php foreach ($ov['classes'] as $c): ?>
        <tr>
          <td><?= e((string) $c['name']) ?></td>
          <td class="r"><?= (int) $c['total'] ?></td>
          <td class="r"><?= (int) $c['voted'] ?></td>
          <td class="r"><?= (int) $c['total'] - (int) $c['voted'] ?></td>
          <td class="r"><?= e((string) $c['pct']) ?></td>
          <td width="34%"><?= $bar((float) $c['pct']) ?></td>
        </tr>
      <?php endforeach; ?>
      <?php if (!$ov['classes']): ?><tr><td colspan="6" class="c">Belum ada pemilih terdaftar.</td></tr><?php endif; ?>
    </tbody>
  </table>

  <h2>II. Rekapitulasi Hasil Pemilihan</h2>
  <?php if (!$recap['published']): ?>
    <div class="note">Hasil pemilihan belum dibuka oleh Kepala Sekolah, sehingga perolehan suara belum ditampilkan. Rekap ini dapat dicetak ulang setelah hasil dibuka.</div>
  <?php else: ?>
    <div class="note">Hasil dibuka: <b><?= e(\App\Services\AttendanceService::dateId($recap['opened_at'])) ?></b> &middot;
      Pemilih yang memilih: <b><?= (int) $tally['voted'] ?></b> dari <b><?= (int) $tally['active'] ?></b> pemilih aktif (<b><?= e((string) $tally['pct']) ?>%</b>).</div>
    <?php foreach ($tally['categories'] as $c): ?>
      <section class="cat">
        <h2><?= e((string) $c['name']) ?> <small>(<?= (int) $c['total'] ?> suara sah)</small></h2>
        <?php if ((int) $c['total'] === 0): ?>
          <div class="winner tie">Belum ada suara masuk di kategori ini.</div>
        <?php elseif ($c['tie']): ?>
          <div class="winner tie"><b>SERI:</b> <?= e(implode(' / ', $c['winner_names'])) ?></div>
        <?php else: ?>
          <div class="winner"><b>PEMENANG:</b> <?= e((string) $c['winner_names'][0]) ?></div>
        <?php endif; ?>
        <table class="t">
          <thead><tr><th class="c">No.</th><th>Calon</th><th class="r">Suara</th><th class="r">%</th><th>Grafik</th></tr></thead>
          <tbody>
          <?php foreach ($c['options'] as $o): ?>
            <tr class="<?= $o['winner'] ? 'win' : '' ?>">
              <td class="c" width="8%"><?= (int) $o['number'] ?></td>
              <td><?= e((string) $o['name']) ?></td>
              <td class="r"><?= (int) $o['votes'] ?></td>
              <td class="r"><?= e((string) $o['pct']) ?></td>
              <td width="34%"><?= $bar((float) $o['pct'], (bool) $o['winner']) ?></td>
            </tr>
          <?php endforeach; ?>
          </tbody>
        </table>
      </section>
    <?php endforeach; ?>
  <?php endif; ?>

  <?php if ($demo): ?><div class="note">Pemilihan DEMO: suara dihasilkan acak oleh sistem, bukan hasil pemungutan suara sebenarnya.</div>
  <?php else: ?><div class="note">Suara bersifat rahasia. Sistem tidak menyimpan identitas pemilih pada data suara.</div><?php endif; ?>

  <div class="closing">
    <div class="sign">
      <div>Mengetahui,<br>Kepala Sekolah<span class="gap"></span><b><?= $school['principal'] !== '' ? e($school['principal']) : '(................................)' ?></b></div>
      <div><?= e($city) ?>, <?= e(\App\Services\AttendanceService::dateId(date('Y-m-d'))) ?><br>Ketua Panitia Pemilihan<span class="gap"></span><b><?= $school['chair'] !== '' ? e($school['chair']) : '(................................)' ?></b></div>
    </div>
  </div>
  <div class="foot">Dicetak: <?= e(date('d/m/Y H:i')) ?> &middot; <?= e(\App\Services\BrandService::PDF_FOOTER) ?></div>
</article>
