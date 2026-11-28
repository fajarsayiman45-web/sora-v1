<#
.SYNOPSIS
    NESTA E-VOTING - Fase 12: Pantau Pemilih yang Belum Memilih (Panitia) dan Dashboard Layar Penuh (Kepala Sekolah)

.DESCRIPTION
    1. Menu baru "Belum Memilih" (Super Admin dan Admin/Panitia):
         - Ringkasan semua pemilihan: berapa pemilih aktif yang belum menggunakan hak pilih
         - Detail per pemilihan: daftar nama, NIS, kelas, status QR; cari, saring per kelas,
           hitungan belum memilih per kelas, unduh CSV, pembaruan otomatis tiap 30 detik
         - Tombol pintas dari halaman Monitoring dan halaman pemilihan
       Hanya menampilkan SIAPA yang belum memilih. Tidak pernah menampilkan pilihan siapa pun.
    2. Menu baru "Dashboard Pemilihan" (Kepala Sekolah): satu layar penuh berisi
       nama pemilihan, status, jadwal dan hitung mundur, partisipasi langsung (cincin + per kelas),
       serta seluruh kategori beserta calon (foto, nomor urut, visi/misi saat kartu diklik).
       TIDAK menampilkan perolehan suara calon (hasil tetap dikunci sampai dibuka lewat PIN).

    TIDAK ADA perubahan struktur database.
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase12-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase12-pantau-dashboard.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 12' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-2])'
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase12-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
#  SERVICE
# =====================================================================

$F_PendingService = @'
<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Services;

use App\Models\Category;
use App\Models\Election;
use App\Models\Voter;

/**
 * Siapa dan berapa pemilih aktif yang BELUM memakai hak pilih.
 * Hanya memakai tabel voter_participation (sudah / belum). Tidak menyentuh tabel votes.
 */
final class PendingService
{
    public const NO_CLASS = '(tanpa kelas)';

    private const NOT_VOTED = 'NOT EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';
    private const HAS_QR    = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';

