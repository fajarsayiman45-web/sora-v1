<#
.SYNOPSIS
    NESTA E-VOTING - Fase 17: Surat Suara Satu Layar (tanpa geser) yang Elegan

.DESCRIPTION
    Halaman memilih (surat suara) dibuat ulang:
      1. Seluruh isi muat dalam SATU layar: tidak ada geser atas-bawah maupun kiri-kanan.
      2. Susunan kategori (Pratama, Pratami, dst) dan kartu calon dihitung otomatis sesuai
         jumlah kategori, jumlah calon, dan ukuran layar (komputer, tablet, HP tegak/mendatar).
      3. Tampilan elegan: panel gelap, aksen emas, huruf serif, kartu foto penuh dengan nomor urut,
         penanda "Dipilih", kartu yang tidak dipilih meredup, animasi masuk halus.
      4. Visi, misi, dan profil dibuka lewat tombol kecil "Visi & Misi" di kartu (jendela pop-up),
         sehingga kartu tetap ringkas.
      5. Bilah bawah: progres "Terpilih X dari Y kategori" dan tombol Kirim Suara.

    TIDAK ADA perubahan database, rute, maupun PHP controller.
    File yang diganti: voting/ballot.php dan assets/js/vote.js. File baru: assets/css/ballot-fit.css.
    File lama dicadangkan dulu ke storage\cache\backup-fase17-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase17-surat-suara-satu-layar.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 17' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-7])'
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase17-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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

$V_Ballot = @'
<?php // NESTA-FASE17
$cls   = (string) ($row['class_name'] ?? '');
$total = count($categories);
$dlgs  = [];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-fit.css')) ?>">

<div id="ballot" class="bl" data-total="<?= (int) $total ?>">

  <header class="bl-head bl-panel">
    <div class="bl-head-main">
      <div class="bl-kicker">Surat Suara Elektronik</div>
      <h1 class="bl-title"><?= e($row['election_name']) ?></h1>
    </div>
    <div class="bl-voter">
      <span class="bl-voter-l">Pemilih</span>
      <strong class="bl-voter-n"><?= e($row['full_name']) ?></strong>
      <?php if ($cls !== ''): ?><span class="bl-voter-c"><?= e($cls) ?></span><?php endif; ?>
    </div>
  </header>

  <form id="vote-form" class="bl-form" method="post" action="<?= e(url('/vote')) ?>" novalidate>
    <?= csrf_field() ?>

    <div id="bl-cats" class="bl-cats">
      <?php foreach ($categories as $c): ?>
        <?php
        $cid = (int) $c['id'];
        $pairCat = false;
        foreach ($c['options'] as $o0) { if (count($o0['members']) > 1) { $pairCat = true; } }
        ?>
        <section class="bl-cat bl-panel" data-cat-name="<?= e($c['category_name']) ?>" aria-labelledby="cat<?= $cid ?>">
          <header class="bl-cat-head">
            <h2 id="cat<?= $cid ?>" class="bl-cat-title"><?= e($c['category_name']) ?></h2>
            <span class="bl-cat-sub"><?= e(\App\Models\Category::typeLabel((string) $c['category_type'])) ?> &middot; pilih satu</span>
            <span class="bl-state" data-state>Belum dipilih</span>
          </header>

          <div class="bl-cands" role="radiogroup" aria-labelledby="cat<?= $cid ?>" data-ar="<?= $pairCat ? '1.1' : '0.8' ?>">
            <div class="bl-grid">
              <?php foreach ($c['options'] as $o): ?>
                <?php
                $oid = (int) $o['id'];
                $mem = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
                }
                $pair = count($mem) > 1;
                $more = !empty($o['vision']) || !empty($o['mission']);
                foreach ($mem as $m) { if (!empty($m['biography'])) { $more = true; } }
                if ($more) { $dlgs[] = [$oid, $o, $mem, (string) $c['category_name']]; }
                ?>
                <div class="cand">
                  <input class="bl-radio" type="radio" name="choice[<?= $cid ?>]" id="opt<?= $oid ?>" value="<?= $oid ?>"
                         data-label="No. <?= (int) $o['ballot_number'] ?> - <?= e($o['option_name']) ?>">
                  <label class="cand-card" for="opt<?= $oid ?>">
                    <div class="cand-photos<?= $pair ? ' pair' : '' ?>">
                      <?php foreach ($mem as $m): ?>
                        <div class="cand-ph">
                          <?php if (!empty($m['photo'])): ?>
                            <img src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" loading="lazy" decoding="async">
                          <?php else: ?>
                            <div class="cand-ph-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                          <?php endif; ?>
                        </div>
                      <?php endforeach; ?>
                    </div>
                    <span class="cand-no"><?= (int) $o['ballot_number'] ?></span>
                    <div class="cand-info">
                      <span class="cand-sel">&#10003; Dipilih</span>
                      <?php foreach ($mem as $pos => $m): ?>
                        <div class="cand-m">
                          <?php if ($pair): ?><span class="cand-role"><?= e(\App\Models\Candidate::positionLabel($pos)) ?></span><?php endif; ?>
                          <span class="cand-mname"><?= e($m['full_name']) ?></span>
                          <?php if (!empty($m['class_name'])): ?><span class="cand-mclass"><?= e($m['class_name']) ?></span><?php endif; ?>
                        </div>
                      <?php endforeach; ?>
                    </div>
                  </label>
                  <?php if ($more): ?>
                    <button type="button" class="cand-vm-btn" data-dlg="dlg<?= $oid ?>">Visi &amp; Misi</button>
                  <?php endif; ?>
                </div>
              <?php endforeach; ?>
            </div>
          </div>
        </section>
      <?php endforeach; ?>
    </div>

    <div class="bl-bar bl-panel">
      <div class="bl-prog">
        <div class="bl-prog-line"><span id="vote-progress-text">Terpilih 0 dari <?= (int) $total ?> kategori</span></div>
        <progress id="vote-progress" class="bl-progress" max="<?= (int) $total ?>" value="0"></progress>
      </div>
      <div id="vote-error" class="bl-error" role="alert" hidden></div>
      <button type="button" id="vote-submit" class="btn btn-nesta btn-lg bl-send">Kirim Suara</button>
    </div>
  </form>
