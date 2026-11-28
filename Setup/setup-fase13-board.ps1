<#
.SYNOPSIS
    NESTA E-VOTING - Fase 13: Dashboard Pemilihan Satu Layar (tanpa geser) + Tombol Lihat Hasil

.DESCRIPTION
    Memperbaiki Dashboard Pemilihan Kepala Sekolah (Fase 12):
      1. Seluruh isi dipaksa muat dalam SATU layar penuh: tidak ada geser kiri-kanan maupun atas-bawah.
         Ukuran kartu calon otomatis menyesuaikan jumlah kategori dan jumlah calon
         (susunan kolom/baris dihitung ulang setiap layar berubah ukuran).
      2. Partisipasi memilih dipindah ke garis persentase tipis di bagian bawah layar
         (cincin, kartu angka, dan daftar per kelas dihapus dari dashboard).
      3. Tombol "Lihat Hasil" di bagian atas:
           - pemilihan DITUTUP    -> membuka layar Pembukaan Hasil (PIN, scan tangan, countdown)
           - hasil sudah DIBUKA   -> membuka halaman hasil
           - masih berlangsung    -> tombol terkunci
         Dashboard memuat ulang sendiri saat status pemilihan berubah.

    TIDAK ADA perubahan database dan TIDAK ADA perubahan rute.
    File lama yang diganti dicadangkan dulu ke storage\cache\backup-fase13-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase13-board.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 13' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-3])'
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase13-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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

# =====================================================================
#  ISI FILE
# =====================================================================

$V_LayoutBoard = @'
<?php // NESTA-FASE13 ?>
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
<script src="<?= e(url('/assets/js/board.js')) ?>"></script>
</body>
</html>
'@

$V_BoardShow = @'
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
    <div class="bd-brand"><?= \App\Services\BrandService::navMarks() ?></div>
    <div class="bd-headtext">
      <div class="bd-kicker">DASHBOARD PEMILIHAN</div>
      <h1 class="bd-title"><?= e($e['election_name']) ?></h1>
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

  <main class="bd-cats cols-<?= (int) $cc ?> rows-<?= (int) $rr ?>">
    <?php if (!$cats): ?>
      <section class="bd-panel bd-cat"><div class="bd-empty">Belum ada kategori pemilihan.</div></section>
    <?php endif; ?>

    <?php foreach ($cats as $c): ?>
      <?php
      $aspect = '0.8';
      foreach ($c['options'] as $o0) { if (count($o0['members']) > 1) { $aspect = '1.05'; } }
      ?>
      <section class="bd-panel bd-cat">
        <header class="bd-cat-head">
          <h2><?= e($c['category_name']) ?></h2>
          <span><?= e(\App\Models\Category::typeLabel((string) $c['category_type'])) ?> &middot; <?= count($c['options']) ?> calon</span>
        </header>
        <?php if (!$c['options']): ?><div class="bd-empty">Belum ada calon di kategori ini.</div><?php endif; ?>
        <div class="bd-cands" data-aspect="<?= e($aspect) ?>">
          <?php foreach ($c['options'] as $o): ?>
            <?php
            $oid = (int) $o['id'];
            $mem = [];
            foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
            }
            $pair    = count($mem) > 1;
            $hasMore = !empty($o['vision']) || !empty($o['mission']);
            foreach ($mem as $m) { if (!empty($m['biography'])) { $hasMore = true; } }
            ?>
            <article class="bd-card" tabindex="0" role="button"<?= $hasMore ? ' data-dlg="dlg' . $oid . '"' : '' ?>
                     aria-label="Calon nomor <?= (int) $o['ballot_number'] ?>: <?= e($o['option_name']) ?>">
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
              <span class="bd-no"><?= (int) $o['ballot_number'] ?></span>
              <?php if ($hasMore): ?><span class="bd-chip">Visi &amp; Misi</span><?php endif; ?>
              <div class="bd-info">
                <?php foreach ($mem as $pos => $m): ?>
                  <div class="bd-mem">
                    <?php if ($pair): ?><span class="bd-role"><?= e(\App\Models\Candidate::positionLabel($pos)) ?></span><?php endif; ?>
                    <span class="bd-name"><?= e($m['full_name']) ?></span>
                    <?php if (!empty($m['class_name'])): ?><span class="bd-cls"><?= e($m['class_name']) ?></span><?php endif; ?>
                  </div>
                <?php endforeach; ?>
              </div>
            </article>
          <?php endforeach; ?>
        </div>
      </section>
    <?php endforeach; ?>
  </main>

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
        <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= nl2br(e($o['vision'])) ?></div><?php endif; ?>
        <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= nl2br(e($o['mission'])) ?></div><?php endif; ?>
        <?php foreach ($mem as $m): ?>
          <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
        <?php endforeach; ?>
      </div>
      <form method="dialog" class="bd-dlg-foot"><button type="submit" class="btn btn-nesta">Tutup</button></form>
    </dialog>
  <?php endforeach; ?>