    public static function countPending(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 AND ' . self::NOT_VOTED
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** @return array{active:int,voted:int,pending:int,pct:float} hanya pemilih aktif */
    public static function summary(int $electionId): array
    {
        $active  = Voter::countActiveInElection($electionId);
        $pending = self::countPending($electionId);
        $voted   = max(0, $active - $pending);
        return [
            'active'  => $active,
            'voted'   => $voted,
            'pending' => $pending,
            'pct'     => $active > 0 ? round($voted / $active * 100, 1) : 0.0,
        ];
    }

    /** Semua pemilihan selain Draf, dengan angka partisipasi. */
    public static function overview(): array
    {
        $out = [];
        foreach (Election::all() as $e) {
            if ((string) $e['status'] === 'draft') {
                continue;
            }
            $eid = (int) $e['id'];
            $s   = self::summary($eid);
            $out[] = [
                'id'         => $eid,
                'code'       => (string) $e['election_code'],
                'name'       => (string) $e['election_name'],
                'status'     => (string) $e['status'],
                'categories' => count(Category::forElection($eid)),
                'active'     => $s['active'],
                'voted'      => $s['voted'],
                'pending'    => $s['pending'],
                'pct'        => $s['pct'],
            ];
        }
        return $out;
    }

    /** @return array<int,array{name:string,total:int,pending:int,voted:int,pct:float}> */
    public static function classStats(int $electionId): array
    {
        $none = db()->quote(self::NO_CLASS);
        $st = db()->prepare(
            "SELECT COALESCE(NULLIF(v.class_name, ''), {$none}) AS cname, COUNT(*) AS total,
                    COALESCE(SUM(" . self::NOT_VOTED . "), 0) AS pending
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1
             GROUP BY cname ORDER BY cname"
        );
        $st->execute(['e' => $electionId]);
        $out = [];
        foreach ($st->fetchAll() as $r) {
            $t = (int) $r['total'];
            $p = (int) $r['pending'];
            $v = max(0, $t - $p);
            $out[] = ['name' => (string) $r['cname'], 'total' => $t, 'pending' => $p, 'voted' => $v, 'pct' => $t > 0 ? round($v / $t * 100, 1) : 0.0];
        }
        return $out;
    }

    /** Daftar pemilih aktif yang belum memilih. */
    public static function pendingList(int $electionId, string $q, string $class, int $limit): array
    {
        $w = ['ev.election_id = :e', 'v.is_active = 1', self::NOT_VOTED];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            if ($class === self::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name, ' . self::HAS_QR . ' AS has_qr
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($p);
        return $st->fetchAll();
    }
}
'@

$F_BoardService = @'
<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Category;
use App\Models\Election;

/** Data untuk Dashboard Pemilihan (Kepala Sekolah). Tidak pernah memuat perolehan suara calon. */
final class BoardService
{
    /** Kategori beserta calon aktif (dengan anggota dan foto). */
    public static function categories(int $electionId): array
    {
        $opts = array_values(array_filter(
            Candidate::options($electionId),
            static fn($o) => (int) $o['is_active'] === 1
        ));
        $out = [];
        foreach (Category::forElection($electionId) as $c) {
            $c['options'] = array_values(array_filter(
                $opts,
                static fn($o) => (int) $o['category_id'] === (int) $c['id']
            ));
            $out[] = $c;
        }
        return $out;
    }

    /** Angka partisipasi langsung + waktu server (untuk hitung mundur yang akurat). */
    public static function live(array $e): array
    {
        $eid = (int) $e['id'];
        $s   = PendingService::summary($eid);
        $classes = [];
        foreach (PendingService::classStats($eid) as $c) {
            $classes[] = ['name' => $c['name'], 'total' => $c['total'], 'voted' => $c['voted'], 'pct' => $c['pct']];
        }
        $status = (string) $e['status'];
        return [
            'status'       => $status,
            'status_label' => Election::statusLabel($status),
            'status_badge' => Election::statusBadge($status),
            'active'       => $s['active'],
            'voted'        => $s['voted'],
            'not_voted'    => $s['pending'],
            'pct'          => $s['pct'],
            'classes'      => $classes,
            'now'          => time(),
            'start'        => (int) strtotime((string) $e['start_at']),
            'end'          => (int) strtotime((string) $e['end_at']),
            'updated'      => date('H:i:s'),
        ];
    }
}
'@

# =====================================================================
#  CONTROLLER
# =====================================================================

$F_PendingController = @'
<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\PendingService;
use App\Services\ReportService;

/** Pantau pemilih yang belum memilih (Super Admin dan Admin/Panitia; diatur di routes/web.php). */
final class PendingController
{
    public function index(): void
    {
        View::render('pending/index', [
            'title' => 'Belum Memilih',
            'rows'  => PendingService::overview(),
        ], 'main');
    }

    public function show(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q   = self::get('q', 100);
        $class = self::get('class', 30);

        $classes = PendingService::classStats($eid);
        if ($class !== '' && !in_array($class, array_column($classes, 'name'), true)) {
            $class = '';
        }

        View::render('pending/show', [
            'title'   => 'Belum Memilih',
            'e'       => $e,
            's'       => PendingService::summary($eid),
            'classes' => $classes,
            'rows'    => PendingService::pendingList($eid, $q, $class, 1000),
            'q'       => $q,
            'class'   => $class,
        ], 'main');
    }

    public function csv(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q   = self::get('q', 100);
        $class = self::get('class', 30);

        $out = "\xEF\xBB\xBF" . "NIS;Nama;Kelas;QR Code\r\n";
        foreach (PendingService::pendingList($eid, $q, $class, 5000) as $r) {
            $out .= self::cell((string) $r['student_number']) . ';' . self::cell((string) $r['full_name']) . ';'
                . self::cell((string) ($r['class_name'] ?? '')) . ';' . ((int) $r['has_qr'] === 1 ? 'Aktif' : 'Belum ada') . "\r\n";
        }

        AuditService::log('pending_exported', 'election', (string) $eid, 'Mengunduh daftar belum memilih ' . $e['election_code']);

        session_write_close();
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('belum-memilih', $e, 'csv') . '"');
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $out;
        exit;
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    /** Sel CSV aman: teks yang diawali = + - @ tidak dijalankan Excel sebagai rumus. */
    private static function cell(string $v): string
    {
        $v = str_replace(["\r", "\n"], ' ', $v);
        if (preg_match('/^[=+\-@\t]/', $v)) {
            $v = "'" . $v;
        }
        if (preg_match('/[;"]/', $v)) {
            $v = '"' . str_replace('"', '""', $v) . '"';
        }
        return $v;
    }
}
'@

$F_BoardController = @'
<?php
// NESTA-FASE12
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\BoardService;
use App\Services\PendingService;

/** Dashboard Pemilihan layar penuh. Hanya Kepala Sekolah (diatur di routes/web.php). */
final class BoardController
{
    public function index(): void
    {
        View::render('board/index', [
            'title' => 'Dashboard Pemilihan',
            'rows'  => PendingService::overview(),
        ], 'main');
    }

    public function show(string $id): void
    {
        $e = $this->election($id);
        if ((string) $e['status'] === 'draft') {
            flash('error', 'Dashboard tersedia setelah pemilihan dijadwalkan oleh panitia.');
            redirect('/board');
        }
        $eid = (int) $e['id'];
        View::render('board/show', [
            'title'   => (string) $e['election_name'],
            'e'       => $e,
            'cats'    => BoardService::categories($eid),
            'live'    => BoardService::live($e),
            'dataUrl' => url('/board/' . $eid . '/data'),
        ], 'board');
    }

    public function data(string $id): void
    {
        $e = $this->election($id);
        $d = BoardService::live($e);

        session_write_close();
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        echo json_encode($d, JSON_UNESCAPED_UNICODE);
        exit;
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }
}
'@

# =====================================================================
#  TAMPILAN
# =====================================================================

$V_LayoutBoard = @'
<?php // NESTA-FASE12 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Dashboard Pemilihan') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/board.css')) ?>" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
</head>
<body class="board-body">
<?= $content ?>
<?= \App\Services\BrandService::footer('fixed') ?>
<script src="<?= e(url('/assets/js/board.js')) ?>"></script>
</body>
</html>
'@

$V_PendingIndex = @'
<?php // NESTA-FASE12 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3">
  <h2 class="h3 mb-1">Belum Memilih</h2>
  <p class="text-secondary mb-0">
    Pantau berapa pemilih aktif yang belum menggunakan hak pilih pada setiap pemilihan.
    Halaman ini hanya menunjukkan sudah atau belum memilih, tidak pernah menunjukkan pilihan siapa pun.
  </p>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Pemilihan</th><th>Status</th><th class="text-center">Pemilih aktif</th><th class="text-center">Sudah</th><th class="text-center">Belum</th><th class="pend-col-bar">Partisipasi</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="7" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e($r['name']) ?><div class="small text-secondary"><code><?= e($r['code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['active'] ?></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="text-center"><span class="pend-num<?= (int) $r['pending'] === 0 ? ' zero' : '' ?>"><?= (int) $r['pending'] ?></span></td>
          <td class="pend-col-bar">
            <progress class="pend-bar" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <span class="small text-secondary"><?= e((string) $r['pct']) ?>%</span>
          </td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . (int) $r['id'] . '/pending')) ?>">Lihat daftar</a>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_PendingShow = @'
<?php // NESTA-FASE12
$id   = (int) $e['id'];
$base = '/elections/' . $id . '/pending';
$qs   = static function (array $p): string {
    $p = array_filter($p, static fn($v) => $v !== '');
    return $p ? '?' . http_build_query($p) : '';
};
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3 d-flex flex-wrap gap-3 small">
  <a href="<?= e(url('/pending')) ?>">&larr; Semua pemilihan</a>
  <a href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
  <a href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
</div>

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilih yang Belum Memilih</h2>
    <p class="text-secondary mb-0">
      <?= e($e['election_name']) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
      &middot; <span class="small">Diperbarui otomatis tiap 30 detik</span>
    </p>
  </div>
  <div class="d-flex gap-2">
    <a class="btn btn-outline-light" href="<?= e(url($base)) ?>">Muat ulang</a>
    <a class="btn btn-nesta" href="<?= e(url($base . '.csv') . $qs(['q' => $q, 'class' => $class])) ?>">Unduh CSV</a>
  </div>
</div>

<div class="row g-3 mb-3">
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $s['active'] ?></div><div class="stat-label">Pemilih aktif</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $s['voted'] ?></div><div class="stat-label">Sudah memilih</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value pend-warn"><?= (int) $s['pending'] ?></div><div class="stat-label">Belum memilih</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= e((string) $s['pct']) ?>%</div><div class="stat-label">Partisipasi</div></div></div>
</div>

<div class="glass p-3 mb-3">
  <progress class="pend-bar pend-bar-lg" max="100" value="<?= e((string) $s['pct']) ?>"></progress>
</div>

<?php if ($classes): ?>
<div class="glass p-3 mb-3">
  <div class="small text-secondary mb-2">Belum memilih per kelas (klik untuk menyaring)</div>
  <div class="pend-chips">
    <a class="pend-chip<?= $class === '' ? ' active' : '' ?>" href="<?= e(url($base) . $qs(['q' => $q])) ?>">Semua <strong><?= (int) $s['pending'] ?></strong></a>
    <?php foreach ($classes as $c): ?>
      <a class="pend-chip<?= $class === $c['name'] ? ' active' : '' ?><?= (int) $c['pending'] === 0 ? ' done' : '' ?>"
         href="<?= e(url($base) . $qs(['q' => $q, 'class' => (string) $c['name']])) ?>"
         title="<?= (int) $c['voted'] ?> dari <?= (int) $c['total'] ?> sudah memilih">
        <?= e($c['name']) ?> <strong><?= (int) $c['pending'] ?></strong><span class="pend-chip-of">/<?= (int) $c['total'] ?></span>
      </a>
    <?php endforeach; ?>
  </div>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url($base)) ?>" class="row g-2 align-items-center">
    <?php if ($class !== ''): ?><input type="hidden" name="class" value="<?= e($class) ?>"><?php endif; ?>
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NIS">
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url($base)) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3" data-autorefresh="30000">
  <div class="small text-secondary mb-2 px-1">
    <?= count($rows) ?> pemilih ditampilkan<?= $class !== '' ? ' (kelas ' . e($class) . ')' : '' ?>.
  </div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th class="text-center">No.</th><th>NIS</th><th>Nama</th><th>Kelas</th><th>QR Code</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center py-4">
          <?php if ((int) $s['pending'] === 0 && $q === '' && $class === ''): ?>
            <span class="text-success fw-semibold">Semua pemilih aktif sudah menggunakan hak pilih.</span>
          <?php else: ?>
            <span class="text-secondary">Tidak ada data yang cocok.</span>
          <?php endif; ?>
        </td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $i => $r): ?>
        <tr>
          <td class="text-center text-secondary"><?= $i + 1 ?></td>
          <td><code><?= e($r['student_number']) ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ((int) $r['has_qr'] === 1): ?><span class="badge text-bg-success">QR aktif</span>
            <?php else: ?><span class="badge text-bg-warning">Belum ada QR</span><?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">Daftar hanya memuat pemilih aktif yang belum memilih. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.</p>

