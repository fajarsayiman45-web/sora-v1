<#
.SYNOPSIS
    NESTA E-VOTING - Fase 25: Lagu champions hanya di halaman pemenang, foto calon tidak terpotong,
    ringkasan tidak menutupi copyright, scan tangan bisa dengan layar sentuh (HP/tablet/layar touch)

.DESCRIPTION
    1. Lagu champions.mp3 hanya diputar saat layar PEMENANG tampil. Saat lanjut ke perhitungan berikutnya
       atau ke Ringkasan Akhir, lagu BERHENTI.
    2. Foto calon di layar perhitungan tampil UTUH (tidak terpotong) dan menyesuaikan tinggi layar.
    3. Layar pemenang dan Ringkasan Akhir diberi ruang di bawah supaya tidak menutupi tulisan copyright.
    4. Scan tangan: bisa ditahan dengan jari / telapak tangan di layar sentuh (bukan hanya klik mouse).
       Sentuhan tidak lagi dianggap "lepas" oleh browser, dan ada toleransi 0,9 detik bila sentuhan
       sempat putus sebentar.

    File:
      BARU    public/assets/css/scanlock.css
      BARU    public/assets/css/reveal-fit.css
      TAMBAL  public/assets/js/ceremony.js        (fungsi runScan diganti)
      TAMBAL  public/assets/js/reveal.js          (3 potongan kecil: kontrol lagu champions)
      TAMBAL  app/Views/ceremony/stage.php        (memuat scanlock.css)
      TAMBAL  app/Views/layouts/stage.php         (ceremony.js versi 25)
      TAMBAL  app/Views/results/reveal.php        (memuat reveal-fit.css, reveal.js versi 25)

    TIDAK ADA perubahan database, rute, maupun PHP controller.
    File lama dicadangkan ke storage\cache\backup-fase25-...
    Aman dijalankan berulang kali. Syarat: Fase 24 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-5])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase25-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Warnings = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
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
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya."; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya."; return }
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
#  CSS: kunci sentuhan saat scan tangan
# =====================================================================
$A_ScanLockCss = @'
/* NESTA-FASE25 - agar scan tangan bisa ditahan dengan jari / telapak tangan di layar sentuh.
   Kelas "scan-lock" dipasang oleh ceremony.js hanya saat layar HAND SCAN tampil. */
.stage.scan-lock,
.stage.scan-lock * {
  touch-action: none;
  -webkit-user-select: none; user-select: none;
  -webkit-touch-callout: none; -webkit-user-drag: none;
  -webkit-tap-highlight-color: transparent;
}
.stage.scan-lock a, .stage.scan-lock button { touch-action: manipulation; }
.stage.scan-lock .hx-svg, .stage.scan-lock .hx-svg * { pointer-events: none; }
'@

# =====================================================================
#  CSS: foto utuh + ruang di bawah (copyright tidak tertutup)
# =====================================================================
$A_RevealFitCss = @'
/* NESTA-FASE25 - foto calon utuh, susunan pas layar, ruang bawah untuk copyright.
   Dimuat SETELAH reveal.css dan reveal-grid.css. */
.rv-top { padding: 6px 14px; }
.rv-main { align-items: center; padding: 4px 14px 56px; }          /* 56px = ruang untuk tulisan copyright */
.rv-panel { max-height: 100%; overflow-y: auto; scrollbar-width: thin; }
.rv-panel.rv-wide { gap: 6px; overflow: hidden; }

/* Kepala perhitungan dipadatkan agar kartu calon lebih besar */
.rv-count-head { gap: 2px 12px; }
.rv-cat { font-size: clamp(1.1rem, 3.4vh, 2rem); }
.rv-total { font-size: clamp(.9rem, 2.6vh, 1.3rem); }
.rv-prog { flex: 0 0 auto; height: 6px; }

/* Kartu calon: FOTO UTUH (contain), bukan dipotong (cover) */
.rv-c { padding: 14px 8px 8px; gap: 4px; }
.rv-c-phs { background: rgba(3, 6, 18, .75); border-radius: 14px; padding: 2px; }
.rv-c-ph, .rv-c-ph-empty {
  object-fit: contain; object-position: center center; background: rgba(3, 6, 18, .6);
}
.rv-c-name { font-size: clamp(.75rem, 1.9vh, 1.05rem); }
.rv-c-v    { font-size: clamp(1.4rem, 4.4vh, 2.8rem); }
.rv-c-pct  { font-size: clamp(.65rem, 1.6vh, .9rem); }

