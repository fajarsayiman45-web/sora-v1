<#
.SYNOPSIS
    NESTA E-VOTING - Fase 41: Daftar Hadir pemilih (bentuk formulir KPU) dan Rekap hasil (grafik), cetak / simpan PDF.

.DESCRIPTION
    FITUR BARU
      - Daftar Hadir: /elections/{id}/attendance  (Super Admin dan Panitia). Bentuk formulir KPU, A4 landscape.
        Logo = favicon, tanpa isian TPS, isian disesuaikan sekolah (nama sekolah dan kota dari menu Tampilan),
        NIK diganti NISN/NIP, kolom Kelas / Status terisi otomatis, kolom tanda tangan 2 baris selang-seling,
        jumlah per halaman, jumlah halaman sebelumnya, jumlah seluruhnya, dan tanda tangan Kepala Sekolah / Ketua Panitia.
        Bisa disaring per kelas / status. Dicetak lewat dialog cetak browser (Simpan sebagai PDF).
      - Rekap: /elections/{id}/recap (+ tombol Unduh PDF /recap.pdf). Rekap kehadiran, grafik per kelas / status,
        dan hasil per kategori (grafik batang). Perolehan suara hanya muncul setelah Kepala Sekolah membuka hasil.

    FILE BARU (9)  : AttendanceService, AttendanceController, 2 tampilan attendance, layout doc, doc.css, doc-land.css, doc-port.css, doc.js
    FILE DIUBAH (4): routes/web.php, app/Services/ReportService.php (+ recapPdf), app/Views/reports/index.php, app/Views/elections/show.php
    TIDAK ADA perubahan database. File yang diubah dicadangkan; RESTORE-FASE41.ps1 membatalkan semuanya.
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase41-daftar-hadir-rekap.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase41-daftar-hadir-rekap.ps1 -ProjectName sora
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = '',
    [string]$PhpPath     = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 41 Daftar Hadir' } catch {}

