<#
.SYNOPSIS
    NESTA E-VOTING - Fase 27: Scan tangan lebih cepat, PIN tanpa pop-up simpan password (layar penuh aman),
    kata-kata bergantian di layar "Dan pemenangnya adalah" mengikuti winner.mp3

.DESCRIPTION
    TIDAK ADA perubahan database, rute, maupun PHP controller.
    File lama dicadangkan ke storage\cache\backup-fase27-...
    Aman dijalankan berulang kali. Syarat: Fase 22 - 26 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-7])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase27-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
#  CSS
# =====================================================================
$A_QuietCss = @'
/* NESTA-FASE27 - kolom PIN berupa teks yang ditampilkan sebagai titik (bukan type=password),
   sehingga browser tidak menawarkan "Simpan password" yang membuat layar penuh keluar. */
.pin-input.pin-mask { -webkit-text-security: disc; text-security: disc; }
'@

$A_SayCss = @'
/* NESTA-FASE27 - kata-kata bergantian di layar "Dan pemenangnya adalah". */
@keyframes rvsay {
  0%   { opacity: 0; transform: scale(.6); filter: blur(8px); }
  60%  { opacity: 1; transform: scale(1.06); filter: blur(0); }
  100% { opacity: 1; transform: scale(1); }
}
.rv-panel[data-step="drum"] .rv-bigtitle.rv-say {
  animation: rvsay .55s cubic-bezier(.2, .9, .3, 1.2) both;
  min-height: 2.4em; display: flex; align-items: center; justify-content: center;
}
@media (prefers-reduced-motion: reduce) { .rv-panel[data-step="drum"] .rv-bigtitle.rv-say { animation: none; } }
'@

# =====================================================================
#  JS: announce baru (reveal.js)
# =====================================================================
$P_AnnRegex = '(?s)  function announce\(cat\) \{.*?\n  \}(?=\n)'
$P_AnnNew = @'
  function announce(cat) {   // NESTA-FASE27: kata-kata berganti mengikuti irama winner.mp3
    byId('rv-drum-cat').textContent = cat.name;
    var tx = byId('rv-drum-text');
    var lines = [
      [0,    'Seluruh suara telah dihitung...'],
      [0.17, 'Tibalah saat yang dinantikan...'],
      [0.34, 'Siapakah yang akan terpilih?'],
      [0.52, 'Tahan napas Anda...'],
      [0.70, 'Dan pemenangnya adalah...']
    ];
    var timers = [];
    function say(t, hard) {
      if (!tx) { return; }
      tx.textContent = t;
      tx.classList.remove('rv-say'); void tx.offsetWidth; tx.classList.add('rv-say');
      thump(hard ? 0.5 : 0.3);
      if (hard) { flash(); }
    }
    function schedule(ms) {
      lines.forEach(function (l, i) {
        timers.push(wait(Math.round(ms * l[0]), function () { say(l[1], i === lines.length - 1); }));
      });
    }
    function clearAll() { timers.forEach(function (t) { window.clearTimeout(t); }); timers = []; }
    if (tx) { tx.textContent = lines[0][1]; }
    show('drum');
    var moved = false, safety = 0;
    function go() {
      if (moved) { return; }
      moved = true;
      clearAll();
      window.clearTimeout(safety);
      showWinner(cat);
    }
    function synth() {   // cadangan bila winner.mp3 tidak ada / diblokir
      if (moved) { return; }
      clearAll();
      snareRoll(3400);
      riser(3.4);
      schedule(3400);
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
      var len = (isFinite(winA.duration) && winA.duration > 0) ? winA.duration * 1000 : 12000;
      schedule(len);
      safety = wait(len + 2500, go);
    } else {
      synth();
    }
  }
'@
$P_AnnNew = $P_AnnNew.TrimEnd("`r","`n")

# =====================================================================
#  Tambalan lain
# =====================================================================
$P_PinRegex = '(?s)<input id="pin" name="pin" type="password".*?>'
$P_PinNew = @'
<input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="6"
               class="pin-input pin-mask" placeholder="PIN 6 angka" autocomplete="one-time-code"
               autocapitalize="off" autocorrect="off" spellcheck="false"
               data-lpignore="true" data-1p-ignore="true" data-form-type="other" autofocus>
'@
$P_PinNew = $P_PinNew.TrimEnd("`r","`n")

$P_ScanFixLink = '<link rel="stylesheet" href="<?= e(url(''/assets/css/scanfix.css'')) ?>?v=26">'
$P_QuietLink   = $P_ScanFixLink + "`n      " + '<link rel="stylesheet" href="<?= e(url(''/assets/css/scanquiet.css'')) ?>?v=27">'

$P_StageVerRegex = 'ceremony\.js''\)\) \?>(\?v=\d+)?'
$P_StageVerNew   = 'ceremony.js'')) ?>?v=27'

