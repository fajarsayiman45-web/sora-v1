<?php
// NESTA-FASE41 - Daftar Hadir pemilih (bentuk formulir KPU, disesuaikan untuk sekolah).
// Variabel: $e, $school, $classes, $class, $total, $allTotal, $pages, $extra, $back
$eid     = (int) $e['id'];
$year    = date('Y', (int) strtotime((string) $e['start_at']));
$ename   = \App\Models\Election::displayName($e);
$logo    = url('/assets/images/sora.png');
$schName = $school['name'] !== '' ? $school['name'] : '................................';
$city    = $school['city'] !== '' ? $school['city'] : '................................';
$kelasLb = $class === '' ? 'Semua kelas / status' : $class;
$count   = count($pages) + ($extra ? 1 : 0);
$dots    = '..........';

$pageHead = static function (bool $first) use ($logo, $schName, $city, $ename, $kelasLb, $year, $e): string {
    ob_start(); ?>
    <?php if ($first): ?>
      <div class="hd-top">
        <div class="hd-form">FORMULIR<br>DI MEJA PANITIA PEMILIHAN</div>
        <div class="hd-stamp">DAFTAR HADIR<br><small><?= e((string) $e['election_code']) ?></small></div>
      </div>
      <div class="hd-mid">
        <img class="hd-logo" src="<?= e($logo) ?>" alt="Logo">
        <div class="hd-title">
          <h1>DAFTAR HADIR PEMILIH</h1>
          <div class="hd-sub1"><?= e(mb_strtoupper($ename)) ?> TAHUN <?= e($year) ?></div>
          <div class="hd-sub2">(MODEL DAFTAR HADIR PEMILIH)</div>
        </div>
        <div class="hd-note">
          <b>Keterangan</b>
          <ul>
            <li>Pemilih menandatangani kolom tanda tangan pada baris sesuai nomor urutnya.</li>
            <li>Kolom Kelas / Status berisi kelas pemilih (siswa) atau status (misalnya Guru).</li>
            <li>Daftar ini tidak memuat pilihan siapa pun. Pilihan bersifat rahasia.</li>
          </ul>
        </div>
      </div>
      <table class="ident">
        <tr><th>SEKOLAH</th><td>: <?= e(mb_strtoupper($schName)) ?></td></tr>
        <tr><th>KOTA/KABUPATEN</th><td>: <?= e(mb_strtoupper($city)) ?></td></tr>
        <tr><th>PEMILIHAN</th><td>: <?= e(mb_strtoupper($ename)) ?></td></tr>
        <tr><th>KELAS / STATUS</th><td>: <?= e(mb_strtoupper($kelasLb)) ?></td></tr>
      </table>
    <?php else: ?>
      <div class="hd-top hd-top-s">
        <div class="hd-form">FORMULIR<br>DI MEJA PANITIA PEMILIHAN</div>
        <table class="ident ident-s">
          <tr><th>SEKOLAH</th><td>: <?= e(mb_strtoupper($schName)) ?></td></tr>
          <tr><th>PEMILIHAN</th><td>: <?= e(mb_strtoupper($ename)) ?></td></tr>
          <tr><th>KELAS / STATUS</th><td>: <?= e(mb_strtoupper($kelasLb)) ?></td></tr>
        </table>
        <div class="hd-stamp">DAFTAR HADIR<br><small><?= e((string) $e['election_code']) ?></small></div>
      </div>
    <?php endif;
    return (string) ob_get_clean();
};

$tHead = static function (): string {
    return '<colgroup><col class="c-no"><col class="c-nis"><col class="c-nama"><col class="c-kelas"><col class="c-ket"><col class="c-s1"><col class="c-s2"></colgroup>'
        . '<thead><tr class="h1"><th>NO</th><th>NISN/NIP</th><th>NAMA PEMILIH</th><th>KELAS / STATUS</th><th>KETERANGAN</th><th colspan="2">TANDA TANGAN PEMILIH</th></tr>'
        . '<tr class="h2"><th>1</th><th>2</th><th>3</th><th>4</th><th>5</th><th>6</th><th>7</th></tr></thead>';
};

$sumRow = static function (string $label, string $cls = '') use ($dots): string {
    return '<tr class="sum ' . $cls . '"><td colspan="3" class="lbl">' . e($label) . '</td><td class="dot">' . $dots . '</td><td class="dot">' . $dots . '</td><td colspan="2" class="dot">' . $dots . $dots . '</td></tr>';
};