/* Layar pemenang: foto utuh, ukuran mengikuti tinggi layar */
.rv-win { gap: 6px; }
.rv-win-ph {
  width: auto; max-width: 42vw; height: clamp(110px, 26vh, 250px);
  object-fit: contain; background: rgba(3, 6, 18, .6); border-width: 3px;
}
.rv-win-phs .rv-win-ph + .rv-win-ph { margin-left: 8px; }
.rv-win-name { font-size: clamp(1.4rem, 4.6vh, 3rem); }
.rv-mini { max-height: 20vh; overflow: auto; }

/* Ringkasan akhir: tidak turun sampai menutupi copyright */
.rv-panel[data-step="final"] { gap: 8px; }
.rv-panel[data-step="final"] .rv-bigtitle { font-size: clamp(1.6rem, 6vh, 3.4rem); }
.rv-summary { max-height: calc(100vh - 290px); max-height: calc(100dvh - 290px); overflow-y: auto; }
.rv-sum-row { padding: 8px 14px; }
.rv-sum-name { font-size: clamp(1rem, 2.8vh, 1.3rem); }
.rv-final-btns { margin-top: 2px; }

@media (max-width: 575.98px) {
  .rv-main { padding: 2px 8px 56px; }
  .rv-summary { max-height: calc(100dvh - 330px); }
}
'@