<script src="<?= e(url('/assets/js/pending.js')) ?>"></script>
'@

$V_BoardIndex = @'
<?php // NESTA-FASE12 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/pending.css')) ?>">

<div class="mb-3">
  <h2 class="h3 mb-1">Dashboard Pemilihan</h2>
  <p class="text-secondary mb-0">
    Tampilan layar penuh untuk proyektor atau layar besar: jadwal, partisipasi langsung, dan seluruh calon.
    Perolehan suara tidak ditampilkan di sini dan tetap terkunci sampai Anda membukanya dengan PIN.
  </p>
</div>

<?php if (!$rows): ?>
  <div class="glass p-4 text-center text-secondary">Belum ada pemilihan yang dijadwalkan atau berlangsung.</div>
<?php endif; ?>

<div class="row g-3">
  <?php foreach ($rows as $r): ?>
    <div class="col-md-6 col-lg-4">
      <div class="glass p-4 h-100 d-flex flex-column">
        <div class="d-flex justify-content-between align-items-start gap-2 mb-1">
          <h3 class="h5 mb-0"><?= e($r['name']) ?></h3>
          <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
        </div>
        <div class="small text-secondary mb-3"><code><?= e($r['code']) ?></code> &middot; <?= (int) $r['categories'] ?> kategori</div>
        <progress class="pend-bar" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
        <div class="small text-secondary mt-1 mb-3"><?= (int) $r['voted'] ?> dari <?= (int) $r['active'] ?> pemilih sudah memilih (<?= e((string) $r['pct']) ?>%)</div>
        <a class="btn btn-nesta w-100 mt-auto" href="<?= e(url('/board/' . (int) $r['id'])) ?>">Buka Layar Penuh</a>
      </div>
    </div>
  <?php endforeach; ?>
</div>
'@

