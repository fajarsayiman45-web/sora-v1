<#
.SYNOPSIS
    NESTA E-VOTING - Fase 29: Ringkasan Pemenang memakai FOTO dengan bingkai emas khusus pemenang

.DESCRIPTION
    Layar "Ringkasan Pemenang" (layar terakhir setelah semua kategori dihitung) diganti dari daftar
    teks menjadi KARTU PEMENANG per kategori:
      - mahkota emas di atas kartu
      - lencana "PEMENANG" (atau "SERI" bila suara sama)
      - foto pemenang (ketua + wakil) dengan bingkai emas berkilau
      - nama, nomor urut, jumlah suara, dan persentase
      - kartu muncul bergantian dengan animasi, border kartu berkilau pelan

    Yang berubah:
      BARU    public/assets/css/reveal-winner.css      (semua gaya kartu pemenang)
      TAMBAL  public/assets/js/reveal.js               (isi fungsi showFinal: bagian pembuat daftar)
      TAMBAL  app/Views/results/reveal.php             (memuat CSS baru + nomor versi reveal.js)

    TIDAK ADA perubahan database, rute, maupun PHP controller.
    Data foto sudah dikirim ke JavaScript sejak Fase 22, jadi tidak perlu data baru.
    File lama dicadangkan ke storage\cache\backup-fase29-...
    Aman dijalankan berulang kali. Syarat: Fase 22 - 28 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-9])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase29-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
#  CSS BARU
# =====================================================================
$A_WinnerCss = @'
/* NESTA-FASE29 - Ringkasan Pemenang: kartu foto dengan bingkai emas. Tanpa style="" di HTML (CSP).
   Dimuat SETELAH reveal-say.css. */
@keyframes rvwcin   { from { opacity: 0; transform: translateY(28px) scale(.93); } to { opacity: 1; transform: none; } }
@keyframes rvwcshine { from { background-position: 0 0, 0% 50%; } to { background-position: 0 0, 100% 50%; } }
@keyframes rvwcframe { from { background-position: 0% 50%; } to { background-position: 100% 50%; } }
@keyframes rvwcglow {
  0%, 100% { box-shadow: 0 0 0 1px rgba(242, 210, 139, .25), 0 0 26px rgba(242, 210, 139, .22), 0 18px 40px rgba(0, 0, 0, .55); }
  50%      { box-shadow: 0 0 0 1px rgba(242, 210, 139, .45), 0 0 52px rgba(242, 210, 139, .42), 0 18px 40px rgba(0, 0, 0, .55); }
}

/* Panel ringkasan lebih lebar agar beberapa kartu muat berdampingan */
.rv-panel[data-step="final"] { max-width: min(1100px, 96vw); }
.rv-summary {
  display: grid; width: 100%; max-height: none; overflow: visible; align-items: stretch;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 280px), 1fr));
  gap: clamp(10px, 2vh, 20px);
}

/* Kartu pemenang: border emas berkilau */
.rv-wc {
  position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center;
  gap: clamp(4px, 1vh, 10px); padding: clamp(10px, 2vh, 20px) 14px clamp(10px, 1.8vh, 18px);
  border: 2px solid transparent; border-radius: 24px; min-width: 0;
  background:
    radial-gradient(circle at 50% 0%, rgba(242, 210, 139, .16), transparent 62%) padding-box,
    linear-gradient(165deg, #0d1535, #060a1c) padding-box,
    linear-gradient(110deg, #fff3c4, #f2d28b 22%, #b8862b 45%, #f2d28b 68%, #fff3c4) border-box;
  background-size: auto, auto, 250% 100%;
  background-position: 0 0, 0 0, 0% 50%;
  animation: rvwcin .8s cubic-bezier(.2, .9, .3, 1.15) both, rvwcglow 3.2s ease-in-out 1s infinite;
}
.rv-wc.none { opacity: .85; }
.rv-wc.tie {
  background:
    linear-gradient(165deg, #0d1535, #060a1c) padding-box,
    linear-gradient(110deg, #fff7d6, #fde68a 25%, #ca8a04 50%, #fde68a 75%, #fff7d6) border-box;
}

.rv-wc-cat { font-size: clamp(.68rem, 1.7vh, .9rem); letter-spacing: .34em; text-transform: uppercase; color: #cbd5e1; text-align: center; }

/* Mahkota emas (digambar dengan CSS) */
.rv-crown-wrap { filter: drop-shadow(0 0 10px rgba(242, 210, 139, .85)); line-height: 0; }
.rv-crown {
  display: block; width: clamp(34px, 5.4vh, 50px); height: clamp(22px, 3.6vh, 34px);
  background: linear-gradient(180deg, #fff6cf, #f2c24a 55%, #b8862b);
  clip-path: polygon(0 100%, 0 28%, 22% 58%, 50% 0, 78% 58%, 100% 28%, 100% 100%);
}

/* Lencana PEMENANG / SERI */
.rv-wc-label {
  display: inline-block; padding: 4px 16px 4px 20px; border-radius: 99px; font-weight: 800;
  letter-spacing: .38em; font-size: clamp(.68rem, 1.7vh, .92rem); color: #2a1c00;
  background: linear-gradient(135deg, #fff3c4, #f2d28b 55%, #d9a441); box-shadow: 0 0 18px rgba(242, 210, 139, .45);
}
.rv-wc.tie .rv-wc-label { background: linear-gradient(135deg, #fff7d6, #fde68a 55%, #eab308); }
.rv-wc.none .rv-wc-label { background: rgba(255, 255, 255, .14); color: #cbd5e1; box-shadow: none; }

/* Foto dengan bingkai emas */
.rv-wc-ones { display: flex; justify-content: center; align-items: flex-start; gap: 18px; width: 100%; }
.rv-wc-one  { display: flex; flex-direction: column; align-items: center; gap: clamp(3px, .8vh, 8px); min-width: 0; }
.rv-wc-phs  { display: flex; justify-content: center; gap: 10px; }
.rv-wc-frame {
  padding: 4px; border-radius: 22px; line-height: 0;
  background: linear-gradient(120deg, #fff3c4, #f2d28b 28%, #b8862b 50%, #f2d28b 72%, #fff3c4);
  background-size: 260% 100%; animation: rvwcframe 3.4s ease-in-out infinite alternate;
  box-shadow: 0 0 0 2px rgba(5, 8, 22, .85), 0 0 30px rgba(242, 210, 139, .55);
}
.rv-wc-img {
  display: block; width: auto; max-width: 38vw; height: clamp(100px, 22vh, 250px);
  border-radius: 18px; object-fit: cover; object-position: center 20%; background: #060a1c;
}
.rv-wc-init {
  display: grid; place-items: center; width: clamp(80px, 15vh, 160px); font-family: Georgia, serif; font-weight: 700;
  font-size: clamp(2rem, 6vh, 3.4rem); color: #fff; background: linear-gradient(135deg, #1e3a8a, #6d28d9);
}
.rv-wc-ones.multi .rv-wc-img  { height: clamp(80px, 15vh, 170px); }
.rv-wc-ones.multi .rv-wc-init { height: clamp(80px, 15vh, 170px); }

/* Nama dan suara */
.rv-wc-name {
  font-family: Georgia, 'Times New Roman', serif; font-weight: 800; line-height: 1.12; text-align: center; color: #fff;
  font-size: clamp(1.05rem, 3vh, 1.9rem); text-shadow: 0 0 26px rgba(242, 210, 139, .55); overflow-wrap: anywhere;
}
.rv-wc-votes { font-size: clamp(.8rem, 2vh, 1.1rem); color: #cbd5e1; text-align: center; }
.rv-wc-votes b { color: #f2d28b; font-size: 1.15em; }

@media (max-width: 575.98px) {
  .rv-summary { grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); }
  .rv-wc { padding: 10px 6px 10px; border-radius: 18px; }
  .rv-wc-img { height: clamp(70px, 14vh, 140px); max-width: 30vw; }
  .rv-wc-name { font-size: .88rem; }
  .rv-wc-label { letter-spacing: .22em; }
}
@media (prefers-reduced-motion: reduce) {
  .rv-wc, .rv-wc-frame { animation: none !important; }
}
'@

# =====================================================================
#  JS: pembuat kartu pemenang (menggantikan perulangan di showFinal)
# =====================================================================
$P_LoopRegex = '(?s)cats\.forEach\(function \(c\) \{\s*var row = el\(''div'', ''rv-sum-row''\);.*?box\.appendChild\(row\);\s*\}\);'
$P_LoopNew = @'
cats.forEach(function (c, ci) {   // NESTA-FASE29: kartu pemenang dengan foto dan bingkai emas
      var wins = c.total > 0 ? c.options.filter(function (o) { return o.winner; }) : [];
      var card = el('div', 'rv-wc' + (c.tie ? ' tie' : '') + (wins.length ? '' : ' none'));
      card.style.animationDelay = (ci * 0.3) + 's, ' + (1 + ci * 0.3) + 's';
      card.appendChild(el('div', 'rv-wc-cat', c.name));
      if (!wins.length) {
        card.appendChild(el('div', 'rv-wc-label', 'TIDAK ADA SUARA'));
        card.appendChild(el('div', 'rv-wc-name', 'Belum ada suara masuk'));
        box.appendChild(card);
        return;
      }
      var crown = el('div', 'rv-crown-wrap');
      crown.appendChild(el('span', 'rv-crown'));
      card.appendChild(crown);
      card.appendChild(el('div', 'rv-wc-label', c.tie ? 'SERI' : 'PEMENANG'));
      var ones = el('div', 'rv-wc-ones' + (wins.length > 1 ? ' multi' : ''));
      wins.forEach(function (w) {
        var one = el('div', 'rv-wc-one');
        var phs = el('div', 'rv-wc-phs');
        var ph = w.photos || [];
        ph.slice(0, 2).forEach(function (u) {
          var fr = el('div', 'rv-wc-frame');
          var im = el('img', 'rv-wc-img');
          im.alt = '';
          im.addEventListener('error', function () { fr.hidden = true; });
          im.src = u;
          fr.appendChild(im);
          phs.appendChild(fr);
        });
        if (!ph.length) {
          var f0 = el('div', 'rv-wc-frame');
          f0.appendChild(el('div', 'rv-wc-img rv-wc-init', (w.name || '?').charAt(0).toUpperCase()));
          phs.appendChild(f0);
        }
        one.appendChild(phs);
        one.appendChild(el('div', 'rv-wc-name', 'No. ' + w.number + '  ' + w.name));
        var v = el('div', 'rv-wc-votes');
        v.appendChild(el('b', null, w.votes + ' suara'));
        v.appendChild(document.createTextNode(' (' + w.pct + '%)'));
        one.appendChild(v);
        ones.appendChild(one);
      });
      card.appendChild(ones);
      box.appendChild(card);
    });
'@
$P_LoopNew = $P_LoopNew.TrimEnd("`r","`n")

# =====================================================================
#  Tambalan reveal.php
# =====================================================================
$P_SayLinkOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-say.css')) ?>?v=27">
'@
$P_SayLinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-say.css')) ?>?v=27">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-winner.css')) ?>?v=29">
'@
$P_SayLinkOld = $P_SayLinkOld.TrimEnd("`r","`n")
$P_SayLinkNew = $P_SayLinkNew.TrimEnd("`r","`n")

$P_RvVerRegex = 'reveal\.js''\)\) \?>\?v=\d+'
$P_RvVerNew   = 'reveal.js'')) ?>?v=29'

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 29 | Ringkasan Pemenang dengan foto dan bingkai emas' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 22 - 28'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\results\reveal.php','public\assets\js\reveal.js','public\assets\css\reveal-say.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22 sampai 28.') }
    }

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/reveal-winner.css' $A_WinnerCss 'kartu pemenang: bingkai emas, mahkota, lencana'

    Show-Step 3 'Menambal JavaScript dan tampilan'
    Patch-File 'public/assets/js/reveal.js'   $P_LoopRegex $P_LoopNew 'showFinal membuat kartu pemenang berfoto' -Regex -Guard 'NESTA-FASE29: kartu pemenang'
    Patch-File 'app/Views/results/reveal.php' $P_SayLinkOld $P_SayLinkNew 'memuat reveal-winner.css' -Guard 'reveal-winner.css'
    Patch-File 'app/Views/results/reveal.php' $P_RvVerRegex $P_RvVerNew 'reveal.js versi 29' -Regex -Guard "reveal.js')) ?>?v=29"
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa hasil'
    $checks = @(
        @('public/assets/js/reveal.js',   'NESTA-FASE29: kartu pemenang', 'showFinal memakai kartu pemenang'),
        @('app/Views/results/reveal.php', 'reveal-winner.css',            'reveal.php memuat reveal-winner.css')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/reveal-winner.css','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 29 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Uji: Pembukaan Hasil > Ulangi > ... > Lanjut sampai layar "Ringkasan Pemenang".' -ForegroundColor Green
    Write-Host '  Ukuran foto : public\assets\css\reveal-winner.css, cari ".rv-wc-img" (angka 22vh).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
