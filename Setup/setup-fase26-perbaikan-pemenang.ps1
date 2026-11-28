<#
.SYNOPSIS
    NESTA E-VOTING - Fase 26: Garis scroll hilang, suara winner.mp3 di "Dan pemenangnya adalah",
    scan tangan cepat (tahan ~2 detik), jempol utuh, nomor calon tidak terpotong

.DESCRIPTION
    1. Layar "Dan pemenangnya adalah": garis geser (scrollbar) hilang, huruf diperkecil agar pas.
    2. Layar itu memutar winner.mp3; tulisan TETAP tampil sampai lagunya berhenti,
       baru pindah ke layar pemenang (lalu champions.mp3 diputar seperti Fase 25).
       Jika winner.mp3 tidak ada, dipakai drumroll buatan 3,5 detik.
    3. Scan tangan: cukup TAHAN sekitar 2 detik (bukan 8 detik). Toleransi sentuhan terputus 1,5 detik.
    4. Gambar tangan scan digambar ulang sebagai satu bentuk utuh, jempol selalu tampil.
    5. Nomor calon di layar perhitungan diberi ruang di atas agar tidak terpotong.

    Cara menaruh winner.mp3: letakkan di folder yang sama dengan skrip ini (atau di Downloads / Desktop),
    skrip akan menyalinnya ke public\assets\sounds\winner.mp3. Atau pakai -WinnerSource "C:\lokasi\winner.mp3".

    TIDAK ADA perubahan database, rute, maupun PHP controller.
    File lama dicadangkan ke storage\cache\backup-fase26-...
    Aman dijalankan berulang kali. Syarat: Fase 22 - 25 sudah dijalankan.
#>

param(
    [string]$BasePath      = 'C:\laragon\www',
    [string]$ProjectName   = 'nesta-evoting',
    [string]$WinnerSource  = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-6])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase26-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Warnings = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/5 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
}
function Get-HttpStatus { param([string]$Url)
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop).StatusCode }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    $dest = Join-Path $BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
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
        if (-not (($old -match $MARK_RE) -or $Force)) { Say-Warn "$Rel sudah Anda ubah sendiri, dilewati (pakai -Force)."; return }
        if (($old -replace "`r`n", "`n") -eq $c) { Write-Host "  [=] $Rel (sudah sama)" -ForegroundColor DarkGray; return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [~] $Rel (DIGANTI) - $Note" -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex,[string]$Guard='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn "$Rel tidak ditemukan."; return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) { Say-Warn "$Rel sudah Anda ubah sendiri, tidak ditambal (pakai -Force)."; return }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if (($Guard -ne '' -and $text.Contains($Guard)) -or $text.Contains($newN)) {
        Write-Host "  [=] $Rel (tambalan sudah terpasang: $Note)" -ForegroundColor DarkGray; return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
}
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}

# =====================================================================
#  CSS layar perhitungan
# =====================================================================
$A_RevealFixCss = @'
/* NESTA-FASE26 - tanpa garis geser di layar judul / "Dan pemenangnya adalah", nomor calon tidak terpotong.
   Dimuat SETELAH reveal-fit.css. */
@keyframes rvpop  { from { opacity: 0; transform: scale(.7); } to { opacity: 1; transform: none; } }
@keyframes rvbeat { 0%, 100% { transform: scale(1); } 50% { transform: scale(1.03); } }

/* Tidak ada geser kiri-kanan di semua panel */
.rv-panel { overflow-x: hidden; }

/* Judul babak dan "Dan pemenangnya adalah": tanpa geser sama sekali, huruf pas di layar */
.rv-panel[data-step="drum"], .rv-panel[data-step="title"] { overflow: hidden; max-width: 1000px; }
.rv-panel[data-step="drum"] .rv-bigtitle,
.rv-panel[data-step="title"] .rv-bigtitle {
  font-size: clamp(1.8rem, 6vh, 4rem); max-width: 100%; letter-spacing: 0; overflow-wrap: break-word;
  animation: rvpop .8s ease both;
}
.rv-panel[data-step="drum"] .rv-pulse { animation: rvpop .8s ease both, rvbeat 1.1s ease-in-out .8s infinite; }

/* Nomor calon: beri ruang di atas dan kiri supaya lencana tidak terpotong */
.rv-cands { padding: 24px 14px 6px; }
.rv-c-no { top: -14px; left: -8px; z-index: 2; }
'@

