<#
.SYNOPSIS
    NESTA E-VOTING - Fase 40: Banner berjalan di dashboard pemilihan (akun Kepala Sekolah)
    berhenti HANYA selama benar-benar disentuh, lalu berjalan lagi otomatis setelah jari diangkat.

.DESCRIPTION
    Masalah lama: banner memakai CSS :hover / :focus-within untuk berhenti. Di layar sentuh, :hover "lengket"
    setelah satu sentuhan, sehingga banner diam terus sampai layar disentuh di tempat lain.
    Kursor mouse yang tertinggal di atas banner juga membuatnya diam terus.

    FILE YANG DIUBAH (dicadangkan dulu, hanya bagian yang perlu yang diganti):
      1. public/assets/css/board-marquee.css : aturan :hover / :focus-within diganti kelas .hold (diatur JS)
      2. public/assets/js/board.js           : logika "berhenti selama ditekan, jalan lagi 0,6 detik setelah dilepas"
                                               (jari atau tombol mouse ditahan; pengaman 20 detik)
      3. app/Views/layouts/board.php         : versi board-marquee.css dan board.js menjadi ?v=41

    TIDAK ADA perubahan database. Dibuatkan RESTORE-FASE40.ps1 untuk membatalkan.
    Aman dijalankan berulang kali (langkah yang sudah terpasang dilewati).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase40-banner-sentuh.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase40-banner-sentuh.ps1 -ProjectName sora
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = '',
    [string]$PhpPath     = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 40 Banner' } catch {}