$V_BoardShow = @'
<?php // NESTA-FASE12
$eid   = (int) $e['id'];
$fmt   = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));
$circ  = 326.73;
$pct   = min(100.0, max(0.0, (float) $live['pct']));
$off   = round($circ * (1 - $pct / 100), 2);
$nCand = 0;
foreach ($cats as $c) { $nCand += count($c['options']); }
$desc  = trim((string) ($e['description'] ?? ''));
?>
<div class="board" id="board" data-url="<?= e($dataUrl) ?>" data-circ="<?= e((string) $circ) ?>" data-init="<?= e((string) json_encode($live, JSON_UNESCAPED_UNICODE)) ?>">

  <header class="bd-top">
    <div class="bd-brand"><?= \App\Services\BrandService::navMarks() ?> NESTA E-VOTING</div>
    <div class="bd-tools">
      <?php if ($e['status'] === 'published'): ?>
        <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $eid)) ?>">Lihat Hasil</a>
      <?php endif; ?>
      <button type="button" class="btn btn-sm btn-outline-light" id="bd-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/board')) ?>">Keluar</a>
    </div>
  </header>

  <section class="bd-panel bd-hero">
    <div class="bd-hero-main">
      <div class="bd-kicker">DASHBOARD PEMILIHAN</div>
      <h1 class="bd-title"><?= e($e['election_name']) ?></h1>
      <div class="bd-meta">
        <span id="bd-status" class="badge <?= e($live['status_badge']) ?>"><?= e($live['status_label']) ?></span>
        <span><code><?= e($e['election_code']) ?></code></span>
        <span><?= e($fmt((string) $e['start_at'])) ?> s/d <?= e($fmt((string) $e['end_at'])) ?></span>
        <span><?= count($cats) ?> kategori &middot; <?= (int) $nCand ?> calon</span>
      </div>
      <?php if ($desc !== ''): ?><p class="bd-desc"><?= e(mb_strimwidth($desc, 0, 220, '...')) ?></p><?php endif; ?>
    </div>
    <div class="bd-timer">
      <div class="bd-timer-label" id="bd-timer-label">&nbsp;</div>
      <div class="bd-timer-time" id="bd-timer-time">--:--:--</div>
    </div>
  </section>

  <div class="bd-grid">
    <aside class="bd-panel bd-side">
      <div class="bd-side-title">Partisipasi pemilih</div>
      <div class="bd-ring-wrap">
        <svg class="bd-ring" viewBox="0 0 120 120" aria-hidden="true">
          <circle class="bd-ring-bg" cx="60" cy="60" r="52"/>
          <circle class="bd-ring-fg" id="bd-ring-fg" cx="60" cy="60" r="52" stroke-dasharray="<?= e((string) $circ) ?>" stroke-dashoffset="<?= e((string) $off) ?>" transform="rotate(-90 60 60)"/>
        </svg>
        <div class="bd-ring-text"><div class="bd-ring-pct"><span data-bind="pct"><?= e((string) $live['pct']) ?></span>%</div><div class="bd-ring-sub">sudah memilih</div></div>
      </div>
      <div class="bd-stats">
        <div class="bd-stat"><div class="bd-stat-v" data-bind="voted"><?= (int) $live['voted'] ?></div><div class="bd-stat-l">Sudah</div></div>
        <div class="bd-stat warn"><div class="bd-stat-v" data-bind="not_voted"><?= (int) $live['not_voted'] ?></div><div class="bd-stat-l">Belum</div></div>
        <div class="bd-stat"><div class="bd-stat-v" data-bind="active"><?= (int) $live['active'] ?></div><div class="bd-stat-l">Pemilih</div></div>
      </div>
      <div class="bd-side-title bd-side-sub">Per kelas</div>
      <div id="bd-classes" class="bd-classes"></div>
      <div class="bd-updated">Diperbarui <span data-bind="updated"><?= e($live['updated']) ?></span></div>
    </aside>

    <main class="bd-cats">
      <?php if (!$cats): ?>
        <section class="bd-panel bd-cat"><div class="bd-empty">Belum ada kategori pemilihan.</div></section>
      <?php endif; ?>

      <?php foreach ($cats as $c): ?>
        <section class="bd-panel bd-cat">
          <header class="bd-cat-head">
            <h2><?= e($c['category_name']) ?></h2>
            <span><?= e(\App\Models\Category::typeLabel((string) $c['category_type'])) ?> &middot; <?= count($c['options']) ?> calon</span>
          </header>
          <?php if (!$c['options']): ?><div class="bd-empty">Belum ada calon di kategori ini.</div><?php endif; ?>
          <div class="bd-cands">
            <?php foreach ($c['options'] as $o): ?>
              <?php
              $oid = (int) $o['id'];
              $mem = [];
              foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                  if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
              }
              $pair = count($mem) > 1;
              $hasMore = !empty($o['vision']) || !empty($o['mission']);
              foreach ($mem as $m) { if (!empty($m['biography'])) { $hasMore = true; } }
              ?>
              <div class="bd-cand-wrap">
                <article class="bd-cand" tabindex="0" role="button" data-dlg="dlg<?= $oid ?>" aria-label="Calon nomor <?= (int) $o['ballot_number'] ?>: <?= e($o['option_name']) ?>">
                  <span class="bd-no"><?= (int) $o['ballot_number'] ?></span>
                  <div class="bd-photos<?= $pair ? ' pair' : '' ?>">
                    <?php foreach ($mem as $m): ?>
                      <div class="bd-ph">
                        <?php if (!empty($m['photo'])): ?>
                          <img src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" loading="lazy" decoding="async">
                        <?php else: ?>
                          <div class="bd-ph-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                        <?php endif; ?>
                      </div>
                    <?php endforeach; ?>
                  </div>
                  <div class="bd-names">
                    <?php foreach ($mem as $pos => $m): ?>
                      <div class="bd-mem">
                        <?php if ($pair): ?><span class="bd-role"><?= e(\App\Models\Candidate::positionLabel($pos)) ?></span><?php endif; ?>
                        <span class="bd-name"><?= e($m['full_name']) ?></span>
                        <?php if (!empty($m['class_name'])): ?><span class="bd-cls"><?= e($m['class_name']) ?></span><?php endif; ?>
                      </div>
                    <?php endforeach; ?>
                    <?php if ($hasMore): ?><span class="bd-more">Klik untuk visi, misi &amp; profil</span><?php endif; ?>
                  </div>
                </article>

                <?php if ($hasMore): ?>
                <dialog class="bd-dialog" id="dlg<?= $oid ?>">
                  <div class="bd-dlg-head">
                    <span class="bd-no bd-no-static"><?= (int) $o['ballot_number'] ?></span>
                    <div>
                      <div class="bd-dlg-cat"><?= e($c['category_name']) ?></div>
                      <div class="bd-dlg-name"><?= e($o['option_name']) ?></div>
                    </div>
                  </div>
                  <div class="bd-dlg-body">
                    <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= nl2br(e($o['vision'])) ?></div><?php endif; ?>
                    <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= nl2br(e($o['mission'])) ?></div><?php endif; ?>
                    <?php foreach ($mem as $m): ?>
                      <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
                    <?php endforeach; ?>
                  </div>
                  <form method="dialog" class="bd-dlg-foot"><button type="submit" class="btn btn-nesta">Tutup</button></form>
                </dialog>
                <?php endif; ?>
              </div>
            <?php endforeach; ?>
          </div>
        </section>
      <?php endforeach; ?>
    </main>
  </div>
</div>
'@

# =====================================================================
#  CSS DAN JAVASCRIPT
# =====================================================================

$A_BoardCss = @'
/* NESTA-FASE12 - Dashboard Pemilihan layar penuh. Tanpa style="" di HTML karena diblokir CSP. */
[hidden] { display: none !important; }
.board-body { margin: 0; min-height: 100vh; color: #e8ecf7; }
.board {
  box-sizing: border-box; height: 100vh; height: 100dvh; display: flex; flex-direction: column;
  gap: 14px; padding: 14px 18px 34px;
}
.bd-top { flex: 0 0 auto; display: flex; justify-content: space-between; align-items: center; gap: 12px; }
.bd-brand { display: flex; align-items: center; gap: .6rem; font-weight: 700; letter-spacing: .05em; }
.bd-tools { display: flex; flex-wrap: wrap; gap: 8px; }

.bd-panel {
  background: rgba(7, 11, 25, .78); border: 1px solid rgba(255, 255, 255, .12); border-radius: 22px;
  -webkit-backdrop-filter: blur(10px); backdrop-filter: blur(10px); box-shadow: 0 14px 40px rgba(0, 0, 0, .4);
}

.bd-hero { flex: 0 0 auto; display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center; gap: 18px; padding: 18px 24px; }
.bd-kicker { font-size: .72rem; letter-spacing: .4em; color: #7dd3fc; }
.bd-title {
  margin: 4px 0 8px; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; line-height: 1.15;
  font-size: clamp(1.4rem, 3.2vw, 2.6rem); color: #fff;
}
.bd-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 14px; color: #cbd5e1; font-size: .9rem; }
.bd-desc { margin: 8px 0 0; max-width: 760px; font-size: .9rem; color: #94a3b8; }
.bd-timer { min-width: 230px; text-align: center; }
.bd-timer-label { font-size: .72rem; letter-spacing: .25em; text-transform: uppercase; color: #94a3b8; }
.bd-timer-time {
  font-size: clamp(1.7rem, 3.2vw, 2.8rem); font-weight: 800; font-variant-numeric: tabular-nums;
  background: linear-gradient(135deg, #38bdf8, #a78bfa); -webkit-background-clip: text; background-clip: text; color: transparent;
}

.bd-grid { flex: 1 1 auto; min-height: 0; display: grid; grid-template-columns: 340px minmax(0, 1fr); gap: 14px; }

/* Panel kiri: partisipasi */
.bd-side { min-height: 0; overflow: auto; padding: 18px; display: flex; flex-direction: column; gap: 12px; }
.bd-side-title { font-size: .72rem; letter-spacing: .25em; text-transform: uppercase; color: #94a3b8; text-align: center; }
.bd-side-sub { margin-top: 6px; text-align: left; }
.bd-ring-wrap { position: relative; width: 172px; height: 172px; margin: 0 auto; flex: 0 0 auto; }
.bd-ring { width: 100%; height: 100%; }
.bd-ring-bg { fill: none; stroke: rgba(255, 255, 255, .12); stroke-width: 10; }
.bd-ring-fg { fill: none; stroke: #34d399; stroke-width: 10; stroke-linecap: round; transition: stroke-dashoffset 1s ease; }
.bd-ring-text { position: absolute; inset: 0; display: grid; place-content: center; text-align: center; }
.bd-ring-pct { font-size: 2.2rem; font-weight: 800; line-height: 1; color: #fff; }
.bd-ring-sub { margin-top: 4px; font-size: .72rem; color: #94a3b8; }
.bd-stats { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
.bd-stat { padding: 10px 6px; text-align: center; border-radius: 14px; background: rgba(255, 255, 255, .06); border: 1px solid rgba(255, 255, 255, .1); }
.bd-stat.warn { border-color: rgba(250, 204, 21, .45); background: rgba(250, 204, 21, .1); }
.bd-stat-v { font-size: 1.6rem; font-weight: 800; line-height: 1.1; color: #fff; }
.bd-stat.warn .bd-stat-v { color: #fde68a; }
.bd-stat-l { font-size: .7rem; color: #94a3b8; }
.bd-classes { display: flex; flex-direction: column; gap: 9px; }
.bd-class-row { display: flex; justify-content: space-between; font-size: .8rem; color: #cbd5e1; }
progress.bd-bar {
  display: block; width: 100%; height: 8px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.bd-bar::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.bd-bar::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.bd-bar::-moz-progress-bar { background: #34d399; border-radius: 99px; }
.bd-updated { margin-top: auto; padding-top: 6px; text-align: center; font-size: .72rem; color: #64748b; }

/* Panel kanan: kategori dan calon */
.bd-cats {
  min-height: 0; overflow: auto; align-content: start; display: grid; gap: 14px;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 430px), 1fr));
}
.bd-cat { padding: 16px 18px 18px; display: flex; flex-direction: column; gap: 12px; }
.bd-cat-head {
  display: flex; flex-wrap: wrap; justify-content: space-between; align-items: baseline; gap: 4px 12px;
  padding-bottom: 10px; border-bottom: 1px solid rgba(255, 255, 255, .12);
}
.bd-cat-head h2 { margin: 0; font-family: Georgia, 'Times New Roman', serif; font-size: 1.4rem; font-weight: 700; color: #fff; }
.bd-cat-head span { font-size: .82rem; color: #94a3b8; }
.bd-empty { padding: 18px; text-align: center; color: #94a3b8; }
.bd-cands { display: grid; gap: 14px; padding: 10px 0 0 10px; grid-template-columns: repeat(auto-fit, minmax(min(100%, 240px), 1fr)); }
.bd-cand-wrap { min-width: 0; }

.bd-cand {
  position: relative; box-sizing: border-box; height: 100%; display: flex; align-items: center; gap: 12px; padding: 12px;
  border-radius: 18px; cursor: pointer; background: rgba(255, 255, 255, .06); border: 1px solid rgba(255, 255, 255, .14);
  transition: transform .2s ease, border-color .2s ease, background-color .2s ease;
}
.bd-cand:hover, .bd-cand:focus-visible { transform: translateY(-3px); border-color: rgba(56, 189, 248, .75); background: rgba(56, 189, 248, .08); outline: none; }
.bd-no {
  position: absolute; top: -10px; left: -10px; width: 36px; height: 36px; display: grid; place-items: center;
  border-radius: 11px; border: 2px solid rgba(255, 255, 255, .4); font-size: 1.15rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #2563eb, #7c3aed); box-shadow: 0 6px 16px rgba(0, 0, 0, .45);
}
.bd-no-static { position: static; flex: 0 0 auto; width: 44px; height: 44px; font-size: 1.4rem; }

.bd-photos { display: flex; flex: 0 0 auto; }
.bd-ph { width: 84px; height: 106px; overflow: hidden; border-radius: 14px; border: 2px solid rgba(255, 255, 255, .25); background: #111a33; }
.bd-photos.pair .bd-ph { width: 62px; height: 82px; }
.bd-photos.pair .bd-ph + .bd-ph { margin-left: -14px; }
.bd-ph img { display: block; width: 100%; height: 100%; object-fit: cover; object-position: center 20%; }
.bd-ph-empty {
  width: 100%; height: 100%; display: grid; place-items: center; font-family: Georgia, serif; font-size: 2rem; font-weight: 700;
  color: #fff; background: linear-gradient(135deg, #1e3a8a, #6d28d9);
}
.bd-names { min-width: 0; }
.bd-mem + .bd-mem { margin-top: 8px; }
.bd-role { display: block; font-size: .62rem; letter-spacing: .18em; text-transform: uppercase; color: #7dd3fc; }
.bd-name { display: block; font-family: Georgia, 'Times New Roman', serif; font-size: 1.08rem; font-weight: 700; line-height: 1.2; overflow-wrap: anywhere; color: #fff; }
.bd-cls { display: block; font-size: .78rem; color: #94a3b8; }
.bd-more { display: block; margin-top: 8px; font-size: .72rem; color: #7dd3fc; }

/* Jendela visi dan misi */
.bd-dialog {
  width: min(92vw, 640px); max-height: 86vh; padding: 0; border: 1px solid rgba(255, 255, 255, .2);
  border-radius: 22px; background: #0b1224; color: #e2e8f0;
}
.bd-dialog::backdrop { background: rgba(0, 0, 0, .72); }
.bd-dlg-head { display: flex; align-items: center; gap: 14px; padding: 18px 20px; border-bottom: 1px solid rgba(255, 255, 255, .12); }
.bd-dlg-cat { font-size: .72rem; letter-spacing: .2em; text-transform: uppercase; color: #7dd3fc; }
.bd-dlg-name { font-family: Georgia, serif; font-size: 1.3rem; font-weight: 700; color: #fff; }
.bd-dlg-body { max-height: 52vh; overflow: auto; padding: 14px 20px; line-height: 1.6; }
.bd-dlg-body h4 { margin: 14px 0 4px; font-size: .7rem; letter-spacing: .18em; text-transform: uppercase; color: #94a3b8; }
.bd-dlg-foot { margin: 0; padding: 12px 20px 18px; text-align: right; }

@media (max-width: 991.98px) {
  .board { height: auto; min-height: 100vh; }
  .bd-grid { grid-template-columns: 1fr; }
  .bd-side, .bd-cats { overflow: visible; }
  .bd-hero { padding: 16px; }
}
@media (prefers-reduced-motion: reduce) {
  .bd-cand, .bd-ring-fg { transition: none; }
  .bd-cand:hover { transform: none; }
}
'@

$A_PendingCss = @'
/* NESTA-FASE12 - halaman Belum Memilih */
.pend-col-bar { min-width: 190px; }
.pend-num {
  display: inline-block; min-width: 40px; padding: 2px 10px; border-radius: 99px; font-weight: 800; text-align: center;
  color: #fde68a; background: rgba(250, 204, 21, .14); border: 1px solid rgba(250, 204, 21, .45);
}
.pend-num.zero { color: #6ee7b7; background: rgba(52, 211, 153, .14); border-color: rgba(52, 211, 153, .5); }
.pend-warn { color: #fde68a; }

progress.pend-bar {
  width: 100%; max-width: 220px; height: 12px; border: 0; border-radius: 99px; overflow: hidden; vertical-align: middle;
  background: rgba(255, 255, 255, .1); appearance: none; -webkit-appearance: none;
}
progress.pend-bar-lg { display: block; max-width: none; height: 16px; }
progress.pend-bar::-webkit-progress-bar { background: rgba(255, 255, 255, .1); }
progress.pend-bar::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.pend-bar::-moz-progress-bar { background: #34d399; border-radius: 99px; }

.pend-chips { display: flex; flex-wrap: wrap; gap: 8px; }
.pend-chip {
  display: inline-flex; align-items: baseline; gap: 6px; padding: 6px 12px; border-radius: 99px; font-size: .85rem;
  color: #e2e8f0; text-decoration: none; background: rgba(255, 255, 255, .06); border: 1px solid rgba(255, 255, 255, .16);
}
.pend-chip:hover { border-color: rgba(56, 189, 248, .7); color: #fff; }
.pend-chip.active { background: linear-gradient(135deg, #2563eb, #7c3aed); border-color: transparent; color: #fff; }
.pend-chip.done { opacity: .65; }
.pend-chip strong { color: #fde68a; }
.pend-chip.active strong { color: #fff; }
.pend-chip-of { font-size: .72rem; color: #94a3b8; }
'@

$A_PendingJs = @'
// NESTA-FASE12
document.addEventListener('DOMContentLoaded', function () {
  var box = document.querySelector('[data-autorefresh]');
  if (!box) { return; }
  var ms = parseInt(box.getAttribute('data-autorefresh'), 10) || 30000;
  setInterval(function () {
    if (document.hidden) { return; }
    var a = document.activeElement;
    if (a && (a.tagName === 'INPUT' || a.tagName === 'SELECT' || a.tagName === 'TEXTAREA')) { return; }
    window.location.reload();
  }, ms);
});
'@

$A_BoardJs = @'
// NESTA-FASE12
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('board');
  if (!root) { return; }

  var url = root.getAttribute('data-url');
  var circ = parseFloat(root.getAttribute('data-circ')) || 326.73;
  var data = {};
  try { data = JSON.parse(root.getAttribute('data-init') || '{}'); } catch (e) { data = {}; }
  var offset = (data.now ? data.now * 1000 - Date.now() : 0);   // selisih jam server dan jam perangkat

  var ring = document.getElementById('ring-placeholder') || document.getElementById('bd-ring-fg');
  var classBox = document.getElementById('bd-classes');
  var statusEl = document.getElementById('bd-status');
  var tLabel = document.getElementById('bd-timer-label');
  var tTime = document.getElementById('bd-timer-time');

  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(sec) {
    sec = Math.max(0, Math.floor(sec));
    var d = Math.floor(sec / 86400); sec %= 86400;
    var t = pad(Math.floor(sec / 3600)) + ':' + pad(Math.floor((sec % 3600) / 60)) + ':' + pad(sec % 60);
    return d > 0 ? d + ' hari ' + t : t;
  }

  function render(d) {
    data = d;
    if (d.now) { offset = d.now * 1000 - Date.now(); }
    root.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (ring) {
      var p = Math.min(100, Math.max(0, parseFloat(d.pct) || 0));
      ring.setAttribute('stroke-dashoffset', String(circ * (1 - p / 100)));
    }
    if (statusEl) {
      statusEl.className = 'badge ' + (d.status_badge || '');
      statusEl.textContent = d.status_label || '';
    }
    if (classBox) {
      classBox.textContent = '';
      (d.classes || []).forEach(function (c) {
        var wrap = document.createElement('div');
        var row = document.createElement('div');
        row.className = 'bd-class-row';
        var a = document.createElement('span'); a.textContent = c.name;
        var b = document.createElement('span'); b.textContent = c.voted + '/' + c.total;
        row.appendChild(a); row.appendChild(b);
        var bar = document.createElement('progress');
        bar.className = 'bd-bar'; bar.max = 100; bar.value = c.pct;
        wrap.appendChild(row); wrap.appendChild(bar);
        classBox.appendChild(wrap);
      });
      if (!(d.classes || []).length) {
        var none = document.createElement('div');
        none.className = 'bd-class-row';
        none.textContent = 'Belum ada pemilih terdaftar.';
        classBox.appendChild(none);
      }
    }
    tick();
  }

  function tick() {
    if (!tLabel || !tTime || !data.status) { return; }
    var now = (Date.now() + offset) / 1000;
    var label = '', left = null;
    if (data.status === 'active') {
      if (now < data.start) { label = 'Dimulai dalam'; left = data.start - now; }
      else if (now < data.end) { label = 'Berakhir dalam'; left = data.end - now; }
      else { label = 'Waktu pemilihan habis'; }
    } else if (data.status === 'scheduled') {
      if (now < data.start) { label = 'Dijadwalkan, mulai dalam'; left = data.start - now; }
      else { label = 'Menunggu dimulai panitia'; }
    } else if (data.status === 'published') {
      label = 'Hasil sudah dibuka';
    } else {
      label = 'Pemilihan telah ditutup';
    }
    tLabel.textContent = label;
    tTime.hidden = (left === null);
    if (left !== null) { tTime.textContent = fmt(left); }
  }

  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = root.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat, mencoba lagi...'; }
      });
  }

  render(data);
  setInterval(tick, 1000);
  setInterval(load, 10000);

  // Layar penuh
  var fs = document.getElementById('bd-full');
  function toggleFull() {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  }
  if (fs) { fs.addEventListener('click', toggleFull); }
  document.addEventListener('keydown', function (ev) {
    if ((ev.key === 'f' || ev.key === 'F') && !document.querySelector('dialog[open]')) { toggleFull(); }
  });
  document.addEventListener('fullscreenchange', function () {
    if (fs) { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; }
  });

  // Jendela visi dan misi
  root.querySelectorAll('[data-dlg]').forEach(function (card) {
    var dlg = document.getElementById(card.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { return; }
    function open() { dlg.showModal(); }
    card.addEventListener('click', open);
    card.addEventListener('keydown', function (ev) {
      if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); open(); }
    });
    dlg.addEventListener('click', function (ev) { if (ev.target === dlg) { dlg.close(); } });
  });
});
'@

# =====================================================================
#  UJI (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_Fase12Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $o = App\Services\PendingService::overview();
    $c = App\Services\PendingService::countPending(0);
    $k = App\Services\PendingService::classStats(0);
    $l = App\Services\PendingService::pendingList(0, '', '', 10);
    $b = App\Services\BoardService::categories(0);
    echo 'PEND_OK ' . count($o) . ' C_' . $c . ' K_' . count($k) . ' L_' . count($l) . ' B_' . count($b);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# 1. routes/web.php
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 12: pantau yang belum memilih (Super Admin dan Admin/Panitia) ----
    ['GET',  '/pending',                     'PendingController@index', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/pending',      'PendingController@show',  ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/pending.csv',  'PendingController@csv',   ['auth', 'role:super_admin,admin']],

    // ---- Fase 12: dashboard pemilihan layar penuh (HANYA Kepala Sekolah) ----
    ['GET',  '/board',                       'BoardController@index',   ['auth', 'role:kepala_sekolah']],
    ['GET',  '/board/{id}',                  'BoardController@show',    ['auth', 'role:kepala_sekolah']],
    ['GET',  '/board/{id}/data',             'BoardController@data',    ['auth', 'role:kepala_sekolah']],
];

'@

# 2. Menu navigasi Kepala Sekolah
$P_NavRegex = "\['/ceremony',\s+'Pembukaan Hasil',\s+\['kepala_sekolah'\]\],"
$P_NavNew = @'
['/board',           'Dashboard Pemilihan', ['kepala_sekolah']],
    ['/ceremony',        'Pembukaan Hasil', ['kepala_sekolah']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 3. Dashboard Admin: kartu Belum Memilih
$P_DashAdRegex = "\['Laporan',\s+'Unduh laporan partisipasi dan hasil \(PDF, Excel\)',\s+'Aktif',\s+'/reports'\],"
$P_DashAdNew = @'
['Laporan',             'Unduh laporan partisipasi dan hasil (PDF, Excel)',   'Aktif', '/reports'],
        ['Belum Memilih',       'Cek siapa dan berapa pemilih yang belum memakai hak pilih', 'Aktif', '/pending'],
'@
$P_DashAdNew = $P_DashAdNew.TrimEnd("`r","`n")

# 4. Dashboard Kepala Sekolah: kartu Dashboard Pemilihan
$P_DashKsRegex = "\['Pembukaan Hasil',\s+'Otorisasi dengan PIN, animasi scan tangan',\s+'Aktif',\s+'/ceremony'\],"
$P_DashKsNew = @'
['Dashboard Pemilihan', 'Layar penuh: jadwal, partisipasi langsung, dan seluruh calon', 'Aktif', '/board'],
        ['Pembukaan Hasil',  'Otorisasi dengan PIN, animasi scan tangan',    'Aktif',   '/ceremony'],
'@
$P_DashKsNew = $P_DashKsNew.TrimEnd("`r","`n")

# 5. Halaman Monitoring: tombol ke daftar belum memilih
$P_MonOld = '<h3 class="h5 mb-3">Per kelas</h3>'
$P_MonNew = @'
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
          <h3 class="h5 mb-0">Per kelas</h3>
          <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Daftar yang belum memilih (<span data-bind="not_voted"><?= (int) $d['not_voted'] ?></span>)</a>
        </div>
'@
$P_MonNew = $P_MonNew.TrimEnd("`r","`n")

# 6. Halaman pemilihan: tombol Belum Memilih
$P_ShowOld = 'Monitoring</a>'
$P_ShowNew = @'
Monitoring</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum Memilih</a>
'@
$P_ShowNew = $P_ShowNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 12  |  Pantau Belum Memilih dan Dashboard Layar Penuh' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 76)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil Fase 01 - 11'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Models\Voter.php','app\Models\Election.php','app\Models\Category.php','app\Models\Candidate.php','app\Services\MonitorService.php','app\Services\BrandService.php','app\Services\ReportService.php','app\Controllers\MonitorController.php','app\Views\monitor\show.php','app\Views\elections\show.php','app\Views\dashboard\index.php','app\Views\layouts\main.php','public\assets\css\brand.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need) }
    }
    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }
    if ($mysql) {
        $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
        if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
        $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.voter_participation) + (SELECT COUNT(*) FROM nesta_evoting.election_voters) + (SELECT COUNT(*) FROM nesta_evoting.elections);'))
        if ($t.Code -eq 0) { Say-Ok 'Tabel voter_participation, election_voters, elections bisa diakses (tidak ada perubahan database)' }
        else { Say-Warn 'Database belum bisa diakses. Klik Start All di Laragon.' }
    }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder'
    foreach ($d in @('app/Views/pending','app/Views/board','app/Views/layouts','app/Services','app/Controllers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis dan menambal file'
    Write-Full 'app/Services/PendingService.php'       $F_PendingService   'Hitung dan daftar pemilih aktif yang belum memilih (per pemilihan, per kelas)'
    Write-Full 'app/Services/BoardService.php'         $F_BoardService     'Data dashboard: kategori + calon, partisipasi langsung (tanpa perolehan suara)'
    Write-Full 'app/Controllers/PendingController.php' $F_PendingController 'Halaman Belum Memilih: ringkasan, detail, unduh CSV'
    Write-Full 'app/Controllers/BoardController.php'   $F_BoardController   'Dashboard Pemilihan layar penuh dan data JSON-nya'
    Write-Full 'app/Views/layouts/board.php'           $V_LayoutBoard      'Kerangka layar penuh (tanpa menu, memakai latar panel dari menu Latar Halaman)'
    Write-Full 'app/Views/pending/index.php'           $V_PendingIndex     'Ringkasan belum memilih semua pemilihan'
    Write-Full 'app/Views/pending/show.php'            $V_PendingShow      'Daftar belum memilih satu pemilihan'
    Write-Full 'app/Views/board/index.php'             $V_BoardIndex       'Pilih pemilihan untuk dibuka di layar penuh'
    Write-Full 'app/Views/board/show.php'              $V_BoardShow        'Dashboard layar penuh: jadwal, partisipasi, kategori dan calon'
    Write-Full 'public/assets/css/board.css'           $A_BoardCss         'Gaya dashboard layar penuh'
    Write-Full 'public/assets/css/pending.css'         $A_PendingCss       'Gaya halaman Belum Memilih'
    Write-Full 'public/assets/js/board.js'             $A_BoardJs          'Pembaruan langsung, hitung mundur, layar penuh, jendela visi misi'
    Write-Full 'public/assets/js/pending.js'           $A_PendingJs        'Muat ulang otomatis tiap 30 detik'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 6 rute di paling bawah (/pending, /elections/{id}/pending, /board)' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Dashboard Pemilihan" untuk Kepala Sekolah' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashAdRegex $P_DashAdNew 'Dashboard Admin: kartu "Belum Memilih"' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashKsRegex $P_DashKsNew 'Dashboard Kepala Sekolah: kartu "Dashboard Pemilihan"' -Regex
    Patch-File 'app/Views/monitor/show.php' $P_MonOld $P_MonNew 'Halaman Monitoring: tombol "Daftar yang belum memilih" dengan angka langsung'
    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Belum Memilih" di samping tombol "Monitoring"'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # ---------------- 4 ----------------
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

    # ---------------- 5 ----------------
    Show-Step 5 'Uji layanan dan uji cepat lewat Apache'
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase12test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Fase12Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'PEND_OK \d+ C_0 K_0 L_0 B_0') { Say-Ok 'Uji layanan berhasil: kueri belum memilih dan data dashboard berjalan' }
        else { Say-Warn ('Uji layanan belum lolos. Pesan: ' + $r.Output.Trim()) }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/pending','/elections/1/pending','/elections/1/pending.csv','/board','/board/1','/board/1/data')) {
            $c = Get-HttpStatus ($baseUrl + $pth)
            if ($c -eq 302 -or $c -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($a in @('/assets/css/board.css','/assets/css/pending.css','/assets/js/board.js','/assets/js/pending.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        Say-Info 'Uji di balik login (daftar belum memilih, dashboard layar penuh) dilakukan manual.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    # ---------------- 6 ----------------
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
        'FASE 12 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Panitia / Super Admin : kartu "Belum Memilih" di dashboard, atau tombol',
        '                        "Belum Memilih" di halaman pemilihan dan Monitoring.',
        'Kepala Sekolah        : menu "Dashboard Pemilihan" > Buka Layar Penuh.',
        '                        Tekan huruf F untuk layar penuh, klik kartu calon',
        '                        untuk melihat visi dan misi.',
        '',
        'Dashboard tidak menampilkan perolehan suara. Hasil tetap lewat PIN.'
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