$P_InputOld = "var input = document.getElementById('pin');"
$P_InputNew = @'
var input = document.getElementById('pin');
  // NESTA-FASE27: bila browser tidak mendukung titik-titik pada teks biasa, pakai mode password
  if (input && !(window.CSS && CSS.supports && (CSS.supports('-webkit-text-security', 'disc') || CSS.supports('text-security', 'disc')))) {
    input.type = 'password';
    input.setAttribute('autocomplete', 'new-password');
  }
'@
$P_InputNew = $P_InputNew.TrimEnd("`r","`n")

$P_DurRegex   = 'var DUR = \d+;'
$P_DurNew     = 'var DUR = 1000;'
$P_RunOld     = 'setTimeout(runCount, 1300);'
$P_RunNew     = 'setTimeout(runCount, 500);'

$P_DrumOld = '<h2 class="rv-bigtitle rv-pulse">Dan pemenangnya adalah</h2>'
$P_DrumNew = '<h2 class="rv-bigtitle rv-say" id="rv-drum-text">Dan pemenangnya adalah</h2>'

$P_FixLink = '<link rel="stylesheet" href="<?= e(url(''/assets/css/reveal-fix.css'')) ?>?v=26">'
$P_SayLink = $P_FixLink + "`n" + '<link rel="stylesheet" href="<?= e(url(''/assets/css/reveal-say.css'')) ?>?v=27">'

$P_RvVerRegex = 'reveal\.js''\)\) \?>\?v=\d+'
$P_RvVerNew   = 'reveal.js'')) ?>?v=27'

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 27 | Scan cepat, PIN tanpa pop-up, kata-kata pemenang' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 22 - 26'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\results\reveal.php','public\assets\js\ceremony.js','public\assets\js\reveal.js','public\assets\css\scanfix.css','public\assets\css\reveal-fix.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22 sampai 26.') }
    }

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/scanquiet.css' $A_QuietCss 'titik-titik pada kolom PIN tanpa type=password'
    Write-Full 'public/assets/css/reveal-say.css' $A_SayCss  'animasi kata-kata di layar pemenang'

    Show-Step 3 'Menambal JavaScript dan tampilan'
    Patch-File 'app/Views/ceremony/stage.php' $P_PinRegex $P_PinNew 'kolom PIN bukan type=password (tidak ada pop-up simpan password)' -Regex -Guard 'pin-mask'
    Patch-File 'app/Views/ceremony/stage.php' $P_ScanFixLink $P_QuietLink 'memuat scanquiet.css' -Guard 'scanquiet.css'
    Patch-File 'app/Views/layouts/stage.php'  $P_StageVerRegex $P_StageVerNew 'ceremony.js versi 27' -Regex -Guard "ceremony.js')) ?>?v=27"
    Patch-File 'public/assets/js/ceremony.js' $P_InputOld $P_InputNew 'cadangan untuk browser tanpa text-security' -Guard 'NESTA-FASE27: bila browser'
    Patch-File 'public/assets/js/ceremony.js' $P_DurRegex $P_DurNew 'scan cukup ditahan sekitar 1 detik' -Regex -Guard 'var DUR = 1000;'
    Patch-File 'public/assets/js/ceremony.js' $P_RunOld $P_RunNew 'jeda setelah 100% dipersingkat' -Guard 'setTimeout(runCount, 500);'
    Patch-File 'app/Views/results/reveal.php' $P_DrumOld $P_DrumNew 'judul layar pemenang dapat berganti kata' -Guard 'rv-drum-text'
    Patch-File 'app/Views/results/reveal.php' $P_FixLink $P_SayLink 'memuat reveal-say.css' -Guard 'reveal-say.css'
    Patch-File 'app/Views/results/reveal.php' $P_RvVerRegex $P_RvVerNew 'reveal.js versi 27' -Regex -Guard "reveal.js')) ?>?v=27"
    Patch-File 'public/assets/js/reveal.js'   $P_AnnRegex $P_AnnNew 'kata-kata berganti mengikuti irama winner.mp3' -Regex -Guard 'NESTA-FASE27: kata-kata'
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa hasil'
    $checks = @(
        @('app/Views/ceremony/stage.php', 'pin-mask',                  'kolom PIN tanpa type=password'),
        @('public/assets/js/ceremony.js', 'var DUR = 1000;',           'scan ~1 detik'),
        @('app/Views/results/reveal.php', 'rv-drum-text',              'judul layar pemenang siap berganti kata'),
        @('public/assets/js/reveal.js',   'NESTA-FASE27: kata-kata',   'kata-kata mengikuti winner.mp3')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/scanquiet.css','/assets/css/reveal-say.css','/assets/js/ceremony.js','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 27 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Lama menahan scan : public\assets\js\ceremony.js, "var DUR = 1000;" (milidetik).' -ForegroundColor Green
    Write-Host '  Ubah kata-kata    : public\assets\js\reveal.js, daftar "lines" di function announce.' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }