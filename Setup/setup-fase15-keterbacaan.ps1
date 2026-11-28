<#
.SYNOPSIS
    NESTA E-VOTING - Fase 15: Tulisan Terbaca di Semua Halaman + Kartu Monitoring Bisa Diklik

.DESCRIPTION
    1. Semua halaman: panel dibuat lebih gelap, latar gambar diredupkan, warna tulisan abu-abu dicerahkan,
       kolom isian dibuat gelap solid, tulisan di atas gambar diberi bayangan tipis.
       Dilakukan lewat SATU file CSS baru (readable.css) yang dimuat otomatis di semua halaman.
    2. Halaman Monitoring: kartu "Pemilih aktif", "Sudah memilih", "Belum memilih" bisa diklik.
         - Pemilih aktif / Sudah memilih -> halaman baru "Daftar Pemilih" (cari, saring per kelas)
         - Belum memilih                 -> halaman "Belum Memilih" yang sudah ada (Fase 12)
       Nama kelas di tabel "Per kelas" juga bisa diklik.
       Halaman daftar hanya menunjukkan SUDAH / BELUM memilih. Tidak pernah menunjukkan pilihan siapa pun
       dan tidak menunjukkan jam memilih.

    TIDAK ADA perubahan database.
    File lama yang diganti dicadangkan dulu ke storage\cache\backup-fase15-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase15-keterbacaan.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$DbUser      = 'root',
    [string]$DbPass      = '',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$NoAnimation,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 15' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-5])'
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN DAN FUNGSI BANTU
# =====================================================================
function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}
function Show-Box { param([string[]]$Lines,[ConsoleColor]$Color='Green')
    $w = ($Lines | Measure-Object -Property Length -Maximum).Maximum + 4
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
    foreach ($l in $Lines) { Write-Host ('  |  ' + $l.PadRight($w - 2) + '|') -ForegroundColor $Color }
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
}
function Find-Tool { param([string]$Name,[string[]]$Patterns)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    foreach ($p in $Patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}
function Invoke-Native { param([string]$Exe,[string[]]$Arguments)
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $out = & $Exe @Arguments 2>&1 | ForEach-Object { "$_" }
        return [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n") }
    }
    finally { $ErrorActionPreference = $old }
}
function Get-HttpStatus { param([string]$Url)
    try {
        $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop
        return [int]$r.StatusCode
    }
    catch {
        try { return [int]$_.Exception.Response.StatusCode } catch { return 0 }
    }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase15-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
}
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        if (-not (($old -match $MARK_RE) -or $Force)) {
            Write-Host ('  [=] {0}  (sudah Anda ubah sendiri, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak diganti. Gunakan -Force jika ingin diganti (file lama dicadangkan).")
            return
        }
        if (($old -replace "`r`n", "`n") -eq $c) {
            Write-Host ('  [=] {0}  (sudah sama)' -f $Rel) -ForegroundColor DarkGray
            [void]$script:Written.Add($full); return
        }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host ('  [~] {0}  (DIGANTI)' -f $Rel) -ForegroundColor Yellow
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIGANTI'; Rel = $Rel; Note = $Note })
    }
    else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host ('  [+] {0}  (baru)' -f $Rel) -ForegroundColor Green
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'BARU'; Rel = $Rel; Note = $Note })
    }
    [void]$script:Written.Add($full)
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) {
        Say-Warn ($Rel + ' sudah Anda ubah sendiri, tidak ditambal. Gunakan -Force untuk memaksa.'); return
    }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if ($text.Contains($newN)) {
        Write-Host ('  [=] {0}  (tambalan sudah terpasang)' -f $Rel) -ForegroundColor DarkGray
        [void]$script:Written.Add($full); return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn ($Rel + ': bagian yang akan diganti ditemukan ' + $ms.Count + ' kali (harus 1). Dilewati, kirim pesan ini ke saya.'); return }
        $m = $ms[0]
        $text = $text.Substring(0, $m.Index) + $newN + $text.Substring($m.Index + $m.Length)
    }
    else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn ($Rel + ': bagian yang akan diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya.'); return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('  [~] {0}  (DITAMBAL)' -f $Rel) -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
}