$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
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
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Membatalkan Fase 40 (mengembalikan file sebelum Fase 40)')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($r in $script:Backed) {
        [void]$L.Add('Copy-Item (Join-Path $bak ''' + $r + ''') (Join-Path $root ''' + $r + ''') -Force; Write-Host ''  [+] dikembalikan: ' + $r + '''')
    }
    [void]$L.Add('Write-Host ''  Selesai. Tekan Ctrl+F5 di browser dashboard.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''  Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE40.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# Blok JavaScript baru (disisipkan ke board.js tepat setelah baris "var SPEED = ...")
$JsBlock = @'
    // NESTA-FASE40 - banner berhenti HANYA selama benar-benar disentuh (jari menempel) atau tombol mouse ditahan,
    // lalu berjalan lagi otomatis setelah dilepas. Sentuhan tidak sengaja / kursor yang diam di atas banner
    // tidak lagi membuat banner berhenti terus.
    (function () {
      var RESUME_MS = 600;     // jeda sebelum jalan lagi setelah dilepas (milidetik)
      var SAFETY_MS = 20000;   // pengaman: jika sinyal "dilepas" hilang, jalan lagi setelah 20 detik
      var pressed = false, t = 0, safety = 0;
      function stop() {
        pressed = true;
        window.clearTimeout(t);
        window.clearTimeout(safety);
        track.classList.add('hold');
        safety = window.setTimeout(release0, SAFETY_MS);
      }
      function go(ms) {
        window.clearTimeout(t);
        t = window.setTimeout(function () {
          if (!pressed) { window.clearTimeout(safety); track.classList.remove('hold'); }
        }, ms);
      }
      function lift() { if (pressed) { pressed = false; go(RESUME_MS); } }
      function release0() { pressed = false; go(0); }
      box.addEventListener('pointerdown', stop);
      ['pointerup', 'pointercancel', 'touchend', 'touchcancel', 'mouseup', 'dragend'].forEach(function (n) {
        window.addEventListener(n, lift, { passive: true });
      });
      window.addEventListener('blur', release0);
      document.addEventListener('visibilitychange', function () { if (document.hidden) { release0(); } });
    })();
'@

try {
    Write-Host ''
    Write-Host '  =====================================================' -ForegroundColor DarkYellow
    Write-Host '   NESTA E-VOTING - FASE 40 : BANNER BERHENTI SAAT DISENTUH' -ForegroundColor Yellow
    Write-Host '  =====================================================' -ForegroundColor DarkYellow

    # -----------------------------------------------------------------
    Show-Step 1 'Mencari folder project'
    # -----------------------------------------------------------------
    $cands = New-Object System.Collections.ArrayList
    if ($ProjectName) { [void]$cands.Add((Join-Path $BasePath $ProjectName)) }
    [void]$cands.Add($PSScriptRoot)
    [void]$cands.Add((Split-Path $PSScriptRoot -Parent))
    foreach ($n in @('sora', 'nesta-evoting', 'sora-v1')) { [void]$cands.Add((Join-Path $BasePath $n)) }
    $ProjectRoot = $null
    foreach ($c in $cands) {
        if ($c -and (Test-Path (Join-Path $c 'public\assets\js\board.js'))) { $ProjectRoot = (Resolve-Path $c).Path; break }
    }
    if (-not $ProjectRoot) {
        throw ('Folder project tidak ditemukan. Jalankan dengan -ProjectName <nama folder> (di dalam ' + $BasePath + '), atau taruh skrip ini di folder project.')
    }
    Say-Ok ('Project: ' + $ProjectRoot)
    $Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase40-' + $Stamp)
    if (-not $PhpPath) { $PhpPath = Find-Tool 'php' @('C:\laragon\bin\php\php-8*\php.exe', 'C:\laragon\bin\php\*\php.exe') }

    # -----------------------------------------------------------------
    Show-Step 2 'Mengubah file'
    # -----------------------------------------------------------------

    # 1. board-marquee.css : hapus :hover/:focus-within, ganti kelas .hold
    Update-ProjectFile 'public/assets/css/board-marquee.css' {
        param($t)
        if ($t.Contains('.bd-marquee-track.run.hold')) { return $t }
        $rep = '/* NESTA-FASE40: berhenti hanya selama disentuh/ditekan (diatur board.js), bukan :hover yang lengket di layar sentuh */' + "`n" +
               '.bd-marquee-track.run.hold { animation-play-state: paused; }'
        $rx = '(?m)^[^\n]*\.bd-marquee:hover[^\n]*\{[^}\n]*animation-play-state:\s*paused;[^}\n]*\}[ \t]*$'
        if ($t -match $rx) { return ([regex]::new($rx)).Replace($t, $rep.Replace('$', '$$'), 1) }
        Say-Warn 'board-marquee.css: aturan ".bd-marquee:hover ... paused" tidak ditemukan. Aturan .hold ditambahkan di akhir file.'
        return ($t.TrimEnd() + "`n" + $rep + "`n")
    } 'tidak lagi berhenti karena :hover yang lengket'

    # 2. board.js : sisipkan logika sentuh
    Update-ProjectFile 'public/assets/js/board.js' {
        param($t)
        if ($t.Contains('NESTA-FASE40')) { return $t }
        $rx = '(?m)^([ \t]*var SPEED = [0-9.]+;[^\n]*\n)'
        if ($t -notmatch $rx) { Say-Warn 'board.js: baris "var SPEED = ..." tidak ditemukan. Logika sentuh BELUM terpasang.'; return $t }
        $blk = ($JsBlock -replace "`r`n", "`n")
        return ([regex]::new($rx)).Replace($t, ('$1' + "`n" + $blk.Replace('$', '$$') + "`n"), 1)
    } 'berhenti selama ditekan, jalan lagi setelah dilepas'

    # 3. board.php : versi aset
    Update-ProjectFile 'app/Views/layouts/board.php' {
        param($t)
        $t = [regex]::Replace($t, "(board-marquee\.css'\)\)\s*\?>\?v=)[0-9A-Za-z]+", '${1}41')
        $t = [regex]::Replace($t, "(board\.js'\)\)\s*\?>\?v=)[0-9A-Za-z]+", '${1}41')
        return $t
    } 'board-marquee.css?v=41, board.js?v=41'

    if ($script:Backed.Count -gt 0) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # -----------------------------------------------------------------
    Show-Step 3 'Memeriksa hasil'
    # -----------------------------------------------------------------
    $bad = $false
    $node = Find-Tool 'node' @('C:\laragon\bin\nodejs\*\node.exe')
    if ($node) {
        & $node --check (Join-Path $ProjectRoot 'public\assets\js\board.js') 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Say-Ok 'board.js bebas kesalahan sintaks' } else { $bad = $true; Say-Warn 'board.js bermasalah sintaks.' }
    } else { Say-Info 'node.exe tidak ditemukan, cek sintaks board.js dilewati (tidak masalah).' }
    if ($PhpPath) {
        $o = & $PhpPath -l (Join-Path $ProjectRoot 'app\Views\layouts\board.php') 2>&1
        if ($LASTEXITCODE -eq 0) { Say-Ok 'layouts/board.php sintaks baik' } else { $bad = $true; Say-Warn ('layouts/board.php sintaks bermasalah: ' + ($o -join ' ')) }
    }
    foreach ($c in @(
        @('public/assets/css/board-marquee.css', '.bd-marquee-track.run.hold', 'CSS: berhenti hanya lewat kelas .hold'),
        @('public/assets/js/board.js',           'NESTA-FASE40',               'JS: logika sentuh'),
        @('app/Views/layouts/board.php',         'board.js'')) ?>?v=41',      'versi aset ?v=41')
    )) {
        $f = Join-Path $ProjectRoot ($c[0] -replace '/', '\')
        if ((Test-Path $f) -and (Read-Text $f).Contains($c[1])) { Say-Ok ($c[2] + ' : terpasang') } else { Say-Warn ($c[2] + ' : BELUM terpasang') }
    }
    $css = Join-Path $ProjectRoot 'public\assets\css\board-marquee.css'
    if ((Test-Path $css) -and ((Read-Text $css) -match '\.bd-marquee:hover[^{]*\{[^}]*paused')) { Say-Warn 'Masih ada aturan :hover yang menghentikan banner di board-marquee.css.' }

    # -----------------------------------------------------------------
    Show-Step 4 'Selesai'
    # -----------------------------------------------------------------
    if ($script:Backed.Count -gt 0) {
        $rs = New-RestoreScript
        Say-Ok ('Skrip pembatalan: ' + $rs)
    }
    Write-Host ''
    if ($bad) {
        Write-Host '  Ada file bermasalah. Jalankan RESTORE-FASE40.ps1 lalu kirim pesan [!] di atas.' -ForegroundColor Red
    } else {
        Write-Host ('  FASE 40 SELESAI (' + $script:Changed + ' file diubah).') -ForegroundColor Green
        Write-Host '  Buka dashboard pemilihan (akun Kepala Sekolah), tekan Ctrl+F5 (HP/tablet: tutup tab lalu buka lagi).'
        Write-Host '  Uji: sentuh sebentar -> banner jalan lagi. Tahan jari -> banner berhenti, lepas -> jalan lagi.'
    }
    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
