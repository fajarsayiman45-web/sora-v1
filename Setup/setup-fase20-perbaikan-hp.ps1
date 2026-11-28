<#
.SYNOPSIS
    NESTA E-VOTING - Fase 20: Tombol "Kirim Suara" tidak terjangkau di HP

.DESCRIPTION
    Gejala : di HP, tombol Kirim Suara (bilah bawah) kadang tertutup dan tidak bisa diklik,
             sedangkan halaman tidak bisa digeser (karena surat suara dikunci satu layar).

    Penyebab: tinggi halaman dikunci memakai 100vh / 100dvh. Di banyak HP (Chrome Android lama,
             browser dalam aplikasi seperti WhatsApp/Instagram, Safari iPhone) nilai itu LEBIH TINGGI
             daripada area yang benar-benar terlihat, karena bilah alamat / bilah bawah browser
             menutupi sebagian layar. Akibatnya bilah bawah (tempat tombol Kirim) terdorong keluar layar.

    Perbaikan (5 tambalan kecil, tanpa perubahan database / rute / controller):
      1. public/assets/js/vote.js          : mengukur tinggi layar yang BENAR-BENAR terlihat (window.innerHeight)
      2. public/assets/css/ballot-fit.css  : halaman memakai tinggi hasil ukuran itu
      3. app/Views/voting/ballot.php       : jendela konfirmasi bisa digeser (tombol "Ya, kirim suara" selalu terlihat)
      4. app/Views/voting/ballot.php       : ballot-fit.css diberi ?v=20 (agar browser memuat versi baru)
      5. app/Views/layouts/vote.php        : vote.js diberi ?v=20

    File lama dicadangkan ke storage\cache\backup-fase20-...
    Aman dijalankan berulang kali.
    Syarat: Fase 17 (dan 18, 19) sudah dijalankan.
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|20)'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase20-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Written  = New-Object System.Collections.ArrayList
$script:Changes  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList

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
    $dest = Join-Path $BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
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
        Write-Host "  [=] $Rel (tambalan sudah terpasang)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return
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
    [void]$script:Written.Add($full)
    [void]$script:Changes.Add([pscustomobject]@{ Rel = $Rel; Note = $Note })
}
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}

# =====================================================================
#  ISI TAMBALAN
# =====================================================================

# ---- 1. vote.js : ukur tinggi layar yang benar-benar terlihat ----
$P_JsOld = @'
var txt\s+=\s+document\.getElementById\('vote-progress-text'\);
'@
$P_JsNew = @'
var txt     = document.getElementById('vote-progress-text');

  // NESTA-FASE20 - tinggi layar HP yang SEBENARNYA terlihat.
  // Di HP, 100vh/100dvh kadang lebih tinggi daripada area yang terlihat (bilah alamat browser menutupi
  // bagian bawah), sehingga tombol Kirim Suara tersembunyi. Kita ukur tinggi yang benar lalu
  // menyimpannya di variabel CSS --app-h; ballot-fit.css memakainya untuk tinggi halaman.
  function syncHeight() {
    var h = Math.round(window.innerHeight || document.documentElement.clientHeight || 0);
    if (h > 0) {
      document.documentElement.style.setProperty('--app-h', h + 'px');
      document.documentElement.classList.add('bl-vh');
    }
  }
  syncHeight();
  window.addEventListener('resize', syncHeight);
  window.addEventListener('orientationchange', function () { window.setTimeout(syncHeight, 250); });
  window.addEventListener('pageshow', syncHeight);
'@