$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:NewFiles = New-Object System.Collections.ArrayList
$script:Changed  = 0

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Same { param([string]$T) Write-Host ('  [=] ' + $T) -ForegroundColor DarkGray }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
}
function Find-Tool { param([string]$Name,[string[]]$Patterns)
    if ($Name) {
        $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    foreach ($p in $Patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}

# UTF-8 TANPA BOM
function Read-Text { param([string]$Full)
    $t = [System.IO.File]::ReadAllText($Full, (New-Object System.Text.UTF8Encoding($false)))
    if ($t.Length -gt 0 -and $t[0] -eq [char]0xFEFF) { $t = $t.Substring(1) }
    return $t
}
function Backup-ProjectFile { param([string]$Full,[string]$Rel)
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $Full $dest -Force; [void]$script:Backed.Add(($Rel -replace '/', '\')) }
}
function Update-ProjectFile { param([string]$Rel,[scriptblock]$Edit,[string]$Note)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan, dilewati.'); return }
    $raw  = Read-Text $full
    $crlf = $raw.Contains("`r`n")
    $old  = $raw -replace "`r`n", "`n"
    $new  = & $Edit $old
    if ($null -eq $new) { return }
    if ($new -eq $old) { Say-Same ($Rel + ' (sudah terpasang)'); return }
    Backup-ProjectFile $full $Rel
    if ($crlf) { $new = $new -replace "`n", "`r`n" }
    [System.IO.File]::WriteAllText($full, $new, (New-Object System.Text.UTF8Encoding($false)))
    $script:Changed++
    Write-Host ('  [~] ' + $Rel + ' - ' + $Note) -ForegroundColor Yellow
}
function Write-NewFile { param([string]$Rel,[string]$Content,[string]$Note)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $c = ($Content -replace "`r`n", "`n").TrimEnd("`n") + "`n"
    if (Test-Path $full) {
        $old = (Read-Text $full) -replace "`r`n", "`n"
        if ($old -eq $c) { Say-Same ($Rel + ' (sudah terpasang)'); return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding($false)))
        $script:Changed++
        Write-Host ('  [~] ' + $Rel + ' (DIGANTI) - ' + $Note) -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding($false)))
        [void]$script:NewFiles.Add(($Rel -replace '/', '\'))
        $script:Changed++
        Write-Host ('  [+] ' + $Rel + ' (baru) - ' + $Note) -ForegroundColor Green
    }
}
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Membatalkan Fase 41 (mengembalikan file lama dan menghapus file baru Fase 41)')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($r in $script:Backed) {
        [void]$L.Add('Copy-Item (Join-Path $bak ''' + $r + ''') (Join-Path $root ''' + $r + ''') -Force; Write-Host ''  [+] dikembalikan: ' + $r + '''')
    }
    foreach ($r in $script:NewFiles) {
        [void]$L.Add('if (Test-Path (Join-Path $root ''' + $r + ''')) { Remove-Item (Join-Path $root ''' + $r + ''') -Force; Write-Host ''  [-] dihapus (file baru): ' + $r + ''' }')
    }
    [void]$L.Add('Write-Host ''  Selesai. Restart Laragon, lalu Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''  Tekan ENTER untuk menutup'')')
    if (-not (Test-Path $script:BackupDir)) { New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null }
    $p = Join-Path $script:BackupDir 'RESTORE-FASE41.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# ---- Isi file baru (tertanam) ----
$Files = @{}
$Files['app/Services/AttendanceService.php'] = @'
<?php
// NESTA-FASE41
declare(strict_types=1);

namespace App\Services;

/**
 * Daftar Hadir pemilih (bentuk formulir KPU) dan Rekap hasil.
 * Daftar hadir TIDAK memuat status sudah/belum memilih: kolom tanda tangan dikosongkan untuk diisi tangan.
 * Rekap hasil hanya memuat perolehan suara setelah pemilihan berstatus "published".
 */
final class AttendanceService
{
    /** Jumlah baris pada halaman pertama (kop besar) dan halaman berikutnya (kop kecil). */
    public const FIRST_ROWS = 12;
    public const NEXT_ROWS  = 17;

    public const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

    public static function dateId(?string $dt): string
    {
        $t = $dt ? strtotime($dt) : false;
        if ($t === false) {
            return '-';
        }
        return (int) date('j', $t) . ' ' . self::BULAN[(int) date('n', $t) - 1] . ' ' . date('Y', $t);
    }

    /** Nama sekolah, kota, penandatangan dari menu Tampilan. */
    public static function school(): array
    {
        $b = BrandService::all();
        return [
            'name'      => trim((string) $b['school_name']),
            'city'      => trim((string) $b['school_city']),
            'principal' => trim((string) $b['principal_name']),
            'chair'     => trim((string) $b['committee_chair']),
        ];
    }

    /** @return string[] nama kelas / status yang ada (pemilih aktif) */
    public static function classes(int $electionId): array
    {
        $st = db()->prepare(
            "SELECT DISTINCT COALESCE(NULLIF(v.class_name, ''), :none) AS cname
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 ORDER BY cname"
        );
        $st->execute(['e' => $electionId, 'none' => PendingService::NO_CLASS]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** Pemilih aktif, urut kelas lalu nama. $class kosong = semua. */
    public static function voters(int $electionId, string $class = ''): array
    {
        $w = ['ev.election_id = :e', 'v.is_active = 1'];
        $p = ['e' => $electionId];
        if ($class !== '') {
            if ($class === PendingService::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . ' ORDER BY v.class_name, v.full_name, v.id'
        );
        $st->execute($p);
        return $st->fetchAll();
    }

    /**
     * Membagi baris ke halaman.
     * 'extra' = true bila halaman terakhir terlalu penuh untuk memuat baris jumlah + tanda tangan,
     * sehingga penutup dicetak di halaman tambahan.
     * @return array{pages:array<int,array{from:int,rows:array}>,extra:bool}
     */
    public static function paginate(array $rows): array
    {
        $pages = [];
        $i = 0;
        $n = count($rows);
        do {
            $size    = $pages === [] ? self::FIRST_ROWS : self::NEXT_ROWS;
            $pages[] = ['from' => $i + 1, 'rows' => array_slice($rows, $i, $size)];
            $i += $size;
        } while ($i < $n);
        $cap   = count($pages) === 1 ? self::FIRST_ROWS : self::NEXT_ROWS - 3;
        $extra = count($pages[count($pages) - 1]['rows']) > $cap;
        return ['pages' => $pages, 'extra' => $extra];
    }

    /** Data untuk halaman rekap (kehadiran + hasil bila sudah dibuka). */
    public static function recap(array $e): array
    {
        $eid = (int) $e['id'];
        $ov  = MonitorService::overview($eid);
        $out = [
            'overview'  => $ov,
            'published' => (string) $e['status'] === 'published',
            'tally'     => null,
            'opened_at' => null,
        ];
        if ($out['published']) {
            $out['tally']     = ResultService::tally($eid);
            $out['opened_at'] = ResultService::openedAt($eid);
        }
        return $out;
    }
}
'@
$Files['app/Controllers/AttendanceController.php'] = @'
<?php
// NESTA-FASE41
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AttendanceService;
use App\Services\AuditService;
use App\Services\ReportService;

/** Daftar Hadir (cetak) dan Rekap hasil. Hak akses diatur di routes/web.php. */
final class AttendanceController
{
    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    /** Daftar hadir bentuk formulir, siap cetak / simpan PDF dari dialog cetak browser. */
    public function sheet(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];

        $classes = AttendanceService::classes($eid);
        $class   = trim((string) ($_GET['kelas'] ?? ''));
        if ($class !== '' && !in_array($class, $classes, true)) {
            $class = '';
        }
        $rows = AttendanceService::voters($eid, $class);
        $lay  = AttendanceService::paginate($rows);

        AuditService::log('attendance_viewed', 'election', (string) $eid, 'Membuka daftar hadir ' . $e['election_code']);

        View::render('attendance/sheet', [
            'title'   => 'Daftar Hadir - ' . Election::displayName($e),
            'e'       => $e,
            'school'  => AttendanceService::school(),
            'classes' => $classes,
            'class'   => $class,
            'total'   => count($rows),
            'allTotal' => $class === '' ? count($rows) : count(AttendanceService::voters($eid)),
            'pages'   => $lay['pages'],
            'extra'   => $lay['extra'],
            'css'     => 'doc-land.css',
            'back'    => url($this->backPath()),
        ], 'doc');
    }

    /** Rekap kehadiran + hasil (hasil hanya setelah dibuka Kepala Sekolah). */
    public function recap(string $id): void
    {
        $e = $this->election($id);
        View::render('attendance/recap', [
            'title'  => 'Rekap - ' . Election::displayName($e),
            'e'      => $e,
            'school' => AttendanceService::school(),
            'recap'  => AttendanceService::recap($e),
            'css'    => 'doc-port.css',
            'back'   => url($this->backPath()),
        ], 'doc');
    }

    public function recapPdf(string $id): void
    {
        $e = $this->election($id);
        try {
            $body = ReportService::recapPdf($e);
        } catch (\Throwable $ex) {
            error_log('[recap] ' . $ex->getMessage());
            flash('error', 'Rekap PDF gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }
        AuditService::log('recap_exported', 'election', (string) $e['id'], 'Mengunduh rekap ' . $e['election_code']);

        session_write_close();
        header('Content-Type: application/pdf');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('rekap', $e, 'pdf') . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }

    private function backPath(): string
    {
        return in_array((string) (auth_user()['role'] ?? ''), ['super_admin', 'admin', 'kepala_sekolah'], true) ? '/reports' : '/dashboard';
    }
}
'@
$Files['app/Views/attendance/sheet.php'] = @'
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
'@
$Files['app/Views/attendance/recap.php'] = @'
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
'@
$Files['app/Views/layouts/doc.php'] = @'
<?php // NESTA-FASE41 - layout dokumen cetak (daftar hadir, rekap). CSS dari berkas, tanpa gaya sebaris (aman dari CSP). ?>
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Dokumen') ?></title>
<link rel="icon" type="image/png" href="<?= e(url('/assets/images/sora.png')) ?>">
<link href="<?= e(url('/assets/css/doc.css')) ?>?v=41" rel="stylesheet">
<link href="<?= e(url('/assets/css/' . ($css ?? 'doc-port.css'))) ?>?v=41" rel="stylesheet">
</head>
<body class="doc-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/doc.js')) ?>?v=41"></script>
</body>
</html>
'@
$Files['public/assets/css/doc.css'] = @'
/* NESTA-FASE41 - dasar dokumen cetak: toolbar layar, latar. Tanpa gaya sebaris (CSP). */
.doc-body { margin: 0; background: #4b5563; color: #000; font-family: Calibri, "Segoe UI", Arial, sans-serif; }
.toolbar {
  position: sticky; top: 0; z-index: 10; display: flex; flex-wrap: wrap; gap: 10px 14px; align-items: center;
  padding: 10px 16px; background: #111827; color: #e5e7eb; font-size: 14px; box-shadow: 0 2px 10px rgba(0, 0, 0, .4);
}
.tb-btn {
  display: inline-block; padding: 7px 14px; border: 1px solid #6b7280; border-radius: 8px; background: #1f2937; color: #f9fafb;
  font: inherit; text-decoration: none; cursor: pointer;
}
.tb-btn:hover { background: #374151; }
.tb-primary { background: #2563eb; border-color: #2563eb; font-weight: 600; }
.tb-primary:hover { background: #1d4ed8; }
.tb-form { display: flex; gap: 8px; align-items: center; margin: 0; }
.tb-form select { padding: 6px 8px; border-radius: 8px; border: 1px solid #6b7280; background: #1f2937; color: #f9fafb; font: inherit; }
.tb-hint { flex: 1 1 100%; font-size: 12.5px; color: #cbd5e1; }
.empty { margin: 24px auto; max-width: 560px; padding: 16px; border-radius: 10px; background: #fef3c7; color: #78350f; text-align: center; }
@media print {
  .no-print { display: none !important; }
  .doc-body { background: #fff; }
}
'@
$Files['public/assets/css/doc-land.css'] = @'
/* NESTA-FASE41 - Daftar Hadir: A4 landscape, bentuk formulir KPU */
@page { size: A4 landscape; margin: 0; }
.sheet {
  position: relative; box-sizing: border-box; width: 297mm; height: 210mm; margin: 14px auto; padding: 8mm 8mm 9mm;
  background: #fff; overflow: hidden; page-break-after: always; break-after: page;
  font-size: 10pt; -webkit-print-color-adjust: exact; print-color-adjust: exact;
}
.sheet:last-of-type { page-break-after: auto; break-after: auto; }
@media screen { .sheet { box-shadow: 0 6px 24px rgba(0, 0, 0, .5); } }
@media print { .sheet { margin: 0; } }
.sheet h1, .hd-form, .hd-stamp, .ident th, .att th, .sum .lbl, .sign { font-family: Cambria, Georgia, "Times New Roman", serif; }

/* ---- kop halaman pertama ---- */
.hd-top { display: flex; justify-content: space-between; align-items: flex-start; }
.hd-form { font-size: 10.5pt; font-weight: 700; line-height: 1.25; }
.hd-stamp { min-width: 46mm; padding: 1.2mm 3mm; border: .5mm solid #000; text-align: center; font-size: 9.5pt; font-weight: 700; line-height: 1.2; }
.hd-stamp small { font-size: 8pt; font-weight: 700; letter-spacing: .04em; }
.hd-mid { display: flex; align-items: center; gap: 6mm; margin: 2mm 0 1mm; }
.hd-logo { width: 24mm; height: 24mm; object-fit: contain; flex: 0 0 auto; }
.hd-title { flex: 1 1 auto; text-align: center; }
.hd-title h1 { margin: 0; font-size: 21pt; letter-spacing: .02em; }
.hd-sub1 { margin-top: 1mm; font-size: 11pt; font-weight: 700; }
.hd-sub2 { margin-top: .6mm; font-size: 8.5pt; font-weight: 700; }
.hd-note { flex: 0 0 82mm; box-sizing: border-box; padding: 1.5mm 3mm; border: .3mm solid #000; font-size: 7.2pt; line-height: 1.3; }
.hd-note ul { margin: .6mm 0 0; padding-left: 4mm; }
.ident { border-collapse: collapse; font-size: 10pt; font-weight: 700; }
.ident th { padding: .3mm 0; text-align: left; font-weight: 700; width: 38mm; }
.ident td { padding: .3mm 0; }
.hd-top-s { align-items: center; margin-bottom: 2mm; }
.ident-s { font-size: 9.5pt; }

/* ---- tabel ---- */
.att { width: 100%; margin-top: 1.5mm; border-collapse: collapse; table-layout: fixed; border: .35mm solid #000; }
.att col.c-no { width: 14mm; } .att col.c-nis { width: 38mm; } .att col.c-nama { width: 83mm; }
.att col.c-kelas { width: 30mm; } .att col.c-ket { width: 25mm; } .att col.c-s1 { width: 45.5mm; } .att col.c-s2 { width: 45.5mm; }
.att th, .att td { border: .25mm solid #000; padding: 0 1.6mm; vertical-align: middle; }
.att th { background: #d9d9d9; font-size: 8.5pt; font-weight: 700; text-align: center; }
.att tr.h1 th { height: 8.5mm; }
.att tr.h2 th { height: 4.2mm; padding: 0; font-size: 7.5pt; background: #bfbfbf; }
.att tr.row { height: 8mm; }
.att tr.row.r5 td { border-bottom: .5mm solid #000; }
.att td.no { text-align: center; }
.att td.nis { font-size: 9.5pt; white-space: nowrap; overflow: hidden; }
.att td.nama { font-size: 10pt; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.att td.kelas { text-align: center; font-size: 9.5pt; background: #efefef; white-space: nowrap; overflow: hidden; }
.att td.s { padding: 0; position: relative; }
.att td.s1 { border-right: none; }
.att td.s2 { border-left: none; }
.att .sn { position: absolute; left: 1mm; top: .6mm; font-size: 8.5pt; }
.att tr.sum { height: 8mm; }
.att tr.sum td { background: #d9d9d9; font-size: 9pt; text-align: center; }
.att tr.sum td.lbl { text-align: left; font-weight: 700; font-size: 9.5pt; letter-spacing: .01em; }
.att tr.sum td.dot { background: #fff; letter-spacing: .1em; }
.att tr.prev td { border-bottom: .5mm solid #000; }
.att tr.grand td.lbl { background: #bfbfbf; }

/* ---- penutup + nomor halaman ---- */
.closing { margin-top: 3mm; }
.sign { display: flex; justify-content: space-around; text-align: center; font-size: 9.5pt; line-height: 1.3; }
.sign .gap { display: block; height: 11mm; }
.pg { position: absolute; left: 0; right: 0; bottom: 3.5mm; text-align: center; font-size: 8pt; color: #555; }
'@
$Files['public/assets/css/doc-port.css'] = @'
/* NESTA-FASE41 - Rekap hasil: A4 portrait */
@page { size: A4 portrait; margin: 12mm; }
.rp {
  box-sizing: border-box; width: 210mm; margin: 14px auto; padding: 14mm 14mm 16mm; background: #fff; color: #111;
  font-size: 10pt; line-height: 1.3; -webkit-print-color-adjust: exact; print-color-adjust: exact;
}
@media screen { .rp { box-shadow: 0 6px 24px rgba(0, 0, 0, .5); } }
@media print { .rp { width: auto; margin: 0; padding: 0; box-shadow: none; } }
.rp h1, .rp h2, .rp .school, .rp th { font-family: Cambria, Georgia, "Times New Roman", serif; }
.kop { display: flex; align-items: center; gap: 5mm; padding-bottom: 3mm; border-bottom: .8mm double #1f3a5f; }
.kop img { width: 16mm; height: 16mm; object-fit: contain; }
.kop .school { font-size: 13pt; font-weight: 700; letter-spacing: .04em; color: #1f3a5f; }
.kop h1 { margin: .5mm 0; font-size: 15pt; }
.kop .meta { font-size: 9pt; color: #444; }
.rp h2 { margin: 4.5mm 0 1.5mm; font-size: 12pt; color: #1f3a5f; break-after: avoid; }
.rp table.t { width: 100%; border-collapse: collapse; }
.rp table.t th { background: #1f3a5f; color: #fff; padding: 1.4mm 2mm; font-size: 9pt; text-align: left; }
.rp table.t td { padding: .8mm 2mm; border-bottom: .25mm solid #c9ced6; font-size: 9.5pt; vertical-align: middle; }
.rp table.t .r { text-align: right; } .rp table.t .c { text-align: center; }
.rp table.t tr { break-inside: avoid; }
.rp table.uraian th, .rp table.uraian td { border: .25mm solid #444; }
.rp table.uraian th { background: #d9d9d9; color: #000; text-align: center; }
.rp table.uraian td.no { width: 12mm; text-align: center; }
.rp table.uraian td.num { width: 38mm; text-align: center; font-weight: 700; }
.bar { display: block; width: 100%; height: 3.2mm; }
.bar .bg { fill: #e5e7eb; } .bar .fg { fill: #2563eb; } .bar .win { fill: #16a34a; }
.cat { break-inside: avoid; margin-bottom: 2mm; }
.winner { margin: 0 0 2mm; padding: 1.5mm 3mm; border-left: 1.2mm solid #16a34a; background: #ecfdf3; font-size: 10pt; }
.winner.tie { border-color: #d97706; background: #fffbeb; }
tr.win td { font-weight: 700; background: #f4fbf7; }
.note { margin-top: 3mm; padding: 2mm 3mm; border: .25mm solid #c9ced6; background: #f8fafc; font-size: 9pt; color: #444; }
.closing { margin-top: 6mm; break-inside: avoid; }
.sign { display: flex; justify-content: space-between; text-align: center; font-size: 10pt; line-height: 1.35; }
.sign .gap { display: block; height: 11mm; }
.foot { margin-top: 3mm; font-size: 8pt; color: #666; text-align: center; }
'@
$Files['public/assets/js/doc.js'] = @'
// NESTA-FASE41 - tombol Cetak / Simpan PDF pada halaman dokumen
document.addEventListener('DOMContentLoaded', function () {
  Array.prototype.forEach.call(document.querySelectorAll('[data-print]'), function (b) {
    b.addEventListener('click', function () { window.print(); });
  });
  var sel = document.querySelector('[data-autosubmit]');
  if (sel) { sel.addEventListener('change', function () { sel.form.submit(); }); }
});
'@
$ReportBlock = @'
    /** NESTA-FASE41 - Rekap kehadiran + hasil (hasil hanya jika sudah "published"). */
    public static function recapPdf(array $e): string
    {
        $recap  = AttendanceService::recap($e);
        $school = AttendanceService::school();
        $ov     = $recap['overview'];
        $t      = $recap['tally'];
        $demo   = (int) ($e['is_demo'] ?? 0) === 1;

        $logo = '';
        $lf   = base_path('public/assets/images/sora.png');
        if (is_file($lf)) {
            $logo = '<img src="data:image/png;base64,' . base64_encode((string) file_get_contents($lf)) . '" width="52" height="52">';
        }
        $bar = static function (float $pct, bool $win = false): string {
            $w = max(0.5, min(100.0, $pct));
            return '<div class="barbg"><div class="' . ($win ? 'bar win' : 'bar') . '" style="width:' . $w . '%"></div></div>';
        };

        $h  = '<table width="100%" class="kop2"><tr><td width="60">' . $logo . '</td><td>';
        if ($school['name'] !== '') {
            $h .= '<div class="school">' . e(mb_strtoupper($school['name'])) . '</div>';
        }
        $h .= '<div class="title">REKAPITULASI ' . ($demo ? 'HASIL PEMILIHAN DEMO' : 'HASIL PEMILIHAN') . '</div>'
            . '<div><b>' . e(\App\Models\Election::displayName($e)) . '</b> <span class="muted">(' . e((string) $e['election_code']) . ')</span></div>'
            . '<div class="muted">Jadwal: ' . e(AttendanceService::dateId((string) $e['start_at'])) . ' s/d ' . e(AttendanceService::dateId((string) $e['end_at']))
            . ' &middot; Status: ' . e((string) $ov['status_label']) . '</div></td></tr></table>';

        $h .= '<h2>I. Rekapitulasi Kehadiran Pemilih</h2><table class="t u"><thead><tr><th class="c" width="8%">NO</th><th class="c">URAIAN</th><th class="c" width="22%">JUMLAH</th></tr></thead><tbody>'
            . '<tr><td class="c">1</td><td>Jumlah seluruh pemilih terdaftar (aktif)</td><td class="c"><b>' . (int) $ov['active'] . '</b></td></tr>'
            . '<tr><td class="c">2</td><td>Jumlah pemilih yang hadir dan menggunakan hak pilih</td><td class="c"><b>' . (int) $ov['voted'] . '</b></td></tr>'
            . '<tr><td class="c">3</td><td>Jumlah pemilih yang tidak hadir</td><td class="c"><b>' . (int) $ov['not_voted'] . '</b></td></tr>'
            . '<tr><td class="c">4</td><td>Persentase kehadiran</td><td class="c"><b>' . e((string) $ov['pct']) . '%</b></td></tr></tbody></table>';

        $h .= '<h2>Kehadiran per Kelas / Status</h2><table class="t"><thead><tr><th>Kelas / Status</th><th class="r">Terdaftar</th><th class="r">Hadir</th><th class="r">Tidak hadir</th><th class="r">%</th><th width="30%">Grafik</th></tr></thead><tbody>';
        foreach ($ov['classes'] as $c) {
            $h .= '<tr><td>' . e((string) $c['name']) . '</td><td class="r">' . (int) $c['total'] . '</td><td class="r">' . (int) $c['voted']
                . '</td><td class="r">' . ((int) $c['total'] - (int) $c['voted']) . '</td><td class="r">' . e((string) $c['pct']) . '</td><td>' . $bar((float) $c['pct']) . '</td></tr>';
        }
        $h .= '</tbody></table>';

        $h .= '<h2>II. Rekapitulasi Hasil Pemilihan</h2>';
        if (!$recap['published'] || $t === null) {
            $h .= '<div class="box">Hasil pemilihan belum dibuka oleh Kepala Sekolah, sehingga perolehan suara belum ditampilkan.</div>';
        } else {
            $h .= '<div class="box">Hasil dibuka: <b>' . e(AttendanceService::dateId($recap['opened_at'])) . '</b> &middot; Pemilih yang memilih: <b>' . (int) $t['voted']
                . '</b> dari <b>' . (int) $t['active'] . '</b> pemilih aktif (<b>' . e((string) $t['pct']) . '%</b>)</div>';
            foreach ($t['categories'] as $c) {
                $h .= '<h2>' . e((string) $c['name']) . ' <span class="muted">(' . (int) $c['total'] . ' suara sah)</span></h2>';
                if ((int) $c['total'] === 0) {
                    $h .= '<div class="box">Belum ada suara masuk di kategori ini.</div>';
                } elseif ($c['tie']) {
                    $h .= '<div class="box"><b>SERI:</b> ' . e(implode(' / ', $c['winner_names'])) . '</div>';
                } else {
                    $h .= '<div class="box"><b>PEMENANG:</b> ' . e((string) $c['winner_names'][0]) . '</div>';
                }
                $h .= '<table class="t"><thead><tr><th class="c" width="8%">No.</th><th>Calon</th><th class="r" width="10%">Suara</th><th class="r" width="9%">%</th><th width="30%">Grafik</th></tr></thead><tbody>';
                foreach ($c['options'] as $o) {
                    $h .= '<tr class="' . ($o['winner'] ? 'win' : '') . '"><td class="c">' . (int) $o['number'] . '</td><td>' . e((string) $o['name'])
                        . '</td><td class="r">' . (int) $o['votes'] . '</td><td class="r">' . e((string) $o['pct']) . '</td><td>' . $bar((float) $o['pct'], (bool) $o['winner']) . '</td></tr>';
                }
                $h .= '</tbody></table>';
            }
        }

        $city = $school['city'] !== '' ? $school['city'] : '................................';
        $h .= '<table class="sign" width="100%"><tr>'
            . '<td>Mengetahui,<br>Kepala Sekolah<br><br><br><br><b>' . ($school['principal'] !== '' ? e($school['principal']) : '(................................)') . '</b></td>'
            . '<td>' . e($city) . ', ' . e(AttendanceService::dateId(date('Y-m-d'))) . '<br>Ketua Panitia Pemilihan<br><br><br><br><b>'
            . ($school['chair'] !== '' ? e($school['chair']) : '(................................)') . '</b></td></tr></table>';
        $h .= '<div class="note">' . ($demo
            ? 'Pemilihan DEMO: suara dihasilkan acak oleh sistem, bukan hasil pemungutan suara sebenarnya.'
            : 'Suara bersifat rahasia. Sistem tidak menyimpan identitas pemilih pada data suara.') . '</div>';

        $css = self::CSS . '.kop2{border-bottom:2px solid #1f4e94;margin-bottom:10px;} .kop2 .school{font-size:11px;font-weight:bold;letter-spacing:1px;color:#1f4e94;}'
            . '.kop2 .title{font-size:15px;font-weight:bold;margin-top:2px;} table.u td,table.u th{border:1px solid #444;} table.u th{background:#d9d9d9;color:#000;text-align:center;}'
            . '.bar.win{background:#16a34a;} tr.win td{background:#f4fbf7;font-weight:bold;} h2{page-break-after:avoid;}';
        return self::pdf('<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . $css . '</style></head><body>' . $h . '</body></html>');
    }
'@

try {
    Write-Host ''
    Write-Host '  =====================================================' -ForegroundColor DarkYellow
    Write-Host '   NESTA E-VOTING - FASE 41 : DAFTAR HADIR dan REKAP' -ForegroundColor Yellow
    Write-Host '  =====================================================' -ForegroundColor DarkYellow

    Show-Step 1 'Mencari folder project'
    $cands = New-Object System.Collections.ArrayList
    if ($ProjectName) { [void]$cands.Add((Join-Path $BasePath $ProjectName)) }
    [void]$cands.Add($PSScriptRoot)
    [void]$cands.Add((Split-Path $PSScriptRoot -Parent))
    foreach ($n in @('sora', 'nesta-evoting', 'sora-v1')) { [void]$cands.Add((Join-Path $BasePath $n)) }
    $ProjectRoot = $null
    foreach ($c in $cands) {
        if ($c -and (Test-Path (Join-Path $c 'app\Services\ReportService.php'))) { $ProjectRoot = (Resolve-Path $c).Path; break }
    }
    if (-not $ProjectRoot) {
        throw ('Folder project tidak ditemukan. Jalankan dengan -ProjectName <nama folder> (di dalam ' + $BasePath + '), atau taruh skrip ini di folder project.')
    }
    Say-Ok ('Project: ' + $ProjectRoot)
    $Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase41-' + $Stamp)
    if (-not $PhpPath) { $PhpPath = Find-Tool 'php' @('C:\laragon\bin\php\php-8*\php.exe', 'C:\laragon\bin\php\*\php.exe') }
    if ($PhpPath) { Say-Ok ('PHP: ' + $PhpPath) } else { Say-Warn 'php.exe tidak ditemukan, pemeriksaan sintaks dilewati.' }

    Show-Step 2 'Menulis file baru'
    $notes = @{
        'app/Services/AttendanceService.php'       = 'data daftar hadir dan rekap'
        'app/Controllers/AttendanceController.php' = 'halaman daftar hadir, rekap, unduh PDF'
        'app/Views/attendance/sheet.php'           = 'tampilan daftar hadir (formulir KPU)'
        'app/Views/attendance/recap.php'           = 'tampilan rekap + grafik'
        'app/Views/layouts/doc.php'                = 'layout dokumen cetak'
        'public/assets/css/doc.css'                = 'gaya dasar dokumen'
        'public/assets/css/doc-land.css'           = 'gaya daftar hadir (A4 landscape)'
        'public/assets/css/doc-port.css'           = 'gaya rekap (A4 portrait)'
        'public/assets/js/doc.js'                  = 'tombol cetak'
    }
    foreach ($k in @($Files.Keys | Sort-Object)) { Write-NewFile $k $Files[$k] $notes[$k] }

    Show-Step 3 'Mengubah file yang sudah ada'

    Update-ProjectFile 'routes/web.php' {
        param($t)
        if ($t.Contains('AttendanceController')) { return $t }
        $rx = "(?m)^([ \t]*\['GET',\s*'/reports/\{id\}/results\.pdf')"
        if ($t -notmatch $rx) { Say-Warn "routes/web.php: baris '/reports/{id}/results.pdf' tidak ditemukan. Tambahkan 3 rute Fase 41 secara manual."; return $t }
        $add = "    // ---- Fase 41: daftar hadir (cetak) dan rekap hasil ----`n" +
               "    ['GET',  '/elections/{id}/attendance', 'AttendanceController@sheet',    ['auth', 'role:super_admin,admin']],`n" +
               "    ['GET',  '/elections/{id}/recap',      'AttendanceController@recap',    ['auth', 'role:super_admin,admin,kepala_sekolah']],`n" +
               "    ['GET',  '/elections/{id}/recap.pdf',  'AttendanceController@recapPdf', ['auth', 'role:super_admin,admin,kepala_sekolah']],`n"
        return ([regex]::new($rx)).Replace($t, ($add.Replace('$', '$$') + '$1'), 1)
    } '3 rute baru'

    Update-ProjectFile 'app/Services/ReportService.php' {
        param($t)
        if ($t.Contains('function recapPdf')) { return $t }
        $rx = '(?m)^(    // -{20,}\n    //  Excel)'
        if ($t -notmatch $rx) { Say-Warn 'ReportService.php: penanda "// Excel" tidak ditemukan. recapPdf BELUM terpasang (Unduh PDF rekap tidak jalan).'; return $t }
        $blk = (($ReportBlock -replace "`r`n", "`n").TrimEnd("`n")) + "`n`n"
        return ([regex]::new($rx)).Replace($t, ($blk.Replace('$', '$$') + '$1'), 1)
    } 'tambah recapPdf (PDF rekap)'

    Update-ProjectFile 'app/Views/reports/index.php' {
        param($t)
        if ($t.Contains('NESTA-FASE41')) { return $t }
        $a = '<th>Berita acara</th>'
        if (-not $t.Contains($a)) { Say-Warn 'reports/index.php: kolom "Berita acara" tidak ditemukan, tombol di halaman Laporan dilewati.'; return $t }
        $rx = '(?s)(/minutes\.pdf.{0,80}?PDF</a>.{0,200}?Belum dibuka</span>.{0,60}?<\?php endif; \?>\s*</td>\n)'
        if ($t -notmatch $rx) { Say-Warn 'reports/index.php: sel Berita acara tidak ditemukan, tombol di halaman Laporan dilewati.'; return $t }
        $t = $t.Replace($a, $a + "`n          <?php if (`$isAdmin): ?><th>Daftar hadir</th><?php endif; ?>`n          <th>Rekap</th>")
        $t = $t.Replace('colspan="6"', 'colspan="8"')
        $add = "          <?php if (`$isAdmin): // NESTA-FASE41 ?>`n" +
               "            <td class=`"text-nowrap`"><a class=`"btn btn-sm btn-outline-light`" href=`"<?= e(url('/elections/' . `$id . '/attendance')) ?>`" target=`"_blank`" rel=`"noopener`">Cetak</a></td>`n" +
               "          <?php endif; ?>`n" +
               "          <td class=`"text-nowrap`">`n" +
               "            <a class=`"btn btn-sm btn-outline-light`" href=`"<?= e(url('/elections/' . `$id . '/recap')) ?>`" target=`"_blank`" rel=`"noopener`">Lihat</a>`n" +
               "            <a class=`"btn btn-sm btn-outline-light`" href=`"<?= e(url('/elections/' . `$id . '/recap.pdf')) ?>`">PDF</a>`n" +
               "          </td>`n"
        return ([regex]::new($rx)).Replace($t, ('$1' + $add.Replace('$', '$$')), 1)
    } 'kolom Daftar hadir dan Rekap'

    Update-ProjectFile 'app/Views/elections/show.php' {
        param($t)
        if ($t.Contains('/attendance')) { return $t }
        $rx = "(?m)^([ \t]*<a class=`"btn btn-sm btn-outline-light`" href=`"<\?= e\(url\('/reports'\)\) \?>`">Laporan</a>\n)"
        if ($t -notmatch $rx) { Say-Warn 'elections/show.php: tombol "Laporan" tidak ditemukan, tombol Daftar Hadir / Rekap dilewati (tetap bisa dibuka dari menu Laporan).'; return $t }
        $add = "      <a class=`"btn btn-sm btn-outline-light`" href=`"<?= e(url('/elections/' . `$id . '/attendance')) ?>`" target=`"_blank`" rel=`"noopener`">Daftar Hadir</a>`n" +
               "      <a class=`"btn btn-sm btn-outline-light`" href=`"<?= e(url('/elections/' . `$id . '/recap')) ?>`" target=`"_blank`" rel=`"noopener`">Rekap</a>`n"
        return ([regex]::new($rx)).Replace($t, ('$1' + $add.Replace('$', '$$')), 1)
    } 'tombol Daftar Hadir dan Rekap'

    if ($script:Backed.Count -gt 0) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    Show-Step 4 'Memeriksa hasil'
    $bad = $false
    if ($PhpPath) {
        $chk = @('routes/web.php', 'app/Services/ReportService.php', 'app/Views/reports/index.php', 'app/Views/elections/show.php') + @($Files.Keys | Where-Object { $_ -like '*.php' })
        foreach ($r in $chk) {
            $f = Join-Path $ProjectRoot ($r -replace '/', '\')
            if (-not (Test-Path $f)) { continue }
            $o = & $PhpPath -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Say-Ok ($r + ' sintaks baik') } else { $bad = $true; Say-Warn ($r + ' sintaks bermasalah: ' + ($o -join ' ')) }
        }
    }
    $node = Find-Tool 'node' @('C:\laragon\bin\nodejs\*\node.exe')
    if ($node) {
        & $node --check (Join-Path $ProjectRoot 'public\assets\js\doc.js') 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Say-Ok 'doc.js bebas kesalahan sintaks' } else { $bad = $true; Say-Warn 'doc.js bermasalah sintaks.' }
    }
    foreach ($c in @(
        @('routes/web.php',                 'AttendanceController@sheet', 'rute daftar hadir'),
        @('app/Services/ReportService.php', 'function recapPdf',          'PDF rekap'),
        @('app/Views/reports/index.php',    '/attendance',                'tombol di halaman Laporan'),
        @('app/Views/elections/show.php',   '/attendance',                'tombol di halaman pemilihan')
    )) {
        $f = Join-Path $ProjectRoot ($c[0] -replace '/', '\')
        if ((Test-Path $f) -and (Read-Text $f).Contains($c[1])) { Say-Ok ($c[2] + ' : terpasang') } else { Say-Warn ($c[2] + ' : BELUM terpasang') }
    }

    $rs = New-RestoreScript
    Say-Ok ('Skrip pembatalan: ' + $rs)
    Write-Host ''
    if ($bad) {
        Write-Host '  Ada file bermasalah. Jalankan RESTORE-FASE41.ps1 lalu kirim pesan [!] di atas.' -ForegroundColor Red
    } else {
        Write-Host ('  FASE 41 SELESAI (' + $script:Changed + ' file ditulis/diubah).') -ForegroundColor Green
        Write-Host '  Langkah berikutnya:'
        Write-Host '   1. Laragon: Stop lalu Start All (agar PHP memuat kode baru).'
        Write-Host '   2. Menu Laporan: kolom "Daftar hadir" (Cetak) dan "Rekap" (Lihat / PDF). Juga ada di halaman pemilihan.'
        Write-Host '   3. Daftar hadir: di dialog cetak pilih Simpan sebagai PDF, A4, Landscape, margin Tidak ada, skala 100%.'
        Write-Host '   4. Isi Nama sekolah, Kota, Kepala Sekolah, Ketua Panitia di menu Tampilan agar tercetak di kop dan tanda tangan.'
    }
    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