# =====================================================================
#  ISI FILE
# =====================================================================

$A_ReadableCss = @'
/* NESTA-FASE15 - tulisan terbaca di semua halaman.
   File ini dimuat PALING AKHIR sehingga menimpa warna lama. Tanpa style="" di HTML karena diblokir CSP.

   Cara mengatur:
   --nesta-dim   : keredupan gambar latar (0 = tidak diredupkan, .7 = sangat gelap)
   --nesta-panel : warna panel/kotak tempat tulisan berada
*/
:root {
  --nesta-dim: .40;
  --nesta-panel: rgba(8, 13, 30, .86);
  --nesta-soft: #d5deef;      /* pengganti abu-abu redup */
  --nesta-strong: #f1f5f9;    /* tulisan utama */
}

/* 1. Gambar latar diredupkan lewat lapisan tipis di belakang semua isi halaman */
body:not(.stage-body):not(.print-body)::before {
  content: ''; position: fixed; inset: 0; z-index: -1; pointer-events: none;
  background: rgba(4, 7, 20, var(--nesta-dim));
}

/* 2. Panel/kotak: gelap hampir solid, bukan kaca transparan */
.glass { background: var(--nesta-panel); border-color: rgba(255, 255, 255, .18); }
.navbar-nesta { background: rgba(7, 11, 25, .92); }
.vote-top { background: rgba(7, 11, 25, .85); }
.tile { background: linear-gradient(150deg, rgba(10, 16, 36, .92), rgba(10, 16, 36, .82)); }
.bd-panel { background: rgba(7, 11, 25, .88); }