$closing = static function () use ($school, $city, $year): string {
    ob_start(); ?>
    <div class="closing">
      <div class="sign">
        <div>Mengetahui,<br>Kepala Sekolah<br><span class="gap"></span>
          <b><?= $school['principal'] !== '' ? e($school['principal']) : '(................................)' ?></b></div>
        <div><?= e($city) ?>, ................................ <?= e($year) ?><br>Ketua Panitia Pemilihan<br><span class="gap"></span>
          <b><?= $school['chair'] !== '' ? e($school['chair']) : '(................................)' ?></b></div>
      </div>
    </div>
    <?php return (string) ob_get_clean();
};
?>
<div class="toolbar no-print">
  <a class="tb-btn" href="<?= e($back) ?>">&larr; Kembali ke Laporan</a>
  <form method="get" class="tb-form" action="<?= e(url('/elections/' . $eid . '/attendance')) ?>">
    <label for="kelas">Kelas / status</label>
    <select id="kelas" name="kelas" data-autosubmit>
      <option value="">Semua (<?= (int) $allTotal ?> pemilih)</option>
      <?php foreach ($classes as $c): ?>
        <option value="<?= e($c) ?>"<?= $c === $class ? ' selected' : '' ?>><?= e($c) ?></option>
      <?php endforeach; ?>
    </select>
    <noscript><button type="submit" class="tb-btn">Terapkan</button></noscript>
  </form>
  <button type="button" class="tb-btn tb-primary" data-print>Cetak / Simpan PDF</button>
  <div class="tb-hint">
    <?= (int) $total ?> pemilih &middot; <?= (int) $count ?> halaman. Di dialog cetak pilih tujuan <b>Simpan sebagai PDF</b> (atau printer),
    kertas <b>A4</b>, orientasi <b>Landscape</b>, margin <b>Tidak ada</b>, skala <b>100%</b>.
  </div>
</div>

<?php if ($total === 0): ?>
  <div class="empty no-print">Belum ada pemilih aktif<?= $class !== '' ? ' pada kelas / status ini' : ' di pemilihan ini' ?>.</div>
<?php endif; ?>

<?php foreach ($pages as $pi => $pg): $first = $pi === 0; $last = $pi === count($pages) - 1; ?>
  <section class="sheet">
    <?= $pageHead($first) ?>
    <table class="att">
      <?= $tHead() ?>
      <tbody>
        <?php if (!$first): ?>
          <?= $sumRow('JUMLAH PEMILIH YANG HADIR HALAMAN SEBELUMNYA', 'prev') ?>
        <?php endif; ?>
        <?php foreach ($pg['rows'] as $k => $r): $no = $pg['from'] + $k; $odd = $no % 2 === 1; ?>
          <tr class="row<?= $no % 5 === 0 ? ' r5' : '' ?>">
            <td class="no"><?= $no ?></td>
            <td class="nis"><?= e((string) ($r['student_number'] ?? '') !== '' ? (string) $r['student_number'] : '-') ?></td>
            <td class="nama"><?= e((string) $r['full_name']) ?></td>
            <td class="kelas"><?= e((string) ($r['class_name'] ?? '')) ?></td>
            <td class="ket"></td>
            <td class="s s1"><?= $odd ? '<span class="sn">' . $no . '</span>' : '' ?></td>
            <td class="s s2"><?= !$odd ? '<span class="sn">' . $no . '</span>' : '' ?></td>
          </tr>
        <?php endforeach; ?>
        <?= $sumRow('JUMLAH PEMILIH YANG HADIR PER HALAMAN') ?>
        <?php if ($last && !$extra): ?>
          <?= $sumRow('JUMLAH SELURUH PEMILIH YANG HADIR', 'grand') ?>
        <?php endif; ?>
      </tbody>
    </table>
    <?php if ($last && !$extra): ?><?= $closing() ?><?php endif; ?>
    <div class="pg">Halaman <?= $pi + 1 ?> dari <?= (int) $count ?></div>
  </section>
<?php endforeach; ?>

<?php if ($extra): ?>
  <section class="sheet">
    <?= $pageHead(false) ?>
    <table class="att">
      <?= $tHead() ?>
      <tbody><?= $sumRow('JUMLAH SELURUH PEMILIH YANG HADIR', 'grand') ?></tbody>
    </table>
    <?= $closing() ?>
    <div class="pg">Halaman <?= (int) $count ?> dari <?= (int) $count ?></div>
  </section>
<?php endif; ?>