# =====================================================================
#  CSS scan tangan (jempol utuh)
# =====================================================================
$A_ScanFixCss = @'
/* NESTA-FASE26 - tangan scan digambar sebagai satu bentuk utuh (jari + jempol). */
.hx-hand-out { fill: #7dd3fc; stroke: #e0f2fe; stroke-width: 8; stroke-linejoin: round; stroke-opacity: .9; }
.hx-hand-in  { fill: url(#hxHandG); stroke: none; }
.hx-handg { opacity: .5; transition: opacity .2s ease; }
.hx-wrap.holding .hx-handg { opacity: 1; }
'@

# =====================================================================
#  Tambalan
# =====================================================================

# --- stage.php: tangan utuh ---
$P_HandRegex = '(?s)<g filter="url\(#hxGlow\)">.*?</g>'
$P_HandNew = @'
<defs>
            <linearGradient id="hxHandG" gradientUnits="userSpaceOnUse" x1="0" y1="110" x2="0" y2="310">
              <stop offset="0" stop-color="#7dd3fc"/>
              <stop offset="1" stop-color="#0ea5e9"/>
            </linearGradient>
            <g id="hxShape">
              <rect x="148" y="200" width="108" height="108" rx="44"/>
              <rect x="152" y="142" width="23" height="110" rx="11.5"/>
              <rect x="179" y="116" width="23" height="136" rx="11.5"/>
              <rect x="206" y="124" width="23" height="128" rx="11.5"/>
              <rect x="233" y="162" width="21" height="92" rx="10.5"/>
              <rect x="121" y="204.5" width="26" height="101" rx="13" transform="rotate(-44 134 255)"/>
            </g>
          </defs>
          <g class="hx-handg" filter="url(#hxGlow)">
            <use href="#hxShape" class="hx-hand-out"/>
            <use href="#hxShape" class="hx-hand-in"/>
          </g>
'@
$P_HandNew = $P_HandNew.TrimEnd("`r","`n")

$P_LockOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanlock.css')) ?>?v=25">
'@
$P_LockNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanlock.css')) ?>?v=25">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanfix.css')) ?>?v=26">
'@

$P_StageVerRegex = @'
ceremony\.js'\)\) \?>(\?v=\d+)?
'@
$P_StageVerNew = @'
ceremony.js')) ?>?v=26
'@

# --- reveal.php ---
$P_FitOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fit.css')) ?>?v=25">
'@
$P_FitNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fit.css')) ?>?v=25">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fix.css')) ?>?v=26">
'@
$P_RvVerRegex = @'
reveal\.js'\)\) \?>\?v=\d+
'@
$P_RvVerNew = @'
reveal.js')) ?>?v=26
'@

# --- ceremony.js: scan cepat ---
$P_DurRegex   = 'var DUR = \d+;'
$P_DurNew     = 'var DUR = 2000;'
$P_GraceRegex = 'var GRACE = \d+;'
$P_GraceNew   = 'var GRACE = 1500;'

# --- reveal.js: winner.mp3 di "Dan pemenangnya adalah" ---
$P_AnnRegex = '(?s)  function announce\(cat\) \{.*?\n  \}(?=\n)'
$P_AnnNew = @'
  function announce(cat) {   // NESTA-FASE26: winner.mp3 diputar; tulisan bertahan sampai lagunya berhenti
    byId('rv-drum-cat').textContent = cat.name;
    show('drum');
    var moved = false, safety = 0;
    function go() {
      if (moved) { return; }
      moved = true;
      window.clearTimeout(safety);
      showWinner(cat);
    }
    function synth() {   // cadangan bila winner.mp3 tidak ada / diblokir
      if (moved) { return; }
      snareRoll(3400);
      riser(3.4);
      window.clearTimeout(safety);
      safety = wait(3500, go);
    }
    if (usable(winA) && !muted) {
      try { winA.currentTime = 0; } catch (e) { /* abaikan */ }
      winA.volume = 1;
      winA.onended = go;
      winA.onerror = synth;
      var p = winA.play();
      if (p && p.catch) { p.catch(synth); }
      var len = (isFinite(winA.duration) && winA.duration > 0) ? winA.duration * 1000 : 20000;
      safety = wait(len + 2500, go);   // pengaman bila 'ended' tidak pernah datang
    } else {
      synth();
    }
  }
'@
$P_AnnNew = $P_AnnNew.TrimEnd("`r","`n")

$P_SfxRegex = 'playWinnerSfx\(\);[^\n]*'
$P_SfxNew   = "if (!usable(winA) || muted) { crash(); fanfare(); }   // winner.mp3 sudah diputar di layar sebelumnya"
$P_ChampOld = 'wait(1700, startChamp);'
$P_ChampNew = 'wait(700, startChamp);'

foreach ($n in 'P_LockOld','P_LockNew','P_StageVerRegex','P_StageVerNew','P_FitOld','P_FitNew','P_RvVerRegex','P_RvVerNew') {
    Set-Variable -Name $n -Value ((Get-Variable -Name $n -ValueOnly).TrimEnd("`r","`n"))
}

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 26 | Suara winner.mp3, scan cepat, jempol utuh, tanpa garis geser' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 22 - 25'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\results\reveal.php','public\assets\js\ceremony.js','public\assets\js\reveal.js','public\assets\css\scanlock.css','public\assets\css\reveal-fit.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22 sampai 25.') }
    }

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/reveal-fix.css' $A_RevealFixCss 'tanpa garis geser, huruf pas, nomor calon tidak terpotong'
    Write-Full 'public/assets/css/scanfix.css'    $A_ScanFixCss    'gaya tangan utuh dengan jempol'

    Show-Step 3 'Menambal JavaScript dan tampilan'
    Patch-File 'app/Views/ceremony/stage.php' $P_HandRegex $P_HandNew 'tangan digambar utuh (jempol tidak hilang)' -Regex -Guard 'hxShape'
    Patch-File 'app/Views/ceremony/stage.php' $P_LockOld   $P_LockNew 'memuat scanfix.css' -Guard 'scanfix.css'
    Patch-File 'app/Views/layouts/stage.php'  $P_StageVerRegex $P_StageVerNew 'ceremony.js versi 26' -Regex -Guard '?v=26'
    Patch-File 'public/assets/js/ceremony.js' $P_DurRegex   $P_DurNew   'scan cukup ditahan sekitar 2 detik' -Regex -Guard 'var DUR = 2000;'
    Patch-File 'public/assets/js/ceremony.js' $P_GraceRegex $P_GraceNew 'toleransi sentuhan terputus 1,5 detik' -Regex -Guard 'var GRACE = 1500;'
    Patch-File 'public/assets/js/reveal.js'   $P_AnnRegex   $P_AnnNew   'winner.mp3 di layar "Dan pemenangnya adalah" sampai selesai' -Regex -Guard 'winA.onended = go'
    Patch-File 'public/assets/js/reveal.js'   $P_SfxRegex   $P_SfxNew   'suara buatan hanya bila winner.mp3 tidak ada' -Regex -Guard 'winner.mp3 sudah diputar di layar sebelumnya'
    Patch-File 'public/assets/js/reveal.js'   $P_ChampOld   $P_ChampNew 'lagu champions mulai lebih cepat setelah pemenang tampil' -Guard 'wait(700, startChamp);'
    Patch-File 'app/Views/results/reveal.php' $P_FitOld     $P_FitNew   'memuat reveal-fix.css' -Guard 'reveal-fix.css'
    Patch-File 'app/Views/results/reveal.php' $P_RvVerRegex $P_RvVerNew 'reveal.js versi 26' -Regex -Guard "reveal.js')) ?>?v=26"
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Menyalin winner.mp3'
    $sndDir = Join-Path $ProjectRoot 'public\assets\sounds'
    if (-not (Test-Path $sndDir)) { New-Item -ItemType Directory -Path $sndDir -Force | Out-Null }
    $target = Join-Path $sndDir 'winner.mp3'
    $cands = @()
    if ($WinnerSource -ne '') { $cands += $WinnerSource }
    if ($PSScriptRoot) { $cands += (Join-Path $PSScriptRoot 'winner.mp3') }
    $cands += (Join-Path $env:USERPROFILE 'Downloads\winner.mp3')
    $cands += (Join-Path $env:USERPROFILE 'Desktop\winner.mp3')
    $src = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if ($src) {
        if ((-not (Test-Path $target)) -or $WinnerSource -ne '') {
            Copy-Item $src $target -Force
            Say-Ok ('winner.mp3 disalin dari ' + $src)
        } else { Say-Ok 'winner.mp3 sudah ada di public\assets\sounds (tidak ditimpa; pakai -WinnerSource untuk mengganti)' }
    }
    elseif (Test-Path $target) { Say-Ok 'winner.mp3 sudah ada di public\assets\sounds' }
    else { Say-Warn 'winner.mp3 tidak ditemukan. Taruh di folder skrip ini lalu jalankan ulang, atau salin manual ke public\assets\sounds\winner.mp3. Sementara dipakai drumroll buatan.' }

    Show-Step 5 'Memeriksa hasil'
    $checks = @(
        @('app/Views/ceremony/stage.php', 'hxShape',              'tangan scan utuh terpasang'),
        @('app/Views/ceremony/stage.php', 'scanfix.css',          'stage.php memuat scanfix.css'),
        @('public/assets/js/ceremony.js', 'var DUR = 2000;',      'scan ~2 detik'),
        @('public/assets/js/reveal.js',   'winA.onended = go',    'winner.mp3 bertahan sampai selesai'),
        @('app/Views/results/reveal.php', 'reveal-fix.css',       'reveal.php memuat reveal-fix.css')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/reveal-fix.css','/assets/css/scanfix.css','/assets/js/ceremony.js','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 26 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Lama menahan scan : public\assets\js\ceremony.js, cari "var DUR = 2000;" (milidetik).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
