<#
.SYNOPSIS
    NESTA E-VOTING - Fase 34: Arena (tanpa garis scroll + masa misterius), papan nama calon bergaya
    plakat emas-cokelat, deskripsi di bawah judul pemilihan, dan logo kiri-kanan di Berita Acara.

.DESCRIPTION
    1. Arena > Final Result : garis scroll di kanan disembunyikan (layar tetap bisa digulung).
    2. Arena > Perhitungan  : di ~80% terakhir, angka/peringkat DISEMBUNYIKAN dan diacak (misterius),
       lalu langsung ke Suspense dan Grand Reveal. Jadi penonton bisa menebak pemenangnya.
    3. Dashboard Pemilihan (Kepala Sekolah) dan Surat Suara: foto berbingkai emas, nama calon di papan
       cokelat berbingkai emas (seperti contoh gambar).
    4. Deskripsi pemilihan tampil kecil di bawah judul pada kedua halaman itu.
    5. Berita Acara PDF: logo sekolah di KIRI, logo aplikasi di KANAN, garis ganda di bawah kop.

    TIDAK ADA perubahan database. File lama dicadangkan + dibuatkan RESTORE-FASE34.ps1.
    Aman dijalankan berulang kali. Syarat: Fase 02 sampai 33 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|[123][0-9])'
$Stamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase34-' + $Stamp)
$script:Written  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:NewFiles = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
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
function Get-HttpStatus { param([string]$Url)
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop).StatusCode }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    $r = ($Rel -replace '/', '\')
    $dest = Join-Path $script:BackupDir $r
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
    [void]$script:Backed.Add($r)
}
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        if (-not (($old -match $MARK_RE) -or $Force)) { Say-Warn "$Rel sudah Anda ubah sendiri, dilewati (pakai -Force)."; return }
        if (($old -replace "`r`n", "`n") -eq $c) { Write-Host "  [=] $Rel (sudah sama)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [~] $Rel (DIGANTI) - $Note" -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        [void]$script:NewFiles.Add(($Rel -replace '/', '\'))
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
    [void]$script:Written.Add($full)
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[string]$Guard='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn "$Rel tidak ditemukan."; return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) { Say-Warn "$Rel sudah Anda ubah sendiri, tidak ditambal (pakai -Force)."; return }
    $text = $raw -replace "`r`n", "`n"
    $oldN = ($Old -replace "`r`n", "`n").TrimEnd("`n")
    $newN = ($New -replace "`r`n", "`n").TrimEnd("`n")
    if (($Guard -ne '' -and $text.Contains($Guard)) -or $text.Contains($newN)) {
        Write-Host "  [=] $Rel (tambalan sudah terpasang: $Note)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return
    }
    $idx = $text.IndexOf($oldN)
    if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) {
        Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya. [$Note]"; return
    }
    $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
    [void]$script:Written.Add($full)
}
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Dibuat otomatis oleh setup-fase34 - mengembalikan file ke kondisi SEBELUM Fase 34')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($f in ($script:Backed | Select-Object -Unique)) {
        [void]$L.Add('Copy-Item -LiteralPath (Join-Path $bak ''' + $f + ''') -Destination (Join-Path $root ''' + $f + ''') -Force')
        [void]$L.Add('Write-Host ''  dikembalikan: ' + $f + '''')
    }
    foreach ($f in ($script:NewFiles | Select-Object -Unique)) {
        [void]$L.Add('Remove-Item -LiteralPath (Join-Path $root ''' + $f + ''') -Force -ErrorAction SilentlyContinue')
        [void]$L.Add('Write-Host ''  dihapus     : ' + $f + '''')
    }
    [void]$L.Add('Write-Host ''SELESAI. Tekan Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE34.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# =====================================================================
#  CSS BARU 1: arena-polish.css
# =====================================================================
$A_ArenaPolish = @'
/* NESTA-FASE34 - Arena: garis scroll disembunyikan + gaya "masa misterius". Dimuat SETELAH arena-fix.css. */

/* 1. Garis scroll di Final Result (dan daftar klasemen) hilang. Layar tetap bisa digulung dengan mouse/jari. */
.ar-final, .ar-boardwrap { scrollbar-width: none; -ms-overflow-style: none; }
.ar-final::-webkit-scrollbar, .ar-boardwrap::-webkit-scrollbar { display: none; width: 0; height: 0; }

/* 2. Masa misterius: angka disamarkan, bar dan urutan diacak */
.ar-mystery .ar-v, .ar-mystery .ar-p { color: #c4b5fd; animation: arq 1s ease-in-out infinite; }
@keyframes arq { 0%, 100% { opacity: .4; } 50% { opacity: 1; } }
.ar-mystery .ar-row { border-color: rgba(167, 139, 250, .65); }
.ar-mystery .ar-bar span { background: linear-gradient(90deg, #7c3aed, #c4b5fd) !important; }
.ar-mystery .ar-narr { letter-spacing: .22em; }
'@

# =====================================================================
#  CSS BARU 2: plaque.css (papan nama calon + deskripsi)
# =====================================================================
$A_Plaque = @'
/* NESTA-FASE34 - papan nama calon (plakat cokelat berbingkai emas) + deskripsi pemilihan.
   Dipakai di Surat Suara dan Dashboard Pemilihan Kepala Sekolah. Tanpa style="" di HTML (CSP). */
:root { --pq-g: #d9b25f; --pq-b1: #5e3722; --pq-b2: #35190f; }

/* ---------- Bentuk papan (dipakai bersama) ---------- */
.vote-body .cand-m, .board-body .bd-mem {
  background: linear-gradient(180deg, var(--pq-b1), var(--pq-b2));
  border: 2px solid var(--pq-g); border-radius: 8px; text-align: center; margin: 0;
  padding: .3em .45em .35em;
  box-shadow: inset 0 0 0 2px var(--pq-b2), inset 0 0 0 3px rgba(217, 178, 95, .75), 0 4px 10px rgba(0, 0, 0, .55);
}
.vote-body .cand-m + .cand-m, .board-body .bd-mem + .bd-mem { margin-top: 0; }

/* ---------- Surat suara ---------- */
.vote-body .cand { border: 2px solid var(--pq-g); }
.vote-body .cand::after {
  content: ''; position: absolute; inset: 5px; z-index: 2; pointer-events: none;
  border: 1.5px solid rgba(217, 178, 95, .85); border-radius: 12px;
}
.vote-body .cand-info {
  align-items: stretch; gap: 5px; padding-left: 8px; padding-right: 8px; padding-bottom: 8px;
  background: linear-gradient(to top, rgba(4, 8, 20, .92) 0%, rgba(4, 8, 20, .55) 60%, rgba(4, 8, 20, 0) 100%);
}
.vote-body .cand-sel { align-self: center; }
.vote-body .cand-mname {
  text-transform: uppercase; letter-spacing: .05em; font-weight: 800; color: #fff; line-height: 1.15;
  font-family: Georgia, 'Times New Roman', serif; text-shadow: 0 1px 2px rgba(0, 0, 0, .7);
}
.vote-body .cand-role { color: var(--pq-g); }
.vote-body .cand-mclass { color: #ecdcb8; }
/* Pasangan: dua papan berdampingan, masing-masing di bawah fotonya */
.vote-body .cand-photos.pair ~ .cand-info { display: grid; grid-template-columns: 1fr 1fr; column-gap: 6px; row-gap: 5px; }
.vote-body .cand-photos.pair ~ .cand-info .cand-sel,
.vote-body .cand-photos.pair ~ .cand-info .cand-vis { grid-column: 1 / -1; justify-self: center; }
.vote-body .cand-photos.pair ~ .cand-info .cand-vis { justify-self: stretch; }

@supports (width: 1cqw) {
  .vote-body .cand-mname { font-size: clamp(.58rem, min(5.4cqw, 4.4cqh), 1.35rem); }
  .vote-body .bl-fill .cand-mname { font-size: clamp(.9rem, min(6.4cqw, 5.2cqh), 2.4rem); }
  .vote-body .cand-photos.pair ~ .cand-info .cand-mname { font-size: clamp(.5rem, min(3.9cqw, 3.6cqh), 1rem); }
  .vote-body .bl-fill .cand-photos.pair ~ .cand-info .cand-mname { font-size: clamp(.7rem, min(4.6cqw, 4.2cqh), 1.6rem); }
}

/* Deskripsi pemilihan di bawah judul (kecil) */
.vote-body .bl-desc {
  margin: 2px 0 0; font-size: .72rem; line-height: 1.3; color: #d5deef; max-width: 70ch;
  display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; line-clamp: 2; overflow: hidden;
}
@media (max-width: 575.98px) { .vote-body .bl-desc { -webkit-line-clamp: 1; line-clamp: 1; } }

/* ---------- Dashboard Pemilihan (Kepala Sekolah) ---------- */
.board-body .bd-card { border: 2px solid var(--pq-g); }
.board-body .bd-card::after {
  content: ''; position: absolute; inset: 5px; z-index: 1; pointer-events: none;
  border: 1.5px solid rgba(217, 178, 95, .85); border-radius: 12px;
}
.board-body .bd-info {
  display: flex; flex-direction: column; gap: 4px; padding: 30px 8px 8px;
  background: linear-gradient(to top, rgba(4, 8, 20, .92) 0%, rgba(4, 8, 20, .55) 60%, rgba(4, 8, 20, 0) 100%);
}
.board-body .bd-name {
  text-transform: uppercase; letter-spacing: .05em; font-weight: 800; color: #fff; line-height: 1.15;
  font-family: Georgia, 'Times New Roman', serif; text-shadow: 0 1px 2px rgba(0, 0, 0, .7);
}
.board-body .bd-role { color: var(--pq-g); }
.board-body .bd-cls { color: #ecdcb8; }
.board-body .bd-photos.pair ~ .bd-info { display: grid; grid-template-columns: 1fr 1fr; gap: 5px; }

@supports (width: 1cqw) {
  .board-body .bd-name { font-size: clamp(.56rem, min(5.4cqw, 4.6cqh), 1.3rem); }
  .board-body .bd-photos.pair ~ .bd-info .bd-name { font-size: clamp(.5rem, min(3.9cqw, 3.4cqh), 1rem); }
  .board-body .bd-info { padding-top: clamp(22px, 12cqh, 60px); }
}

.board-body .bd-desc2 {
  margin: 0 0 3px; font-size: .74rem; line-height: 1.3; color: #d5deef;
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# ---- arena/show.php ----
$P_ShCssOld = '<link rel="stylesheet" href="<?= e(url(''/assets/css/arena-fix.css'')) ?>?v=33">'
$P_ShCssNew = $P_ShCssOld + "`n" + '<link rel="stylesheet" href="<?= e(url(''/assets/css/arena-polish.css'')) ?>?v=34">'
$P_ShJsOld  = '<script src="<?= e(url(''/assets/js/arena.js'')) ?>?v=33"></script>'
$P_ShJsNew  = '<script src="<?= e(url(''/assets/js/arena.js'')) ?>?v=34"></script>'

# ---- arena.js: masa misterius ----
$P_ViewOld = 'function view(cs) {'
$P_ViewNew = "function view(cs) {`n    if (mystOn) { counts = cs; return; }   // NESTA-FASE34: papan dibekukan saat masa misterius"

$P_CallOld = 'view(cs.slice());'
$P_CallNew = 'if (p >= MYST) { startMyst(); } else { view(cs.slice()); }'

$P_StartCatOld = "show('board'); setHead(c); setMode(finalDiff(c)); setBadge('LIVE');"
$P_StartCatNew = "endMyst(); show('board'); setHead(c); setMode(finalDiff(c)); setBadge('LIVE');"

$P_EndOld = "setBadge('FINAL'); boom(0.4);"
$P_EndNew = "setBadge(mystOn ? 'DIKUNCI' : 'FINAL'); boom(0.4);"

$P_MystOld = 'function afterCount(c) {'
$P_MystNew = @'
// NESTA-FASE34: masa misterius - di bagian akhir hitungan angka disembunyikan dan urutan diacak
  var mystOn = false, mystTimer = 0;
  var MYST = (S.reveal === false) ? 2 : 0.8;   // 0.8 = misterius dimulai di 80% hitungan. Ubah angka ini bila perlu.
  function shuffleRows() {
    var n = rows.length, ix = [], i, j, t;
    for (i = 0; i < n; i++) { ix.push(i); }
    for (i = n - 1; i > 0; i--) { j = Math.floor(Math.random() * (i + 1)); t = ix[i]; ix[i] = ix[j]; ix[j] = t; }
    rows.forEach(function (x, k) {
      x.r.style.transform = 'translateY(' + (ix[k] * rowH) + 'px)';
      x.fill.style.width = (25 + Math.random() * 65) + '%';
    });
    tone(300 + Math.random() * 300, 0.08, 0.03, 'triangle');
  }
  function startMyst() {
    if (mystOn) { return; }
    mystOn = true;
    root.classList.add('ar-mystery');
    setBadge('???');
    var nr = byId('ar-narr'); nr.textContent = 'PERHITUNGAN DIKUNCI... TEBAK SIAPA PEMENANGNYA!'; nr.className = 'ar-narr lv3';
    byId('ar-lead').textContent = '?'; byId('ar-gap').textContent = '???'; byId('ar-over').hidden = true;
    rows.forEach(function (x) {
      x.v.textContent = '???'; x.p.textContent = '??%'; x.rk.textContent = '#?'; x.mv.textContent = '';
      x.r.classList.remove('lead');
    });
    flash(); boom(0.5);
    shuffleRows();
    mystTimer = window.setInterval(shuffleRows, 1100);
  }
  function stopShuffle() { window.clearInterval(mystTimer); }
  function endMyst() {
    stopShuffle();
    if (!mystOn) { return; }
    mystOn = false;
    root.classList.remove('ar-mystery');
  }

  function afterCount(c) {
'@
$P_MystNew = $P_MystNew.TrimEnd("`r","`n")

$P_FinalOld = 'function showFinal() {'
$P_FinalNew = "function showFinal() {`n    endMyst();   // NESTA-FASE34"
$P_SuspOld  = 'function suspense(c) {'
$P_SuspNew  = "function suspense(c) {`n    stopShuffle();   // NESTA-FASE34"

# ---- Surat suara ----
$P_BlLinkOld = '<div id="ballot" class="bl" data-total="<?= (int) $total ?>">'
$P_BlLinkNew = '<link rel="stylesheet" href="<?= e(url(''/assets/css/plaque.css'')) ?>?v=34">' + "`n" + $P_BlLinkOld
$P_BlTitleOld = '<h1 class="bl-title"><?= e($row[''election_name'']) ?></h1>'
$P_BlTitleNew = $P_BlTitleOld + "`n      " + '<?php if (!empty($row[''election_desc''])): ?><p class="bl-desc" title="<?= e($row[''election_desc'']) ?>"><?= e(mb_strimwidth((string) $row[''election_desc''], 0, 220, ''...'')) ?></p><?php endif; ?>'

$P_VsOld = 'e.election_name, e.status AS election_status, e.start_at, e.end_at,'
$P_VsNew = 'e.election_name, e.description AS election_desc, e.status AS election_status, e.start_at, e.end_at,'

# ---- Dashboard Pemilihan ----
$P_BdLayOld = '<?= \App\Services\BrandService::head() ?>'
$P_BdLayNew = $P_BdLayOld + "`n" + '<link href="<?= e(url(''/assets/css/plaque.css'')) ?>?v=34" rel="stylesheet">'
$P_BdTitleOld = '<h1 class="bd-title"><?= e($e[''election_name'']) ?></h1>'
$P_BdTitleNew = $P_BdTitleOld + "`n      " + '<?php $dsc2 = trim((string) ($e[''description''] ?? '''')); if ($dsc2 !== ''''): ?><div class="bd-desc2" title="<?= e($dsc2) ?>"><?= e($dsc2) ?></div><?php endif; ?>'

# ---- Berita Acara ----
$P_KopCssOld = '.kop{text-align:center;border-bottom:2px solid #1f4e94;padding-bottom:8px;margin-bottom:12px;}'
$P_KopCssNew = '.kop{text-align:center;border-bottom:4px double #111;padding-bottom:8px;margin-bottom:12px;}' + "`n" +
               '.kopt{width:100%;border-collapse:collapse;} .kopl,.kopr{width:90px;vertical-align:middle;} .kopl{text-align:left;} .kopr{text-align:right;} .kopc{text-align:center;vertical-align:middle;}'
$P_KopOpenOld = '$h = ''<div class="kop">'' . BrandService::pdfLogos();'
$P_KopOpenNew = '$h = ''<div class="kop">'' . self::kopOpen();'
$P_KopCloseOld = '$h .= ''<div class="title">BERITA ACARA PEMILIHAN</div><div class="sub">'' . e((string) $e[''election_name'']) . ''</div></div>'';'
$P_KopCloseNew = '$h .= ''<div class="title">BERITA ACARA PEMILIHAN</div><div class="sub">'' . e((string) $e[''election_name'']) . ''</div>'' . self::kopClose() . ''</div>'';'
$P_WrapOld = 'private static function wrap(string $body): string'
$P_WrapNew = @'
/** Logo untuk kop (NESTA-FASE34): satu gambar per kunci (logo_school / logo_app). */
    private static function logoImg(string $key): string
    {
        $n = (string) (BrandService::all()[$key] ?? '');
        if ($n === '') {
            return '';
        }
        $p = CardAssetService::path($n);
        if (!is_file($p)) {
            return '';
        }
        $bin = @file_get_contents($p);
        if ($bin === false) {
            return '';
        }
        $mime = str_ends_with($n, '.png') ? 'png' : 'jpeg';
        return '<img src="data:image/' . $mime . ';base64,' . base64_encode($bin) . '" style="height:62px;">';
    }

    /** Pembuka kop: logo sekolah di KIRI, lalu sel tengah untuk tulisan. */
    private static function kopOpen(): string
    {
        return '<table class="kopt"><tr><td class="kopl">' . self::logoImg('logo_school') . '</td><td class="kopc">';
    }

    /** Penutup kop: logo aplikasi di KANAN. */
    private static function kopClose(): string
    {
        return '</td><td class="kopr">' . self::logoImg('logo_app') . '</td></tr></table>';
    }

    private static function wrap(string $body): string
'@
$P_WrapNew = $P_WrapNew.TrimEnd("`r","`n")

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 34 | Arena, papan nama calon, deskripsi, kop berita acara' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 33'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('public\assets\js\arena.js','public\assets\css\arena-fix.css','app\Views\arena\show.php','app\Views\voting\ballot.php','app\Services\VotingService.php','app\Views\layouts\board.php','app\Views\board\show.php','app\Services\MinutesService.php')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Pastikan Fase 13, 17, 32, dan 33 sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/arena-polish.css' $A_ArenaPolish 'sembunyikan garis scroll arena + gaya masa misterius'
    Write-Full 'public/assets/css/plaque.css'       $A_Plaque      'papan nama calon + deskripsi pemilihan'

    Show-Step 3 'Menambal file yang sudah ada'
    # Arena
    Patch-File 'app/Views/arena/show.php' $P_ShCssOld $P_ShCssNew 'memuat arena-polish.css' 'arena-polish.css'
    Patch-File 'app/Views/arena/show.php' $P_ShJsOld  $P_ShJsNew  'arena.js versi 34' "arena.js')) ?>?v=34"
    Patch-File 'public/assets/js/arena.js' $P_ViewOld $P_ViewNew 'papan beku saat misterius' 'mystOn) { counts = cs'
    Patch-File 'public/assets/js/arena.js' $P_CallOld $P_CallNew 'masuk masa misterius di 80%' 'startMyst(); } else'
    Patch-File 'public/assets/js/arena.js' $P_StartCatOld $P_StartCatNew 'reset misterius tiap kategori' 'endMyst(); show('
    Patch-File 'public/assets/js/arena.js' $P_EndOld  $P_EndNew  'badge DIKUNCI, hasil tetap rahasia' "mystOn ? 'DIKUNCI'"
    Patch-File 'public/assets/js/arena.js' $P_MystOld $P_MystNew 'fungsi masa misterius' 'NESTA-FASE34: masa misterius'
    Patch-File 'public/assets/js/arena.js' $P_FinalOld $P_FinalNew 'bersihkan misterius di hasil akhir' 'endMyst();   // NESTA-FASE34'
    Patch-File 'public/assets/js/arena.js' $P_SuspOld $P_SuspNew 'hentikan acak saat suspense' 'stopShuffle();   // NESTA-FASE34'
    # Surat suara
    Patch-File 'app/Views/voting/ballot.php' $P_BlLinkOld  $P_BlLinkNew  'memuat plaque.css' 'plaque.css'
    Patch-File 'app/Views/voting/ballot.php' $P_BlTitleOld $P_BlTitleNew 'deskripsi di bawah judul' 'bl-desc'
    Patch-File 'app/Services/VotingService.php' $P_VsOld $P_VsNew 'ambil deskripsi pemilihan dari database' 'election_desc'
    # Dashboard Pemilihan
    Patch-File 'app/Views/layouts/board.php' $P_BdLayOld $P_BdLayNew 'memuat plaque.css' 'plaque.css'
    Patch-File 'app/Views/board/show.php' $P_BdTitleOld $P_BdTitleNew 'deskripsi di bawah judul' 'bd-desc2'
    # Berita acara
    Patch-File 'app/Services/MinutesService.php' $P_KopCssOld   $P_KopCssNew   'CSS kop: garis ganda + tabel logo' 'kopt{'
    Patch-File 'app/Services/MinutesService.php' $P_KopOpenOld  $P_KopOpenNew  'kop: logo kiri' 'self::kopOpen()'
    Patch-File 'app/Services/MinutesService.php' $P_KopCloseOld $P_KopCloseNew 'kop: logo kanan' 'self::kopClose()'
    Patch-File 'app/Services/MinutesService.php' $P_WrapOld     $P_WrapNew     'fungsi logoImg/kopOpen/kopClose' 'function kopOpen'

    Show-Step 4 'Memeriksa hasil'
    if ($php) {
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $o = & $php -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { Say-Warn ('Sintaks bermasalah: ' + $f + ' : ' + ($o -join ' ')) }
        }
    }
    $node = Find-Tool 'node' @()
    if ($node) {
        & $node --check (Join-Path $ProjectRoot 'public\assets\js\arena.js') 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Say-Ok 'arena.js bebas kesalahan sintaks' } else { Say-Warn 'arena.js bermasalah sintaks.' }
    }
    $checks = @(
        @('public/assets/js/arena.js', 'NESTA-FASE34: masa misterius', 'arena.js: masa misterius terpasang'),
        @('app/Views/arena/show.php', 'arena-polish.css', 'arena: scrollbar disembunyikan'),
        @('app/Views/voting/ballot.php', 'bl-desc', 'surat suara: deskripsi terpasang'),
        @('app/Services/VotingService.php', 'election_desc', 'VotingService mengambil deskripsi'),
        @('app/Views/layouts/board.php', 'plaque.css', 'dashboard pemilihan memuat plaque.css'),
        @('app/Views/board/show.php', 'bd-desc2', 'dashboard pemilihan: deskripsi terpasang'),
        @('app/Services/MinutesService.php', 'function kopOpen', 'berita acara: logo kiri-kanan terpasang')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/arena-polish.css','/assets/css/plaque.css','/assets/js/arena.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    }
    $rs = New-RestoreScript
    Say-Ok ('Skrip pemulihan: ' + $rs)
    Write-Host ''
    Write-Host '  FASE 34 SELESAI. Tekan Ctrl+F5 di browser (HP: tutup tab lalu buka lagi).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