/* 3. Warna tulisan abu-abu dicerahkan */
.text-secondary, .text-body-secondary, .text-muted,
.form-text:not(.text-warning) { color: var(--nesta-soft) !important; }
.form-label, .form-check-label, label { color: var(--nesta-strong); }
.table-nesta { --bs-table-color: var(--nesta-strong); }
.table-nesta thead th { color: #cbd5e1; }
.stat-label { color: #e2e8f0; }
.stat-hint, .el-meta, .side-empty, .act-desc, .act-time, .steps span, .side-title { color: #cbd5e1; }
.tile-desc, .dash-sub { color: #dbe4f5; }
.brand-sub, .vote-tag, .brand-school { color: #dbe4f5; }
.foot-note, .cat-sub, .ballot-voter-label, .pend-chip-of { color: #cbd5e1; }
.stage-sub, .count-label { color: #cbd5e1; }

/* 4. Papan Kepala Sekolah */
.bd-meta, .bd-desc, .bd-cat-head span, .bd-empty, .bd-timer-label, .bd-side-title, .bd-ring-sub,
.bd-stat-l, .bd-cls, .bd-class-row, .bd-updated, .bd-bar-label, .bd-credit { color: #dbe4f5; }

/* 5. Kolom isian: gelap solid dengan tulisan putih */
.form-control:not(.form-control-color), .form-select {
  background-color: rgba(8, 13, 30, .9); border-color: rgba(255, 255, 255, .3); color: #fff;
}
.form-control:not(.form-control-color):focus, .form-select:focus { background-color: rgba(8, 13, 30, .96); color: #fff; }
.form-control::placeholder { color: #a9b8d6; opacity: 1; }
.pend-chip { background: rgba(8, 13, 30, .85); }

/* 6. Tulisan yang berada langsung di atas gambar diberi bayangan tipis */
.app-body main, .vote-body main, .auth-body main, .board-body {
  text-shadow: 0 1px 2px rgba(0, 0, 0, .75), 0 0 8px rgba(0, 0, 0, .45);
}
.btn, input, select, textarea, code, .badge, .vcard, .vcard * { text-shadow: none; }

/* Tautan (contoh: "Kembali ke ...") dibuat lebih terang */
.app-body main a:not(.btn):not(.tile):not(.stat-card):not(.stat-link):not(.el-item):not(.menu-link):not(.pend-chip):not(.nav-link),
.vote-body main a:not(.btn) { color: #8fd3ff; }

/* Footer */
.app-foot { color: #dbe4f5; text-shadow: 0 1px 3px rgba(0, 0, 0, .9); }
.app-foot-fixed { opacity: 1; }

/* 7. Kartu angka di Monitoring yang bisa diklik */
a.stat-link { display: block; color: inherit; text-decoration: none; cursor: pointer;
  transition: transform .15s ease, border-color .15s ease, box-shadow .15s ease; }
a.stat-link:hover, a.stat-link:focus-visible {
  border-color: #38bdf8; transform: translateY(-2px); outline: none; box-shadow: 0 0 0 3px rgba(56, 189, 248, .25);
}
.stat-open { margin-top: 6px; font-size: .72rem; color: #7dd3fc; }
a.mon-link { color: #8fd3ff; text-decoration: none; }
a.mon-link:hover { text-decoration: underline; }

@media print {
  body::before { display: none !important; }
  * { text-shadow: none !important; }
}
@media (prefers-reduced-motion: reduce) { a.stat-link { transition: none; } a.stat-link:hover { transform: none; } }
'@

$F_ParticipantService = @'
<?php
// NESTA-FASE15
declare(strict_types=1);

namespace App\Services;

/**
 * Daftar pemilih per pemilihan untuk halaman Monitoring.
 * Hanya memakai status SUDAH / BELUM memilih (tabel voter_participation).
 * Tidak menyentuh tabel votes dan tidak menampilkan jam memilih.
 */
final class ParticipantService
{
    private const VOTED  = 'EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';
    private const HAS_QR = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';

    /** @return array{active:int,voted:int,pending:int} */
    public static function counts(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT COALESCE(SUM(v.is_active = 1), 0) AS active_total,
                    COALESCE(SUM(' . self::VOTED . '), 0) AS voted,
                    COALESCE(SUM(v.is_active = 1 AND NOT ' . self::VOTED . '), 0) AS pending
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e'
        );
        $st->execute(['e' => $electionId]);
        $r = $st->fetch() ?: [];
        return [
            'active'  => (int) ($r['active_total'] ?? 0),
            'voted'   => (int) ($r['voted'] ?? 0),
            'pending' => (int) ($r['pending'] ?? 0),
        ];
    }

    /** @return string[] nama kelas yang ada di pemilihan ini */
    public static function classNames(int $electionId): array
    {
        $none = db()->quote(PendingService::NO_CLASS);
        $st = db()->prepare(
            "SELECT DISTINCT COALESCE(NULLIF(v.class_name, ''), {$none}) AS cname
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e ORDER BY cname"
        );
        $st->execute(['e' => $electionId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** @param string $filter active | voted */
    public static function rows(int $electionId, string $filter, string $q, string $class, int $limit): array
    {
        $w = ['ev.election_id = :e'];
        $p = ['e' => $electionId];
        if ($filter === 'voted') {
            $w[] = self::VOTED;
        } else {
            $w[] = 'v.is_active = 1';
        }
        if ($q !== '') {
            $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            if ($class === PendingService::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name, v.is_active,
                    ' . self::VOTED . ' AS has_voted, ' . self::HAS_QR . ' AS has_qr
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($p);
        return $st->fetchAll();
    }
}
'@

$F_ParticipantController = @'
<?php
// NESTA-FASE15
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\ParticipantService;

/** Daftar pemilih dari halaman Monitoring (Super Admin dan Admin/Panitia; diatur di routes/web.php). */
final class ParticipantController
{
    public function show(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        $eid = (int) $e['id'];

        $f = self::get('f', 10);
        if ($f === 'pending') {
            redirect('/elections/' . $eid . '/pending');
        }
        if (!in_array($f, ['active', 'voted'], true)) {
            $f = 'active';
        }
        $q     = self::get('q', 100);
        $class = self::get('class', 30);
        $names = ParticipantService::classNames($eid);
        if ($class !== '' && !in_array($class, $names, true)) {
            $class = '';
        }

        View::render('monitor/list', [
            'title'   => 'Daftar Pemilih',
            'e'       => $e,
            'f'       => $f,
            'q'       => $q,
            'class'   => $class,
            'names'   => $names,
            'counts'  => ParticipantService::counts($eid),
            'rows'    => ParticipantService::rows($eid, $f, $q, $class, 2000),
        ], 'main');
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }
}
'@

$V_MonitorList = @'
<?php // NESTA-FASE15
$id   = (int) $e['id'];
$base = '/elections/' . $id . '/participants';
$qs   = static function (array $p): string {
    $p = array_filter($p, static fn($v) => $v !== '');
    return $p ? '?' . http_build_query($p) : '';
};
$title2 = $f === 'voted' ? 'Pemilih yang Sudah Memilih' : 'Semua Pemilih Aktif';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3 d-flex flex-wrap gap-3 small">
  <a href="<?= e(url('/elections/' . $id . '/monitor')) ?>">&larr; Kembali ke Monitoring</a>
  <a href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
</div>

<div class="mb-3">
  <h2 class="h3 mb-1"><?= e($title2) ?></h2>
  <p class="text-secondary mb-0">
    <?= e($e['election_name']) ?> &middot;
    <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
    &middot; <span class="small">Diperbarui otomatis tiap 30 detik</span>
  </p>
</div>

<div class="glass p-3 mb-3">
  <div class="pend-chips">
    <a class="pend-chip<?= $f === 'active' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => 'active'])) ?>">Pemilih aktif <strong><?= (int) $counts['active'] ?></strong></a>
    <a class="pend-chip<?= $f === 'voted' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => 'voted'])) ?>">Sudah memilih <strong><?= (int) $counts['voted'] ?></strong></a>
    <a class="pend-chip" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum memilih <strong><?= (int) $counts['pending'] ?></strong></a>
  </div>
</div>

<?php if ($names): ?>
<div class="glass p-3 mb-3">
  <div class="small text-secondary mb-2">Saring per kelas</div>
  <div class="pend-chips">
    <a class="pend-chip<?= $class === '' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => $f, 'q' => $q])) ?>">Semua kelas</a>
    <?php foreach ($names as $n): ?>
      <a class="pend-chip<?= $class === $n ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['f' => $f, 'q' => $q, 'class' => $n])) ?>"><?= e($n) ?></a>
    <?php endforeach; ?>
  </div>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url($base)) ?>" class="row g-2 align-items-center">
    <input type="hidden" name="f" value="<?= e($f) ?>">
    <?php if ($class !== ''): ?><input type="hidden" name="class" value="<?= e($class) ?>"><?php endif; ?>
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NIS">
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url($base) . $qs(['f' => $f])) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3" data-autorefresh="30000">
  <div class="small text-secondary mb-2 px-1"><?= count($rows) ?> pemilih ditampilkan<?= $class !== '' ? ' (kelas ' . e($class) . ')' : '' ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th class="text-center">No.</th><th>NIS</th><th>Nama</th><th>Kelas</th><th>Status</th><th>QR Code</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Tidak ada data yang cocok.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $i => $r): ?>
        <tr>
          <td class="text-center text-secondary"><?= $i + 1 ?></td>
          <td><code><?= e($r['student_number']) ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ((int) $r['has_voted'] === 1): ?><span class="badge text-bg-primary">Sudah memilih</span>
            <?php elseif ((int) $r['is_active'] === 1): ?><span class="badge text-bg-warning">Belum memilih</span>
            <?php else: ?><span class="badge text-bg-secondary">Nonaktif</span><?php endif; ?>
          </td>
          <td>
            <?php if ((int) $r['has_qr'] === 1): ?><span class="badge text-bg-success">QR aktif</span>
            <?php else: ?><span class="badge text-bg-secondary">Belum ada QR</span><?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">Halaman ini hanya menunjukkan sudah atau belum memilih. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.</p>

<script src="<?= e(url('/assets/js/pending.js')) ?>"></script>
'@

$V_MonitorShow = @'
<?php // NESTA-FASE15
$id   = (int) $e['id'];
$list = url('/elections/' . $id . '/participants');
$pend = url('/elections/' . $id . '/pending');
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/vote.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Monitoring Partisipasi</h2>
    <p class="text-secondary mb-0">
      <?= e($e['election_name']) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>" data-bind="status_label"><?= e($d['status_label']) ?></span>
      &middot; <span class="small">Diperbarui <span data-bind="updated"><?= e($d['updated']) ?></span> (otomatis tiap 10 detik)</span>
    </p>
  </div>
</div>

<div id="monitor" data-url="<?= e(url('/elections/' . $id . '/monitor.json')) ?>" data-list="<?= e($list) ?>">
  <div class="row g-3 mb-3">
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($list . '?f=active') ?>">
        <div class="stat-value" data-bind="active"><?= (int) $d['active'] ?></div>
        <div class="stat-label">Pemilih aktif</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($list . '?f=voted') ?>">
        <div class="stat-value" data-bind="voted"><?= (int) $d['voted'] ?></div>
        <div class="stat-label">Sudah memilih</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <a class="glass stat-tile stat-link h-100" href="<?= e($pend) ?>">
        <div class="stat-value" data-bind="not_voted"><?= (int) $d['not_voted'] ?></div>
        <div class="stat-label">Belum memilih</div>
        <div class="stat-open">Klik untuk lihat daftar &rarr;</div>
      </a>
    </div>
    <div class="col-6 col-lg-3">
      <div class="glass stat-tile h-100">
        <div class="stat-value"><span data-bind="pct"><?= e((string) $d['pct']) ?></span>%</div>
        <div class="stat-label">Partisipasi</div>
      </div>
    </div>
  </div>

  <div class="glass p-3 mb-3">
    <progress id="mon-bar" class="monitor-progress" max="100" value="<?= e((string) $d['pct']) ?>"></progress>
  </div>

  <div class="row g-3">
    <div class="col-lg-7">
      <div class="glass p-3 h-100">
        <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
          <h3 class="h5 mb-0">Per kelas <span class="small text-secondary">(klik nama kelas untuk melihat daftarnya)</span></h3>
          <a class="btn btn-sm btn-nesta" href="<?= e($pend) ?>">Daftar yang belum memilih (<span data-bind="not_voted"><?= (int) $d['not_voted'] ?></span>)</a>
        </div>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-0">
            <thead><tr><th>Kelas</th><th class="text-end">Memilih</th><th class="text-end">Total</th><th class="text-end">%</th></tr></thead>
            <tbody id="mon-classes">
            <?php if (!$d['classes']): ?>
              <tr><td colspan="4" class="text-center text-secondary py-3">Belum ada pemilih.</td></tr>
            <?php endif; ?>
            <?php foreach ($d['classes'] as $c): ?>
              <tr>
                <td><a class="mon-link" href="<?= e($list . '?f=active&class=' . rawurlencode((string) $c['name'])) ?>"><?= e($c['name']) ?></a></td>
                <td class="text-end"><?= (int) $c['voted'] ?></td><td class="text-end"><?= (int) $c['total'] ?></td><td class="text-end"><?= e((string) $c['pct']) ?></td>
              </tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    <div class="col-lg-5">
      <div class="glass p-3 h-100">
        <h3 class="h5 mb-1">Pemeriksaan konsistensi</h3>
        <p class="small text-secondary">Jumlah surat suara yang masuk di tiap kategori harus sama dengan jumlah pemilih yang sudah memilih.</p>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-2">
            <thead><tr><th>Kategori</th><th class="text-end">Suara masuk</th><th class="text-end">Cocok</th></tr></thead>
            <tbody id="mon-cats">
            <?php foreach ($d['categories'] as $c): ?>
              <tr><td><?= e($c['name']) ?></td><td class="text-end"><?= (int) $c['count'] ?></td><td class="text-end"><?= $c['ok'] ? '&#10003;' : '&#10007;' ?></td></tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
        <div id="mon-integrity" class="alert <?= $d['consistent'] ? 'alert-success' : 'alert-danger' ?> py-2 mb-0" role="status">
          <?= $d['consistent'] ? 'Konsisten: jumlah suara sesuai jumlah pemilih.' : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.' ?>
        </div>
      </div>
    </div>
  </div>

  <p class="small text-secondary mt-3 mb-0">Halaman ini tidak menampilkan pilihan siapa pun dan tidak menampilkan perolehan suara calon. Hasil hanya dibuka oleh Kepala Sekolah.</p>
</div>

<script src="<?= e(url('/assets/js/monitor.js')) ?>"></script>
'@

$A_MonitorJs = @'
// NESTA-FASE15
document.addEventListener('DOMContentLoaded', function () {
  var box = document.getElementById('monitor');
  if (!box) { return; }
  var url = box.getAttribute('data-url');
  var listUrl = box.getAttribute('data-list');
  var bar = document.getElementById('mon-bar');
  var integ = document.getElementById('mon-integrity');

  function cell(text, right) {
    var td = document.createElement('td');
    if (right) { td.className = 'text-end'; }
    td.textContent = text;
    return td;
  }
  // Nama kelas berupa tautan ke daftar pemilih kelas itu
  function nameCell(name) {
    var td = document.createElement('td');
    if (listUrl) {
      var a = document.createElement('a');
      a.className = 'mon-link';
      a.href = listUrl + '?f=active&class=' + encodeURIComponent(name);
      a.textContent = name;
      td.appendChild(a);
    } else {
      td.textContent = name;
    }
    return td;
  }
  function fill(id, rows, build, emptyText, cols) {
    var body = document.getElementById(id);
    if (!body) { return; }
    body.textContent = '';
    if (!rows.length) {
      var tr = document.createElement('tr');
      var td = cell(emptyText, false);
      td.colSpan = cols;
      td.className = 'text-center text-secondary py-3';
      tr.appendChild(td);
      body.appendChild(tr);
      return;
    }
    rows.forEach(function (r) { body.appendChild(build(r)); });
  }

  function render(d) {
    box.parentNode.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (bar) { bar.value = d.pct; }

    fill('mon-classes', d.classes, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(nameCell(c.name));
      tr.appendChild(cell(c.voted, true));
      tr.appendChild(cell(c.total, true));
      tr.appendChild(cell(c.pct, true));
      return tr;
    }, 'Belum ada pemilih.', 4);

    fill('mon-cats', d.categories, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(cell(c.name, false));
      tr.appendChild(cell(c.count, true));
      tr.appendChild(cell(c.ok ? '\u2713' : '\u2717', true));
      return tr;
    }, 'Belum ada kategori.', 3);

    if (integ) {
      integ.className = 'alert py-2 mb-0 ' + (d.consistent ? 'alert-success' : 'alert-danger');
      integ.textContent = d.consistent
        ? 'Konsisten: jumlah suara sesuai jumlah pemilih.'
        : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.';
    }
  }

  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = box.parentNode.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat, mencoba lagi...'; }
      });
  }
  setInterval(load, 10000);
});
'@

$T_Fase15Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $c = App\Services\ParticipantService::counts(0);
    $n = App\Services\ParticipantService::classNames(0);
    $a = App\Services\ParticipantService::rows(0, 'active', 'x', 'X', 10);
    $v = App\Services\ParticipantService::rows(0, 'voted', '', '', 10);
    echo 'PART_OK ' . $c['active'] . ' ' . count($n) . ' ' . count($a) . ' ' . count($v);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# ---------------- Tambalan ----------------
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 15: daftar pemilih dari halaman Monitoring (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections/{id}/participants',  'ParticipantController@show', ['auth', 'role:super_admin,admin']],
];

'@

$P_HeadOld = @'
$h = '<link href="' . e(url('/assets/css/brand.css')) . '" rel="stylesheet">' . "\n";
'@
$P_HeadOld = $P_HeadOld.TrimEnd("`r","`n")
$P_HeadNew = @'
$h = '<link href="' . e(url('/assets/css/brand.css')) . '" rel="stylesheet">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/readable.css')) . '?v=15" rel="stylesheet">' . "\n";
'@
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 15  |  Tulisan Terbaca dan Kartu Monitoring Bisa Diklik' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 76)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Services\BrandService.php','app\Services\PendingService.php','app\Services\MonitorService.php','app\Controllers\MonitorController.php','app\Views\monitor\show.php','public\assets\js\monitor.js','public\assets\js\pending.js','public\assets\css\pending.css','public\assets\css\brand.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need) }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }

    Show-Step 2 'Menyiapkan folder (tanpa perubahan database)'
    foreach ($d in @('app/Views/monitor','app/Services','app/Controllers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    Show-Step 3 'Menulis dan menambal file'
    Write-Full 'public/assets/css/readable.css'             $A_ReadableCss           'CSS baru: panel gelap, latar diredupkan, warna tulisan dicerahkan, kartu Monitoring bisa diklik'
    Write-Full 'app/Services/ParticipantService.php'         $F_ParticipantService    'Kueri daftar pemilih aktif / sudah memilih (tanpa pilihan, tanpa jam)'
    Write-Full 'app/Controllers/ParticipantController.php'   $F_ParticipantController  'Halaman Daftar Pemilih dari Monitoring'
    Write-Full 'app/Views/monitor/list.php'                  $V_MonitorList           'Tampilan Daftar Pemilih: tab, saring kelas, cari'
    Write-Full 'app/Views/monitor/show.php'                  $V_MonitorShow           'Monitoring: 3 kartu angka dan nama kelas kini bisa diklik'
    Write-Full 'public/assets/js/monitor.js'                 $A_MonitorJs             'Pembaruan otomatis Monitoring: nama kelas tetap berupa tautan'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 1 rute di paling bawah (/elections/{id}/participants)' -Regex
    Patch-File 'app/Services/BrandService.php' $P_HeadOld $P_HeadNew 'Method head(): memuat readable.css di SEMUA halaman (setelah brand.css)'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    Show-Step 4 'Memeriksa sintaks kode PHP'
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $lintFail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $r = Invoke-Native $php @('-l', $f)
            $short = $f.Substring($ProjectRoot.Length + 1)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $short) -ForegroundColor Green }
            else { $lintFail++; Say-Fail $short; Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($lintFail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' }
        else { Say-Warn ("$lintFail file PHP memiliki kesalahan sintaks. Kirim pesan di atas ke saya.") }
    }

    Show-Step 5 'Uji layanan dan uji cepat lewat Apache'
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase15test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Fase15Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'PART_OK 0 0 0 0') { Say-Ok 'Uji layanan berhasil: kueri daftar pemilih berjalan' }
        else { Say-Warn ('Uji layanan belum lolos. Pesan: ' + $r.Output.Trim()) }
    }
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        $c = Get-HttpStatus ($baseUrl + '/elections/1/participants')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/elections/1/participants terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/elections/1/participants memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        $c = Get-HttpStatus ($baseUrl + '/assets/css/readable.css')
        if ($c -eq 200) { Say-Ok '/assets/css/readable.css dapat dimuat' } else { Say-Warn ('/assets/css/readable.css memberi kode ' + $c) }
        try {
            $lp = Invoke-WebRequest -Uri ($baseUrl + '/login') -UseBasicParsing -TimeoutSec 8
            if ($lp.Content -match 'readable\.css') { Say-Ok 'readable.css dimuat di halaman login' } else { Say-Warn 'readable.css belum dimuat di halaman login (tambalan BrandService mungkin dilewati).' }
        } catch { Say-Warn 'Isi halaman login tidak bisa diperiksa.' }
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    Show-Step 6 'Ringkasan perubahan'
    foreach ($grp in @(@('DITAMBAL','POTONGAN FILE LAMA YANG DITAMBAL:','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
        $items = @($script:Changes | Where-Object { $_.Kind -eq $grp[0] })
        if ($items.Count -gt 0) {
            Write-Host ('  ' + $grp[1]) -ForegroundColor $grp[2]
            foreach ($c in $items) {
                Write-Host ('   ' + $grp[3] + ' ' + $c.Rel) -ForegroundColor $grp[2]
                Write-Host ('       ' + $c.Note) -ForegroundColor Gray
            }
            Write-Host ''
        }
    }
    Show-Box @(
        'FASE 15 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Semua halaman : panel lebih gelap, tulisan lebih terang.',
        'Monitoring    : klik kartu Pemilih aktif / Sudah memilih / Belum memilih.',
        '',
        'Tekan Ctrl+F5 di browser agar CSS dan JS baru terpakai.'
    ) 'Green'

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    Write-Host ''
    $ans = Read-Host '  Buka halaman login di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process ($baseUrl + '/login') }
}
catch {
    Write-Host ''
    Say-Fail ('Terjadi kesalahan: ' + $_.Exception.Message)
    Say-Info 'Salin pesan di atas dan kirim ke saya agar bisa dibantu perbaiki.'
}
finally {
    Write-Host ''
    [void](Read-Host '  Tekan ENTER untuk menutup jendela ini')
}