</div>

<?php foreach ($dlgs as $d): ?>
  <?php [$oid, $o, $mem, $catName] = $d; ?>
  <dialog class="bl-dialog" id="dlg<?= (int) $oid ?>">
    <div class="bl-dlg-head">
      <span class="bl-dlg-no"><?= (int) $o['ballot_number'] ?></span>
      <div>
        <div class="bl-dlg-cat"><?= e($catName) ?></div>
        <div class="bl-dlg-name"><?= e($o['option_name']) ?></div>
      </div>
    </div>
    <div class="bl-dlg-body">
      <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= nl2br(e($o['vision'])) ?></div><?php endif; ?>
      <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= nl2br(e($o['mission'])) ?></div><?php endif; ?>
      <?php foreach ($mem as $m): ?>
        <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
      <?php endforeach; ?>
    </div>
    <form method="dialog" class="bl-dlg-foot"><button type="submit" class="btn btn-nesta">Tutup</button></form>
  </dialog>
<?php endforeach; ?>

<div class="modal fade" id="confirmModal" tabindex="-1" aria-labelledby="confirmTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered">
    <div class="modal-content">
      <div class="modal-header">
        <h2 class="modal-title h5" id="confirmTitle">Periksa pilihan Anda</h2>
      </div>
      <div class="modal-body">
        <ul id="confirm-list" class="list-unstyled mb-3"></ul>
        <p class="small text-warning mb-0">Setelah dikirim, suara tidak dapat diubah atau dibatalkan.</p>
      </div>
      <div class="modal-footer">
        <button type="button" class="btn btn-outline-light" data-bs-dismiss="modal">Kembali</button>
        <button type="button" id="confirm-send" class="btn btn-nesta">Ya, kirim suara</button>
      </div>
    </div>
  </div>
</div>
'@

$A_BallotFitCss = @'
/* NESTA-FASE17 - surat suara satu layar. Tanpa style="" di HTML karena diblokir CSP.
   Ukuran kolom/baris kartu diisi oleh vote.js lewat CSSOM (diizinkan CSP). */
:root { --gold: #f2d28b; --gold2: #c99a3c; }

/* ---------- Kunci satu layar (hanya saat ada surat suara) ---------- */
html:has(#ballot) { height: 100%; overflow: hidden; }
body:has(#ballot) { height: 100vh; height: 100dvh; overflow: hidden; touch-action: manipulation; }
body:has(#ballot) .vote-top { flex: 0 0 auto; padding: 6px 14px; font-size: .9rem; }
body:has(#ballot) .vote-tag { display: none; }
body:has(#ballot) .vote-wrap {
  flex: 1 1 0; min-height: 0; width: 100%; max-width: none; margin: 0;
  padding: 8px clamp(8px, 1.6vw, 22px) 2px; display: flex; flex-direction: column; gap: 8px;
}
body:has(#ballot) .vote-wrap > .alert { flex: 0 0 auto; margin: 0; padding: 6px 12px; }
body:has(#ballot) .app-foot { flex: 0 0 auto; padding: 2px 8px 5px; font-size: .66rem; }

.bl-panel {
  background: rgba(8, 12, 28, .84); border: 1px solid rgba(242, 210, 139, .22); border-radius: 18px;
  box-shadow: 0 14px 36px rgba(0, 0, 0, .45); -webkit-backdrop-filter: blur(10px); backdrop-filter: blur(10px);
}
.bl { flex: 1 1 0; min-height: 0; display: flex; flex-direction: column; gap: 8px; }
.bl-form { flex: 1 1 0; min-height: 0; display: flex; flex-direction: column; gap: 8px; margin: 0; }

/* ---------- Kepala ---------- */
.bl-head { flex: 0 0 auto; position: relative; overflow: hidden; display: flex; align-items: center; justify-content: space-between; gap: 14px; padding: 8px 18px 10px; }
.bl-head::after {
  content: ''; position: absolute; left: 18px; right: 18px; bottom: 0; height: 2px;
  background: linear-gradient(90deg, transparent, var(--gold), transparent);
}
.bl-head-main { min-width: 0; }
.bl-kicker { font-size: .62rem; letter-spacing: .42em; text-transform: uppercase; color: var(--gold); }
.bl-title {
  margin: 1px 0 0; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; line-height: 1.15; color: #fff;
  font-size: clamp(1.05rem, 2.4vw, 1.8rem); overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
}
.bl-voter {
  flex: 0 0 auto; display: inline-flex; align-items: center; gap: 8px 10px; flex-wrap: wrap; justify-content: flex-end;
  padding: 6px 14px; border-radius: 99px; background: rgba(255, 255, 255, .07); border: 1px solid rgba(242, 210, 139, .35);
}
.bl-voter-l { font-size: .62rem; letter-spacing: .18em; text-transform: uppercase; color: var(--gold); }
.bl-voter-n { font-size: .9rem; color: #fff; }
.bl-voter-c { font-size: .75rem; color: #dbe4f5; }

/* ---------- Kategori ---------- */
.bl-cats { flex: 1 1 0; min-height: 0; min-width: 0; display: grid; gap: 8px; grid-template-columns: minmax(0, 1fr); }
.bl-cat { min-width: 0; min-height: 0; display: flex; flex-direction: column; gap: 6px; padding: 8px 12px 10px; overflow: hidden; transition: border-color .25s ease, box-shadow .25s ease; }
.bl-cat.done { border-color: rgba(52, 211, 153, .55); }
.bl-cat.need { border-color: #fbbf24; animation: need .6s ease 2; }
@keyframes need { 0%, 100% { box-shadow: 0 0 0 0 rgba(251, 191, 36, 0); } 50% { box-shadow: 0 0 0 5px rgba(251, 191, 36, .45); } }
.bl-cat-head {
  flex: 0 0 auto; display: flex; align-items: center; flex-wrap: wrap; gap: 2px 10px;
  padding-bottom: 5px; border-bottom: 1px solid rgba(242, 210, 139, .28);
}
.bl-cat-title { margin: 0; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; color: #fff; font-size: clamp(.95rem, 1.7vw, 1.4rem); }
.bl-cat-sub { font-size: .72rem; color: #cbd5e1; }
.bl-state {
  margin-left: auto; padding: 2px 11px; border-radius: 99px; font-size: .7rem; font-weight: 700;
  color: #fde68a; background: rgba(250, 204, 21, .14); border: 1px solid rgba(250, 204, 21, .45);
}
.bl-cat.done .bl-state { color: #6ee7b7; background: rgba(52, 211, 153, .14); border-color: rgba(52, 211, 153, .5); }

.bl-cands { position: relative; flex: 1 1 0; min-height: 0; min-width: 0; overflow: hidden; }
.bl-grid {
  position: absolute; inset: 0; display: grid; gap: 10px; justify-content: center; align-content: center;
  grid-template-columns: repeat(auto-fit, minmax(110px, 1fr));
}

/* ---------- Kartu calon ---------- */
.cand {
  position: relative; container-type: size; overflow: hidden; border-radius: 16px; background: #0b1224;
  border: 2px solid rgba(255, 255, 255, .16);
  transition: transform .2s ease, border-color .2s ease, box-shadow .25s ease, filter .25s ease;
  animation: rise .5s ease backwards;
}
.cand:nth-child(2) { animation-delay: .06s; } .cand:nth-child(3) { animation-delay: .12s; }
.cand:nth-child(4) { animation-delay: .18s; } .cand:nth-child(5) { animation-delay: .24s; }
.cand:nth-child(n+6) { animation-delay: .3s; }
@keyframes rise { from { opacity: 0; transform: translateY(14px) scale(.96); } to { opacity: 1; transform: none; } }
.cand:hover { transform: translateY(-3px); border-color: rgba(242, 210, 139, .85); filter: none; }
.cand:has(.bl-radio:checked) {
  border-color: var(--gold); box-shadow: 0 0 0 3px rgba(242, 210, 139, .35), 0 0 30px rgba(242, 210, 139, .35); filter: none;
}
.cand:has(.bl-radio:focus-visible) { outline: 3px solid #38bdf8; outline-offset: 2px; }
.bl-cat.done .cand:not(:has(.bl-radio:checked)):not(:hover) { filter: saturate(.5) brightness(.72); }

.bl-radio { position: absolute; opacity: 0; width: 1px; height: 1px; }
.cand-card { position: absolute; inset: 0; display: block; margin: 0; cursor: pointer; }
.cand-photos { position: absolute; inset: 0; display: grid; grid-template-columns: 1fr; background: #111a33; }
.cand-photos.pair { grid-template-columns: 1fr 1fr; }
.cand-ph { position: relative; min-width: 0; min-height: 0; overflow: hidden; }
.cand-ph + .cand-ph { border-left: 2px solid rgba(255, 255, 255, .25); }
.cand-ph img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 20%; transition: transform .5s ease; }
.cand:hover .cand-ph img { transform: scale(1.05); }
.cand-ph-empty {
  position: absolute; inset: 0; display: grid; place-items: center; font-family: Georgia, serif; font-size: 3rem; font-weight: 700;
  color: rgba(255, 255, 255, .9); background: linear-gradient(135deg, #1e3a8a, #6d28d9);
}

.cand-no {
  position: absolute; top: 8px; left: 8px; width: 34px; height: 34px; display: grid; place-items: center;
  border-radius: 10px; border: 2px solid rgba(255, 255, 255, .45); font-size: 1.1rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #2563eb, #7c3aed); box-shadow: 0 6px 16px rgba(0, 0, 0, .5);
}
.cand-info {
  position: absolute; left: 0; right: 0; bottom: 0; padding: 40px 10px 10px; text-align: center; color: #fff;
  text-shadow: 0 1px 3px rgba(0, 0, 0, .85);
  background: linear-gradient(to top, rgba(4, 8, 20, .97) 0%, rgba(4, 8, 20, .88) 55%, rgba(4, 8, 20, 0) 100%);
}
.cand-sel {
  display: none; margin-bottom: 5px; padding: 1px 10px; border-radius: 99px; font-size: .62rem; font-weight: 800; letter-spacing: .08em;
  text-transform: uppercase; color: #2a1c04; text-shadow: none; background: linear-gradient(135deg, var(--gold), var(--gold2));
}
.bl-radio:checked + .cand-card .cand-sel { display: inline-block; }
.cand-m + .cand-m { margin-top: 5px; }
.cand-role { display: block; font-size: .56rem; letter-spacing: .2em; text-transform: uppercase; color: #7dd3fc; }
.cand-mname { display: block; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; line-height: 1.15; overflow-wrap: anywhere; font-size: .95rem; }
.cand-mclass { display: block; font-size: .68rem; color: #cbd5e1; }

.cand-vm-btn {
  position: absolute; top: 9px; right: 8px; z-index: 3; padding: 2px 10px; border-radius: 99px; font-size: .62rem; font-weight: 700;
  color: #fef3c7; text-shadow: none; background: rgba(7, 11, 25, .8); border: 1px solid rgba(242, 210, 139, .6); cursor: pointer;
  transition: background-color .15s ease, color .15s ease;
}
.cand-vm-btn:hover, .cand-vm-btn:focus-visible { background: var(--gold); color: #2a1c04; outline: none; }

/* Ukuran tulisan mengikuti ukuran kartu */
@supports (width: 1cqw) {
  .cand-mname { font-size: clamp(.68rem, min(7.4cqw, 6.2cqh), 1.75rem); }
  .cand-mclass { font-size: clamp(.55rem, min(4.2cqw, 3.4cqh), .95rem); }
  .cand-role { font-size: clamp(.46rem, min(3.4cqw, 2.8cqh), .75rem); }
  .cand-no { width: clamp(24px, min(13cqw, 11cqh), 54px); height: clamp(24px, min(13cqw, 11cqh), 54px); font-size: clamp(.85rem, min(7cqw, 6cqh), 1.7rem); border-radius: 11px; }
  .cand-vm-btn { font-size: clamp(.46rem, min(3.8cqw, 3.2cqh), .78rem); padding: 2px clamp(6px, 3cqw, 12px); }
  .cand-sel { font-size: clamp(.46rem, min(3.4cqw, 2.8cqh), .72rem); }
  .cand-info { padding-top: clamp(24px, 16cqh, 70px); }
}
@container (max-width: 120px) { .cand-mclass, .cand-role { display: none; } }

/* ---------- Bilah bawah ---------- */
.bl-bar { flex: 0 0 auto; display: flex; align-items: center; gap: 16px; padding: 8px 14px; }
.bl-prog { flex: 1 1 auto; min-width: 0; }
.bl-prog-line { margin-bottom: 4px; font-size: .8rem; font-weight: 600; color: #e2e8f0; }
progress.bl-progress {
  display: block; width: 100%; height: 10px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.bl-progress::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.bl-progress::-webkit-progress-value { background: linear-gradient(90deg, var(--gold), #34d399); border-radius: 99px; transition: width .3s ease; }
progress.bl-progress::-moz-progress-bar { background: linear-gradient(90deg, var(--gold), #34d399); border-radius: 99px; }
.bl-error { flex: 0 1 auto; max-width: 40%; font-size: .8rem; font-weight: 600; color: #fca5a5; }
.bl-send {
  flex: 0 0 auto; min-width: 200px; font-weight: 800; letter-spacing: .05em; color: #2a1c04;
  background: linear-gradient(135deg, var(--gold), var(--gold2)); border: 0;
}
.bl-send:hover, .bl-send:focus-visible { color: #2a1c04; background: linear-gradient(135deg, #fbe3aa, #d9a84a); }
.bl-send.ready { animation: glow 1.8s ease-in-out infinite; }
@keyframes glow { 0%, 100% { box-shadow: 0 0 0 0 rgba(242, 210, 139, .55); } 50% { box-shadow: 0 0 0 9px rgba(242, 210, 139, 0); } }

/* ---------- Jendela visi dan misi ---------- */
.bl-dialog {
  width: min(92vw, 640px); max-height: 86vh; padding: 0; border: 1px solid rgba(242, 210, 139, .4);
  border-radius: 22px; background: #0b1224; color: #e2e8f0;
}
.bl-dialog::backdrop { background: rgba(0, 0, 0, .72); }
.bl-dlg-head { display: flex; align-items: center; gap: 14px; padding: 18px 20px; border-bottom: 1px solid rgba(242, 210, 139, .25); }
.bl-dlg-no {
  flex: 0 0 auto; width: 44px; height: 44px; display: grid; place-items: center; border-radius: 12px;
  font-size: 1.4rem; font-weight: 800; color: #fff; background: linear-gradient(135deg, #2563eb, #7c3aed);
}
.bl-dlg-cat { font-size: .72rem; letter-spacing: .2em; text-transform: uppercase; color: var(--gold); }
.bl-dlg-name { font-family: Georgia, serif; font-size: 1.3rem; font-weight: 700; color: #fff; }
.bl-dlg-body { max-height: 52vh; overflow: auto; padding: 14px 20px; line-height: 1.6; }
.bl-dlg-body h4 { margin: 14px 0 4px; font-size: .7rem; letter-spacing: .18em; text-transform: uppercase; color: #94a3b8; }
.bl-dlg-foot { margin: 0; padding: 12px 20px 18px; text-align: right; }

/* ---------- Layar kecil (HP) ---------- */
@media (max-width: 575.98px) {
  .bl-head { padding: 6px 12px 8px; }
  .bl-kicker { font-size: .52rem; letter-spacing: .3em; }
  .bl-voter { padding: 3px 10px; }
  .bl-voter-l, .bl-voter-c { display: none; }
  .bl-cat { padding: 6px 8px 8px; }
  .bl-cat-sub { display: none; }
  .bl-bar { flex-wrap: wrap; gap: 6px 10px; padding: 6px 10px; }
  .bl-error { order: -1; flex: 1 1 100%; max-width: none; }
  .bl-send { min-width: 140px; }
  .bl-prog-line { font-size: .72rem; }
}
@media (max-height: 520px) {
  .bl-kicker, .bl-cat-sub { display: none; }
}
@media (prefers-reduced-motion: reduce) {
  .cand, .cand-ph img, .bl-cat { transition: none; animation: none; }
  .cand:hover { transform: none; }
  .bl-send.ready, .bl-cat.need { animation: none; }
}
'@

$A_VoteJs = @'
// NESTA-FASE17
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('vote-form');
  if (!form) { return; }

  var main    = document.getElementById('bl-cats');
  var cats    = form.querySelectorAll('.bl-cat');
  var btn     = document.getElementById('vote-submit');
  var err     = document.getElementById('vote-error');
  var list    = document.getElementById('confirm-list');
  var send    = document.getElementById('confirm-send');
  var modalEl = document.getElementById('confirmModal');
  var modal   = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;
  var bar     = document.getElementById('vote-progress');
  var txt     = document.getElementById('vote-progress-text');

  // ---------------------------------------------------------------
  //  Susunan otomatis: semua calon selalu muat di satu layar
  // ---------------------------------------------------------------
  var GAP = 10, MAXW = 420;

  // Cari jumlah kolom k yang membuat kartu (rasio lebar:tinggi = ar) paling besar di kotak w x h
  function fitGrid(w, h, n, ar) {
    var best = { area: -1, k: 1, cw: 36, ch: 36 };
    if (!n) { return { area: Infinity, k: 1, cw: 36, ch: 36 }; }
    if (w <= 0 || h <= 0) { return best; }
    for (var k = 1; k <= n; k++) {
      var rows = Math.ceil(n / k);
      var cw = (w - GAP * (k - 1)) / k;
      var ch = (h - GAP * (rows - 1)) / rows;
      var w2 = Math.min(cw, ch * ar, MAXW);
      var h2 = w2 / ar;
      var a = w2 * h2;
      if (a > best.area + 1) { best = { area: a, k: k, cw: Math.max(36, Math.floor(w2)), ch: Math.max(36, Math.floor(h2)) }; }
    }
    return best;
  }

  function setCols(c) {
    var N = cats.length, r = Math.ceil(N / c), rem = N % c;
    main.style.gridTemplateColumns = 'repeat(' + c + ', minmax(0, 1fr))';
    main.style.gridTemplateRows = 'repeat(' + r + ', minmax(0, 1fr))';
    cats.forEach(function (cat, i) {
      cat.style.gridColumn = (i === N - 1 && rem !== 0) ? 'span ' + (c - rem + 1) : '';
    });
  }

  function measure(cat) {
    var box = cat.querySelector('.bl-cands');
    var n = box.querySelectorAll('.cand').length;
    var ar = parseFloat(box.getAttribute('data-ar')) || 0.8;
    var f = fitGrid(box.clientWidth, box.clientHeight, n, ar);
    f.n = n;
    return f;
  }

  function layout() {
    var N = cats.length;
    if (!N || !main || !main.clientWidth) { return; }
    var best = 1, bestScore = -1;
    for (var c = 1; c <= N; c++) {
      setCols(c);
      var min = Infinity;
      cats.forEach(function (cat) { var f = measure(cat); if (f.area < min) { min = f.area; } });
      if (min > bestScore + 1) { bestScore = min; best = c; }
    }
    setCols(best);
    cats.forEach(function (cat) {
      var f = measure(cat);
      var grid = cat.querySelector('.bl-grid');
      grid.style.gridTemplateColumns = 'repeat(' + f.k + ', ' + f.cw + 'px)';
      grid.style.gridTemplateRows = 'repeat(' + Math.max(1, Math.ceil(f.n / f.k)) + ', ' + f.ch + 'px)';
    });
  }

  var pending = false;
  function schedule() {
    if (pending) { return; }
    pending = true;
    window.requestAnimationFrame(function () { pending = false; layout(); });
  }
  if (window.ResizeObserver && main) { new ResizeObserver(schedule).observe(main); }
  window.addEventListener('resize', schedule);
  window.addEventListener('orientationchange', schedule);
  window.addEventListener('load', schedule);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(schedule); }
  layout();

  // ---------------------------------------------------------------
  //  Progres pilihan
  // ---------------------------------------------------------------
  function refresh() {
    var n = 0;
    cats.forEach(function (cat) {
      var done = !!cat.querySelector('input[type="radio"]:checked');
      cat.classList.toggle('done', done);
      if (done) { cat.classList.remove('need'); n++; }
      var st = cat.querySelector('[data-state]');
      if (st) { st.textContent = done ? 'Sudah dipilih' : 'Belum dipilih'; }
    });
    if (bar) { bar.max = cats.length; bar.value = n; }
    if (txt) { txt.textContent = 'Terpilih ' + n + ' dari ' + cats.length + ' kategori'; }
    if (btn) { btn.classList.toggle('ready', n === cats.length && cats.length > 0); }
    if (n === cats.length && err) { err.hidden = true; }
  }
  form.addEventListener('change', refresh);
  refresh();

  // ---------------------------------------------------------------
  //  Jendela visi, misi, dan profil
  // ---------------------------------------------------------------
  form.querySelectorAll('[data-dlg]').forEach(function (b) {
    var dlg = document.getElementById(b.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { b.hidden = true; return; }
    b.addEventListener('click', function () { dlg.showModal(); });
    dlg.addEventListener('click', function (ev) { if (ev.target === dlg) { dlg.close(); } });
  });

  // ---------------------------------------------------------------
  //  Kirim suara (dengan jendela konfirmasi)
  // ---------------------------------------------------------------
  form.addEventListener('submit', function (ev) { ev.preventDefault(); });   // Enter tidak mengirim formulir

  btn.addEventListener('click', function () {
    var missing = [];
    list.textContent = '';

    cats.forEach(function (cat) {
      var name = cat.getAttribute('data-cat-name') || 'Kategori';
      var pick = cat.querySelector('input[type="radio"]:checked');
      if (!pick) {
        missing.push(name);
        cat.classList.remove('need');
        void cat.offsetWidth;
        cat.classList.add('need');
        return;
      }
      var li = document.createElement('li');
      li.className = 'mb-2';
      var small = document.createElement('div');
      small.className = 'small text-secondary';
      small.textContent = name;
      var strong = document.createElement('div');
      strong.className = 'fw-semibold';
      strong.textContent = pick.getAttribute('data-label') || '';
      li.appendChild(small);
      li.appendChild(strong);
      list.appendChild(li);
    });

    if (missing.length) {
      err.textContent = 'Anda belum memilih di: ' + missing.join(', ') + '.';
      err.hidden = false;
      setTimeout(function () { cats.forEach(function (c) { c.classList.remove('need'); }); }, 1500);
      return;
    }
    err.hidden = true;
    if (modal) { modal.show(); }
    else if (window.confirm('Kirim suara? Suara tidak dapat diubah.')) { form.submit(); }
  });

  send.addEventListener('click', function () {
    send.disabled = true;
    btn.disabled = true;
    send.textContent = 'Mengirim...';
    form.submit();
  });
});
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 17  |  Surat Suara Satu Layar yang Elegan' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 66)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil Fase 06 / 11'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Controllers\VotingController.php','app\Views\voting\ballot.php','app\Views\layouts\vote.php','app\Models\Category.php','app\Models\Candidate.php','public\assets\js\vote.js','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 06 / 11 belum lengkap.'); throw ('File hilang: ' + $need) }
    }
    $layoutTxt = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'app\Views\layouts\vote.php'))
    if ($layoutTxt -notmatch 'vote\.js') { Say-Warn 'layouts/vote.php tidak memuat vote.js. Surat suara tidak akan berfungsi; periksa Fase 06.' }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder (tanpa perubahan database, rute, dan controller)'
    foreach ($d in @('app/Views/voting','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file'
    Write-Full 'app/Views/voting/ballot.php'   $V_Ballot       'Surat suara dibuat ulang: satu layar, kartu foto, tombol Visi & Misi, bilah kirim di bawah'
    Write-Full 'public/assets/css/ballot-fit.css' $A_BallotFitCss 'Gaya navy-emas, kunci satu layar, kartu dengan container query, jendela visi misi'
    Write-Full 'public/assets/js/vote.js'      $A_VoteJs        'Penghitung susunan kategori dan kartu otomatis, progres, konfirmasi kirim'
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
        $c = Get-HttpStatus ($baseUrl + '/vote')
        if ($c -eq 401) { Say-Ok '/vote tanpa sesi pemilih ditolak dengan benar (401)' } else { Say-Warn ('/vote tanpa sesi memberi kode ' + $c + ' (harapannya 401).') }
        foreach ($a in @('/assets/css/ballot-fit.css','/assets/js/vote.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        Say-Info 'Uji surat suara sungguhan (scan QR, pilih, kirim) dilakukan manual. Pemilihan harus berstatus BERLANGSUNG.'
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
        'FASE 17 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Surat suara kini SATU LAYAR: tanpa geser atas-bawah / kiri-kanan.',
        'Susunan kategori dan kartu menyesuaikan jumlah calon dan ukuran layar.',
        'Visi, misi, profil: tombol "Visi & Misi" di pojok kartu.',
        '',
        'Tekan Ctrl+F5 di browser agar CSS dan JS baru terpakai.',
        'Uji dengan scan QR pada pemilihan berstatus BERLANGSUNG.'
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