<?php endforeach; ?>
'@

$A_BoardCss = @'
/* NESTA-FASE13 - Dashboard Pemilihan satu layar, tanpa geser. Tanpa style="" di HTML karena diblokir CSP. */
[hidden] { display: none !important; }
html, body.board-body { height: 100%; margin: 0; overflow: hidden; }
.board-body { color: #e8ecf7; }

.board {
  box-sizing: border-box; width: 100vw; height: 100vh; height: 100dvh; overflow: hidden;
  display: flex; flex-direction: column; gap: 10px; padding: 10px 14px;
}
.bd-panel {
  background: rgba(7, 11, 25, .78); border: 1px solid rgba(255, 255, 255, .12); border-radius: 18px;
  -webkit-backdrop-filter: blur(10px); backdrop-filter: blur(10px); box-shadow: 0 12px 32px rgba(0, 0, 0, .4);
}

/* ---------- Bagian atas ---------- */
.bd-top { flex: 0 0 auto; display: flex; align-items: center; gap: 18px; padding: 8px 18px; }
.bd-brand { display: flex; align-items: center; gap: 8px; flex: 0 0 auto; }
.bd-headtext { flex: 1 1 auto; min-width: 0; }
.bd-kicker { font-size: .62rem; letter-spacing: .38em; color: #7dd3fc; line-height: 1.2; }
.bd-title {
  margin: 1px 0 3px; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; line-height: 1.12; color: #fff;
  font-size: clamp(1.05rem, 2.1vw, 1.9rem); white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.bd-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 2px 14px; font-size: .78rem; color: #cbd5e1; }
.bd-timer { flex: 0 0 auto; text-align: center; min-width: 150px; }
.bd-timer-label { font-size: .6rem; letter-spacing: .22em; text-transform: uppercase; color: #94a3b8; }
.bd-timer-time {
  font-size: clamp(1.1rem, 1.9vw, 1.8rem); font-weight: 800; font-variant-numeric: tabular-nums; line-height: 1.1;
  background: linear-gradient(135deg, #38bdf8, #a78bfa); -webkit-background-clip: text; background-clip: text; color: transparent;
}
.bd-tools { flex: 0 0 auto; display: flex; flex-wrap: nowrap; gap: 8px; }
.bd-result { font-weight: 700; white-space: nowrap; }

/* ---------- Kategori ---------- */
.bd-cats { flex: 1 1 0; min-height: 0; min-width: 0; display: grid; gap: 10px; }
.bd-cats.cols-1 { grid-template-columns: minmax(0, 1fr); }
.bd-cats.cols-2 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.bd-cats.cols-3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }
.bd-cats.cols-4 { grid-template-columns: repeat(4, minmax(0, 1fr)); }
.bd-cats.rows-1 { grid-template-rows: minmax(0, 1fr); }
.bd-cats.rows-2 { grid-template-rows: repeat(2, minmax(0, 1fr)); }
.bd-cats.rows-3 { grid-template-rows: repeat(3, minmax(0, 1fr)); }
.bd-cats.rows-4 { grid-template-rows: repeat(4, minmax(0, 1fr)); }

.bd-cat { min-height: 0; min-width: 0; display: flex; flex-direction: column; gap: 8px; padding: 10px 12px 12px; overflow: hidden; }
.bd-cat-head {
  flex: 0 0 auto; display: flex; flex-wrap: wrap; justify-content: space-between; align-items: baseline; gap: 2px 10px;
  padding-bottom: 6px; border-bottom: 1px solid rgba(255, 255, 255, .12);
}
.bd-cat-head h2 { margin: 0; font-family: Georgia, 'Times New Roman', serif; font-size: clamp(.95rem, 1.5vw, 1.35rem); font-weight: 700; color: #fff; }
.bd-cat-head span { font-size: .74rem; color: #94a3b8; }
.bd-empty { padding: 14px; text-align: center; color: #94a3b8; }

/* Ukuran kolom/baris kartu dihitung board.js sesuai jumlah calon */
.bd-cands {
  flex: 1 1 0; min-height: 0; min-width: 0; display: grid; gap: 12px;
  justify-content: center; align-content: center; overflow: hidden;
}

/* ---------- Kartu calon ---------- */
.bd-card {
  position: relative; container-type: size; overflow: hidden; border-radius: 16px; cursor: pointer;
  background: #0b1224; border: 1px solid rgba(255, 255, 255, .2);
  transition: transform .2s ease, border-color .2s ease, box-shadow .2s ease;
}
.bd-card:hover, .bd-card:focus-visible {
  transform: translateY(-3px); border-color: rgba(56, 189, 248, .85); outline: none;
  box-shadow: 0 0 0 3px rgba(56, 189, 248, .25), 0 14px 30px rgba(0, 0, 0, .5);
}
.bd-photos { position: absolute; inset: 0; display: grid; grid-template-columns: 1fr; }
.bd-photos.pair { grid-template-columns: 1fr 1fr; }
.bd-ph { position: relative; min-width: 0; min-height: 0; overflow: hidden; background: #111a33; }
.bd-ph + .bd-ph { border-left: 2px solid rgba(255, 255, 255, .25); }
.bd-ph img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 20%; }
.bd-ph-empty {
  position: absolute; inset: 0; display: grid; place-items: center; font-family: Georgia, serif; font-weight: 700; color: #fff;
  font-size: 3rem; background: linear-gradient(135deg, #1e3a8a, #6d28d9);
}

.bd-no {
  position: absolute; top: 8px; left: 8px; width: 34px; height: 34px; display: grid; place-items: center;
  border-radius: 10px; border: 2px solid rgba(255, 255, 255, .45); font-size: 1.1rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #2563eb, #7c3aed); box-shadow: 0 6px 16px rgba(0, 0, 0, .5);
}
.bd-chip {
  position: absolute; top: 10px; right: 8px; padding: 2px 9px; border-radius: 99px; font-size: .62rem; font-weight: 600;
  color: #e0f2fe; background: rgba(7, 11, 25, .75); border: 1px solid rgba(125, 211, 252, .5);
}
.bd-info {
  position: absolute; left: 0; right: 0; bottom: 0; padding: 38px 10px 10px; text-align: center; color: #fff;
  text-shadow: 0 1px 3px rgba(0, 0, 0, .85);
  background: linear-gradient(to top, rgba(4, 8, 20, .97) 0%, rgba(4, 8, 20, .88) 52%, rgba(4, 8, 20, 0) 100%);
}
.bd-mem + .bd-mem { margin-top: 5px; }
.bd-role { display: block; font-size: .56rem; letter-spacing: .2em; text-transform: uppercase; color: #7dd3fc; }
.bd-name { display: block; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; line-height: 1.15; overflow-wrap: anywhere; font-size: .95rem; }
.bd-cls { display: block; font-size: .68rem; color: #cbd5e1; }

/* Ukuran tulisan dan lencana mengikuti ukuran kartu (container query) */
@supports (width: 1cqw) {
  .bd-name { font-size: clamp(.72rem, min(7.2cqw, 6cqh), 1.7rem); }
  .bd-cls  { font-size: clamp(.6rem, min(4.2cqw, 3.4cqh), .95rem); }
  .bd-role { font-size: clamp(.5rem, min(3.4cqw, 2.8cqh), .75rem); }
  .bd-no   { width: clamp(26px, min(13cqw, 11cqh), 54px); height: clamp(26px, min(13cqw, 11cqh), 54px); font-size: clamp(.9rem, min(7cqw, 6cqh), 1.7rem); border-radius: 11px; }
  .bd-chip { font-size: clamp(.5rem, min(3.6cqw, 3cqh), .78rem); }
  .bd-info { padding-top: clamp(26px, 16cqh, 70px); }
}

/* ---------- Bagian bawah: garis partisipasi ---------- */
.bd-bottom { flex: 0 0 auto; display: flex; align-items: center; gap: 16px; padding: 8px 18px; }
.bd-pct { flex: 0 0 auto; min-width: 88px; font-size: clamp(1.4rem, 2.4vw, 2.2rem); font-weight: 800; line-height: 1; color: #fff; text-align: right; font-variant-numeric: tabular-nums; }
.bd-bar-wrap { flex: 1 1 auto; min-width: 0; }
.bd-bar-label { display: flex; justify-content: space-between; gap: 10px; margin-bottom: 4px; font-size: .78rem; color: #cbd5e1; }
.bd-bar-label b { color: #fff; }
progress.bd-bar {
  display: block; width: 100%; height: 12px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.bd-bar::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.bd-bar::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.bd-bar::-moz-progress-bar { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
.bd-credit { flex: 0 0 auto; text-align: right; font-size: .62rem; line-height: 1.35; color: #7f8bab; }

/* ---------- Jendela visi dan misi ---------- */
.bd-dialog {
  width: min(92vw, 640px); max-height: 86vh; padding: 0; border: 1px solid rgba(255, 255, 255, .2);
  border-radius: 22px; background: #0b1224; color: #e2e8f0;
}
.bd-dialog::backdrop { background: rgba(0, 0, 0, .72); }
.bd-dlg-head { display: flex; align-items: center; gap: 14px; padding: 18px 20px; border-bottom: 1px solid rgba(255, 255, 255, .12); }
.bd-no-static {
  flex: 0 0 auto; width: 44px; height: 44px; display: grid; place-items: center; border-radius: 12px;
  font-size: 1.4rem; font-weight: 800; color: #fff; background: linear-gradient(135deg, #2563eb, #7c3aed);
}
.bd-dlg-cat { font-size: .72rem; letter-spacing: .2em; text-transform: uppercase; color: #7dd3fc; }
.bd-dlg-name { font-family: Georgia, serif; font-size: 1.3rem; font-weight: 700; color: #fff; }
.bd-dlg-body { max-height: 52vh; overflow: auto; padding: 14px 20px; line-height: 1.6; }
.bd-dlg-body h4 { margin: 14px 0 4px; font-size: .7rem; letter-spacing: .18em; text-transform: uppercase; color: #94a3b8; }
.bd-dlg-foot { margin: 0; padding: 12px 20px 18px; text-align: right; }

@media (max-width: 900px) {
  .bd-top { flex-wrap: wrap; gap: 6px 12px; padding: 6px 12px; }
  .bd-headtext { flex-basis: 60%; }
  .bd-timer { display: none; }
  .bd-credit { display: none; }
}
@media (prefers-reduced-motion: reduce) {
  .bd-card { transition: none; }
  .bd-card:hover { transform: none; }
}
'@

$A_BoardJs = @'
// NESTA-FASE13
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('board');
  if (!root) { return; }

  var url = root.getAttribute('data-url');
  var firstStatus = root.getAttribute('data-status');
  var data = {};
  try { data = JSON.parse(root.getAttribute('data-init') || '{}'); } catch (e) { data = {}; }
  var offset = (data.now ? data.now * 1000 - Date.now() : 0);   // selisih jam server dan jam perangkat

  var bar = document.getElementById('bd-bar');
  var statusEl = document.getElementById('bd-status');
  var tLabel = document.getElementById('bd-timer-label');
  var tTime = document.getElementById('bd-timer-time');

  // ---------- Susunan kartu otomatis: semua calon selalu muat tanpa geser ----------
  var GAP = 12;
  function fitBox(box) {
    var n = box.children.length;
    var w = box.clientWidth, h = box.clientHeight;
    if (!n || !w || !h) { return; }
    var ar = parseFloat(box.getAttribute('data-aspect')) || 0.8;   // lebar : tinggi kartu ideal
    var best = 1, bestScore = -1;
    for (var k = 1; k <= n; k++) {
      var rows = Math.ceil(n / k);
      var cw = (w - GAP * (k - 1)) / k;
      var ch = (h - GAP * (rows - 1)) / rows;
      var score = Math.min(cw / ar, ch);   // makin besar makin baik
      if (score > bestScore + 0.5) { bestScore = score; best = k; }
    }
    var r = Math.ceil(n / best);
    var cellW = (w - GAP * (best - 1)) / best;
    var cellH = (h - GAP * (r - 1)) / r;
    cellW = Math.max(40, Math.min(cellW, cellH * ar * 1.3));   // jangan terlalu melebar saat calon sedikit
    cellH = Math.max(40, Math.min(cellH, cellW / ar * 1.3));
    box.style.gridTemplateColumns = 'repeat(' + best + ', ' + Math.floor(cellW) + 'px)';
    box.style.gridTemplateRows = 'repeat(' + r + ', ' + Math.floor(cellH) + 'px)';
  }
  function fitAll() { root.querySelectorAll('.bd-cands').forEach(fitBox); }

  if (window.ResizeObserver) {
    var ro = new ResizeObserver(function () { window.requestAnimationFrame(fitAll); });
    root.querySelectorAll('.bd-cands').forEach(function (b) { ro.observe(b); });
  }
  window.addEventListener('resize', fitAll);
  window.addEventListener('load', fitAll);
  fitAll();

  // ---------- Hitung mundur ----------
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(sec) {
    sec = Math.max(0, Math.floor(sec));
    var d = Math.floor(sec / 86400); sec %= 86400;
    var t = pad(Math.floor(sec / 3600)) + ':' + pad(Math.floor((sec % 3600) / 60)) + ':' + pad(sec % 60);
    return d > 0 ? d + ' hari ' + t : t;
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
      if (now < data.start) { label = 'Mulai dalam'; left = data.start - now; }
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

  // ---------- Data langsung ----------
  function render(d) {
    data = d;
    if (d.now) { offset = d.now * 1000 - Date.now(); }
    // Status berubah (mis. ditutup panitia): muat ulang agar tombol Lihat Hasil ikut berubah
    if (d.status && d.status !== firstStatus) { window.location.reload(); return; }
    root.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (bar) { bar.value = parseFloat(d.pct) || 0; }
    if (statusEl) {
      statusEl.className = 'badge ' + (d.status_badge || '');
      statusEl.textContent = d.status_label || '';
    }
    tick();
  }
  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = root.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat'; }
      });
  }
  tick();
  setInterval(tick, 1000);
  setInterval(load, 10000);

  // ---------- Layar penuh ----------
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
    window.requestAnimationFrame(fitAll);
  });

  // ---------- Jendela visi dan misi ----------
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
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 13  |  Dashboard Pemilihan Satu Layar dan Tombol Lihat Hasil' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 78)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil Fase 12'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Controllers\BoardController.php','app\Services\BoardService.php','app\Services\BrandService.php','app\Views\board\show.php','app\Views\board\index.php','app\Views\layouts\board.php','public\assets\css\board.css','public\assets\js\board.js','app\Controllers\CeremonyController.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 12 belum lengkap.'); throw ('File hilang: ' + $need) }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder (tanpa perubahan database dan rute)'
    foreach ($d in @('app/Views/board','app/Views/layouts','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file'
    Write-Full 'app/Views/layouts/board.php'  $V_LayoutBoard 'Kerangka layar dashboard: footer tetap dipindah ke garis partisipasi di bawah'
    Write-Full 'app/Views/board/show.php'     $V_BoardShow   'Dashboard satu layar: header ringkas, kategori otomatis muat, garis partisipasi di bawah, tombol Lihat Hasil'
    Write-Full 'public/assets/css/board.css'  $A_BoardCss    'Gaya tanpa geser, kartu foto yang ukurannya mengikuti jumlah calon'
    Write-Full 'public/assets/js/board.js'    $A_BoardJs     'Penghitung susunan kartu, hitung mundur, pembaruan langsung, muat ulang saat status berubah'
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
    Show-Step 5 'Uji cepat lewat Apache'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/board','/board/1','/board/1/data')) {
            $c = Get-HttpStatus ($baseUrl + $pth)
            if ($c -eq 302 -or $c -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($a in @('/assets/css/board.css','/assets/js/board.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        Say-Info 'Uji tampilan dashboard dilakukan manual di balik login Kepala Sekolah.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    # ---------------- 6 ----------------
    Show-Step 6 'Ringkasan perubahan'
    foreach ($grp in @(@('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 13 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Kepala Sekolah > Dashboard Pemilihan > Buka Layar Penuh',
        'Satu layar tanpa geser; kartu calon menyesuaikan jumlah calon.',
        'Partisipasi: garis persentase di bagian bawah.',
        'Tombol "Lihat Hasil": aktif saat pemilihan DITUTUP,',
        '  mengarah ke PIN > scan tangan > countdown > hasil.',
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
