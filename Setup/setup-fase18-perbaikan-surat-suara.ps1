<#
.SYNOPSIS
    NESTA E-VOTING - Fase 18: Perbaikan surat suara (kartu calon tidak tampil / "Terpilih 0 dari 0 kategori")

.DESCRIPTION
    Penyebab: browser masih memakai vote.js LAMA (Fase 06/11) bersama tampilan baru (Fase 17).
    JS lama tidak mengatur ukuran kartu, sehingga kartu calon mengecil menjadi garis tipis.

    Perbaikan (3 tambalan kecil, tanpa perubahan database/rute):
      1. app/Views/layouts/vote.php     : vote.js diberi ?v=18 agar browser memuat versi terbaru
      2. app/Views/voting/ballot.php    : ballot-fit.css diberi ?v=18
      3. public/assets/js/vote.js       : menandai kisi yang sudah diatur (data-fit)
      4. public/assets/css/ballot-fit.css: kartu tetap punya tinggi minimal bila JS gagal
    File lama dicadangkan ke storage\cache\backup-fase18-...
    Aman dijalankan berulang kali.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-8])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase18-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))

function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Write-Host "  [!] $Rel tidak ditemukan." -ForegroundColor Yellow; return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) { Write-Host "  [!] $Rel sudah Anda ubah sendiri, dilewati (pakai -Force)." -ForegroundColor Yellow; return }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if ($text.Contains($newN)) { Write-Host "  [=] $Rel (tambalan sudah terpasang)" -ForegroundColor DarkGray; return }
    $idx = $text.IndexOf($oldN)
    if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) {
        Write-Host "  [!] $Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya." -ForegroundColor Yellow; return
    }
    $dest = Join-Path $BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    Copy-Item $full $dest -Force
    $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
}

try {
    Write-Host ''
    Write-Host '  NESTA E-VOTING | FASE 18 | Perbaikan surat suara' -ForegroundColor Cyan
    if (-not (Test-Path (Join-Path $ProjectRoot 'app\Views\voting\ballot.php'))) { throw 'ballot.php tidak ditemukan. Jalankan Fase 17 dulu.' }

    # 1. layouts/vote.php
    Patch-File 'app/Views/layouts/vote.php' `
        '<script src="<?= e(url(''/assets/js/vote.js'')) ?>"></script>' `
        '<script src="<?= e(url(''/assets/js/vote.js'')) ?>?v=18"></script>' `
        'vote.js dimuat dengan nomor versi'

    # 2. voting/ballot.php
    Patch-File 'app/Views/voting/ballot.php' `
        '<link rel="stylesheet" href="<?= e(url(''/assets/css/ballot-fit.css'')) ?>">' `
        '<link rel="stylesheet" href="<?= e(url(''/assets/css/ballot-fit.css'')) ?>?v=18">' `
        'ballot-fit.css dimuat dengan nomor versi'

    # 3. vote.js
    Patch-File 'public/assets/js/vote.js' `
        "      grid.style.gridTemplateRows = 'repeat(' + Math.max(1, Math.ceil(f.n / f.k)) + ', ' + f.ch + 'px)';" `
        "      grid.style.gridTemplateRows = 'repeat(' + Math.max(1, Math.ceil(f.n / f.k)) + ', ' + f.ch + 'px)';`n      grid.setAttribute('data-fit', '1');" `
        'menandai kisi yang sudah diatur'

    # 4. ballot-fit.css
    Patch-File 'public/assets/css/ballot-fit.css' `
        '/* ---------- Kartu calon ---------- */' `
        "/* Cadangan: jika JS belum mengatur ukuran, kartu tetap terlihat */`n.bl-grid:not([data-fit]) { position: static; grid-template-columns: repeat(auto-fit, minmax(150px, 220px)); }`n.bl-grid:not([data-fit]) .cand { min-height: 230px; }`n.bl-cands:has(.bl-grid:not([data-fit])) { overflow: auto; }`n`n/* ---------- Kartu calon ---------- */" `
        'kartu tidak lagi mengecil menjadi garis'

    Write-Host ''
    Write-Host '  SELESAI. Buka halaman surat suara lalu tekan Ctrl+F5.' -ForegroundColor Green
}
catch { Write-Host ('  [x] ' + $_.Exception.Message) -ForegroundColor Red }
finally { [void](Read-Host '  Tekan ENTER untuk menutup') }