# ---- 2. ballot-fit.css : pakai tinggi hasil ukuran ----
$P_CssOld = @'
body:has(#ballot) { height: 100vh; height: 100dvh; overflow: hidden; touch-action: manipulation; }
'@
$P_CssNew = @'
body:has(#ballot) { height: 100vh; height: 100dvh; overflow: hidden; touch-action: manipulation; }
/* NESTA-FASE20 - jika vote.js sudah mengukur tinggi layar yang terlihat (di HP), pakai ukuran itu
   supaya bilah bawah (tombol Kirim Suara) tidak terdorong keluar layar. */
html.bl-vh body:has(#ballot) { height: var(--app-h); }
'@

# ---- 3. ballot.php : jendela konfirmasi bisa digeser ----
$P_ModalOld = @'
<div class="modal-dialog modal-dialog-centered">
'@
$P_ModalNew = @'
<div class="modal-dialog modal-dialog-centered modal-dialog-scrollable">
'@

# ---- 4. ballot.php : nomor versi ballot-fit.css ----
$P_FitOld = @'
ballot-fit\.css'\)\) \?>(\?v=\d+)?"
'@
$P_FitNew = @'
ballot-fit.css')) ?>?v=20"
'@

# ---- 5. layouts/vote.php : nomor versi vote.js ----
$P_VerOld = @'
vote\.js'\)\) \?>(\?v=\d+)?"
'@
$P_VerNew = @'
vote.js')) ?>?v=20"
'@

foreach ($n in 'P_JsOld','P_JsNew','P_CssOld','P_CssNew','P_ModalOld','P_ModalNew','P_FitOld','P_FitNew','P_VerOld','P_VerNew') {
    Set-Variable -Name $n -Value ((Get-Variable -Name $n -ValueOnly).TrimEnd("`r","`n"))
}

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 20 | Tombol Kirim Suara di HP' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\voting\ballot.php','app\Views\layouts\vote.php','public\assets\css\ballot-fit.css','public\assets\js\vote.js')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 17.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menambal file'
    Patch-File 'public/assets/js/vote.js'         $P_JsOld    $P_JsNew    'mengukur tinggi layar yang terlihat (syncHeight)' -Regex -Guard 'NESTA-FASE20'
    Patch-File 'public/assets/css/ballot-fit.css' $P_CssOld   $P_CssNew   'tinggi halaman mengikuti --app-h' -Guard 'html.bl-vh body:has(#ballot)'
    Patch-File 'app/Views/voting/ballot.php'      $P_ModalOld $P_ModalNew 'jendela konfirmasi bisa digeser' -Guard 'modal-dialog-scrollable'
    Patch-File 'app/Views/voting/ballot.php'      $P_FitOld   $P_FitNew   'ballot-fit.css versi 20' -Regex -Guard "ballot-fit.css')) ?>?v=20"
    Patch-File 'app/Views/layouts/vote.php'       $P_VerOld   $P_VerNew   'vote.js versi 20' -Regex -Guard "vote.js')) ?>?v=20"
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 3 'Memeriksa hasil dan sintaks PHP'
    $checks = @(
        @('public/assets/js/vote.js',         'syncHeight',                      'vote.js berisi pengukur tinggi layar'),
        @('public/assets/css/ballot-fit.css', 'html.bl-vh body:has(#ballot)',    'ballot-fit.css memakai --app-h'),
        @('app/Views/voting/ballot.php',      'modal-dialog-scrollable',         'jendela konfirmasi bisa digeser'),
        @('app/Views/voting/ballot.php',      "ballot-fit.css')) ?>?v=20",       'ballot-fit.css bernomor versi 20'),
        @('app/Views/layouts/vote.php',       "vote.js')) ?>?v=20",              'vote.js bernomor versi 20')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan sintaks dilewati.' }
    else {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $o = & $php -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Write-Host ('  [x] ' + $f + ' : ' + ($o -join ' ')) -ForegroundColor Red }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
    }

    Show-Step 4 'Uji cepat lewat Apache'
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/ballot-fit.css','/assets/js/vote.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    if ($script:Changes.Count -gt 0) {
        Write-Host ''
        Write-Host '  RINGKASAN PERUBAHAN:' -ForegroundColor Yellow
        foreach ($c in $script:Changes) {
            Write-Host ('   ~ ' + $c.Rel) -ForegroundColor Yellow
            Write-Host ('       ' + $c.Note) -ForegroundColor Gray
        }
    }
    Write-Host ''
    Write-Host '  FASE 20 SELESAI.' -ForegroundColor Green
    Write-Host '  Di HP: tutup tab surat suara lalu buka lagi (atau tarik layar ke bawah untuk memuat ulang).' -ForegroundColor Green
    Write-Host '  Di komputer: tekan Ctrl+F5.' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