# =====================================================================
#  JS: runScan baru (menggantikan runScan lama di ceremony.js)
# =====================================================================
$A_RunScan = @'
  function runScan() {   // NESTA-FASE25: bisa ditahan dengan jari / telapak tangan (layar sentuh) maupun mouse
    show('scan');
    stage.classList.add('scan-lock');
    var wrap = document.querySelector('.hx-wrap');
    var DUR = 8000;     // lama menahan sampai 100% (milidetik). 8000 = 8 detik.
    var GRACE = 900;    // toleransi bila sentuhan terputus sebentar (milidetik) sebelum kembali ke 0%
    var steps = [
      [0,  'Membaca telapak tangan...'],
      [25, 'Memindai pola telapak tangan...'],
      [55, 'Mencocokkan identitas Kepala Sekolah...'],
      [85, 'Memverifikasi otorisasi...']
    ];
    var HINT = 'Tempelkan dan TAHAN tangan di mana saja pada layar';
    var active = {}, holding = false, done = false;
    var elapsed = 0, startTs = 0, raf = 0, lastTen = -1, drone = null, resetTimer = 0;

    function setPct(p) {
      if (hxPct) { hxPct.textContent = String(p); }
      if (hxProg) { hxProg.value = p; }
    }
    function setMsg(p) {
      var m = steps[0][1];
      for (var i = 0; i < steps.length; i++) { if (p >= steps[i][0]) { m = steps[i][1]; } }
      if (scanText) { scanText.textContent = m; }
    }
    function isUi(t) { return !!(t && t.closest && t.closest('a, button, input, form')); }
    function activeCount() { return Object.keys(active).length; }

    setPct(0);
    if (scanText) { scanText.textContent = HINT; }

    function frame(ts) {
      if (!holding || done) { return; }
      if (!startTs) { startTs = ts - elapsed; }   // lanjut dari progres terakhir
      elapsed = ts - startTs;
      var k = Math.min(1, elapsed / DUR);
      var p = Math.floor(k * 100);
      setPct(p); setMsg(p);
      if (drone) { drone.set(p); }
      var ten = Math.floor(p / 10);
      if (ten !== lastTen && p < 100) { lastTen = ten; beep(380 + ten * 55, 0.1, 0.05); }
      if (k < 1) { raf = window.requestAnimationFrame(frame); return; }
      complete();
    }

    function press() {
      if (done) { return; }
      window.clearTimeout(resetTimer);
      if (holding) { return; }
      holding = true; startTs = 0;
      audio();
      wrap.classList.add('holding');
      if (!drone) { drone = startDrone(); }
      tone(300, 0.25, 0.08, 'sine', 0, 600);
      raf = window.requestAnimationFrame(frame);
    }

    function release() {
      if (done || !holding) { return; }
      holding = false;
      window.cancelAnimationFrame(raf);
      wrap.classList.remove('holding');
      if (drone) { drone.stop(); drone = null; }
      if (scanText) { scanText.textContent = 'Tahan terus, jangan dilepas...'; }
      // Beri toleransi singkat: jika disentuh lagi dalam GRACE, progres dilanjutkan. Jika tidak, kembali ke 0%.
      resetTimer = window.setTimeout(function () {
        if (holding || done) { return; }
        elapsed = 0; lastTen = -1;
        setPct(0);
        if (scanText) { scanText.textContent = 'Sentuhan dilepas. Diulang dari 0%. ' + HINT; }
        tone(300, 0.35, 0.08, 'sawtooth', 0, 90);
      }, GRACE);
    }

    function complete() {
      done = true; holding = false;
      window.clearTimeout(resetTimer);
      wrap.classList.remove('holding');
      stage.classList.remove('scan-lock');
      if (drone) { drone.stop(); drone = null; }
      setPct(100);
      if (scanText) { scanText.textContent = 'Identitas terverifikasi'; }
      boom(0.55);
      tone(880, 0.6, 0.1, 'triangle', 0.1); tone(1320, 0.8, 0.08, 'triangle', 0.3);
      setTimeout(runCount, 1300);
    }

    // ---- Sentuhan / klik di MANA SAJA pada layar (selain tombol) ----
    function down(ev) {
      if (done || panels.scan.hidden || isUi(ev.target)) { return; }
      if (ev.cancelable) { ev.preventDefault(); }
      active[ev.pointerId] = true;
      press();
    }
    function up(ev) {
      delete active[ev.pointerId];
      if (activeCount() === 0) { release(); }
    }
    stage.addEventListener('pointerdown', down);
    document.addEventListener('pointerup', up);
    document.addEventListener('pointercancel', up);

    // Cadangan untuk layar sentuh: jangan biarkan browser menganggap tahan lama = menu / seleksi / geser
    stage.addEventListener('touchstart', function (ev) {
      if (!done && !panels.scan.hidden && !isUi(ev.target) && ev.cancelable) { ev.preventDefault(); }
    }, { passive: false });
    document.addEventListener('touchend', function (ev) {
      if (ev.touches && ev.touches.length === 0) { active = {}; release(); }
    });
    ['contextmenu', 'selectstart', 'dragstart'].forEach(function (name) {
      stage.addEventListener(name, function (ev) { if (!done && !panels.scan.hidden) { ev.preventDefault(); } });
    });

    window.addEventListener('blur', function () { active = {}; release(); });
    var keyDown = false;
    document.addEventListener('keydown', function (ev) {
      if ((ev.key === ' ' || ev.key === 'Enter') && !ev.repeat && !panels.scan.hidden && !isUi(ev.target)) {
        ev.preventDefault(); keyDown = true; press();
      }
    });
    document.addEventListener('keyup', function (ev) {
      if ((ev.key === ' ' || ev.key === 'Enter') && keyDown) { keyDown = false; if (activeCount() === 0) { release(); } }
    });
  }
'@
$A_RunScan = $A_RunScan.TrimEnd("`r","`n")

$P_RunScanRegex = '(?s)  function runScan\(\) \{.*?(?=\n\n  // =+\n  //  COUNTDOWN)'

# ---- reveal.js: kontrol lagu champions ----
$P_Champ1Old = 'function setChampVol(v) { if (usable(champA)) { champA.volume = v; } }'
$P_Champ1New = @'
var inWinner = false;   // NESTA-FASE25: true hanya saat layar PEMENANG tampil
  function stopChamp() {
    inWinner = false;
    if (champA) { try { champA.pause(); champA.currentTime = 0; } catch (e) { /* abaikan */ } }
    if (winA) { try { winA.pause(); } catch (e) { /* abaikan */ } }
  }
  // Nama lama dipertahankan: dulu hanya mengecilkan volume, sekarang menghentikan lagu.
  function setChampVol() { stopChamp(); }
'@
$P_Champ1New = $P_Champ1New.TrimEnd("`r","`n")

$P_Champ2Old = 'function startChamp() {'
$P_Champ2New = "function startChamp() {`n    if (!inWinner) { return; }"

$P_Champ3Old = "show('winner');"
$P_Champ3New = "inWinner = true;`n    show('winner');"

# ---- tambalan tampilan ----
$P_ScanLinkOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanhold.css')) ?>?v=24">
'@
$P_ScanLinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanhold.css')) ?>?v=24">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanlock.css')) ?>?v=25">
'@
$P_StageVerRegex = @'
ceremony\.js'\)\) \?>(\?v=\d+)?
'@
$P_StageVerNew = @'
ceremony.js')) ?>?v=25
'@
$P_RvCssOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-grid.css')) ?>?v=24">
'@
$P_RvCssNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-grid.css')) ?>?v=24">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-fit.css')) ?>?v=25">
'@
$P_RvJsOld = @'
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=24"></script>
'@
$P_RvJsNew = @'
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=25"></script>
'@
foreach ($n in 'P_ScanLinkOld','P_ScanLinkNew','P_StageVerRegex','P_StageVerNew','P_RvCssOld','P_RvCssNew','P_RvJsOld','P_RvJsNew') {
    Set-Variable -Name $n -Value ((Get-Variable -Name $n -ValueOnly).TrimEnd("`r","`n"))
}

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 25 | Lagu pemenang, foto utuh, copyright, scan tangan sentuh' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 24'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\results\reveal.php','public\assets\js\ceremony.js','public\assets\js\reveal.js','public\assets\css\scanhold.css','public\assets\css\reveal-grid.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22, 23, dan 24.') }
    }

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/scanlock.css'  $A_ScanLockCss  'mencegah browser mengganggu sentuhan saat scan tangan'
    Write-Full 'public/assets/css/reveal-fit.css' $A_RevealFitCss 'foto utuh, ruang bawah untuk copyright, ringkasan tidak ke bawah'

    Show-Step 3 'Menambal JavaScript dan tampilan'
    Patch-File 'public/assets/js/ceremony.js' $P_RunScanRegex $A_RunScan 'runScan diganti: scan bisa dengan sentuhan layar' -Regex -Guard 'NESTA-FASE25: bisa ditahan'
    Patch-File 'public/assets/js/reveal.js' $P_Champ1Old $P_Champ1New 'fungsi stopChamp + penanda inWinner' -Guard 'function stopChamp'
    Patch-File 'public/assets/js/reveal.js' $P_Champ2Old $P_Champ2New 'lagu hanya mulai bila di layar pemenang' -Guard 'if (!inWinner) { return; }'
    Patch-File 'public/assets/js/reveal.js' $P_Champ3Old $P_Champ3New 'menandai layar pemenang sedang tampil' -Guard 'inWinner = true;'
    Patch-File 'app/Views/ceremony/stage.php' $P_ScanLinkOld $P_ScanLinkNew 'memuat scanlock.css' -Guard 'scanlock.css'
    Patch-File 'app/Views/layouts/stage.php'  $P_StageVerRegex $P_StageVerNew 'ceremony.js versi 25' -Regex -Guard '?v=25'
    Patch-File 'app/Views/results/reveal.php' $P_RvCssOld $P_RvCssNew 'memuat reveal-fit.css' -Guard 'reveal-fit.css'
    Patch-File 'app/Views/results/reveal.php' $P_RvJsOld  $P_RvJsNew  'reveal.js versi 25' -Guard 'reveal.js'')) ?>?v=25'
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa hasil'
    $checks = @(
        @('public/assets/js/ceremony.js', 'NESTA-FASE25: bisa ditahan',        'ceremony.js memakai scan sentuhan baru'),
        @('public/assets/js/reveal.js',   'function stopChamp',                 'reveal.js punya stopChamp'),
        @('public/assets/js/reveal.js',   'if (!inWinner) { return; }',         'lagu champions hanya di layar pemenang'),
        @('public/assets/js/reveal.js',   'inWinner = true;',                   'layar pemenang menandai inWinner'),
        @('app/Views/ceremony/stage.php', 'scanlock.css',                       'stage.php memuat scanlock.css'),
        @('app/Views/results/reveal.php', 'reveal-fit.css',                     'reveal.php memuat reveal-fit.css')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/scanlock.css','/assets/css/reveal-fit.css','/assets/js/ceremony.js','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 25 SELESAI. Tekan Ctrl+F5 di browser (di HP: tutup tab lalu buka lagi).' -ForegroundColor Green
    Write-Host '  Mengatur lama menahan  : public\assets\js\ceremony.js, cari "var DUR = 8000;".' -ForegroundColor Green
    Write-Host '  Mengatur toleransi lepas: public\assets\js\ceremony.js, cari "var GRACE = 900;".' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
