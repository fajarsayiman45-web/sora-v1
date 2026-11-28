<#
.SYNOPSIS
    NESTA E-VOTING - Fase 11: Surat Suara Kartu Foto (modern) dan Tombol Kembali ke Login

.DESCRIPTION
    1. Halaman memilih dibuat ulang: setiap calon tampil sebagai kartu foto penuh dengan nomor urut,
       nama di atas gradasi gelap (selalu terbaca), tanda centang saat dipilih, dan visi/misi yang bisa
       dibuka. Semua tulisan berada di atas panel gelap, jadi tidak bertabrakan dengan gambar latar.
       Ada penunjuk progres "Terpilih X dari Y kategori".
    2. Halaman setelah memilih (dan halaman pesan lain) mendapat tombol "Kembali ke Halaman Login".

    TIDAK ADA perubahan database dan TIDAK ADA perubahan rute.
    File lama yang diganti dicadangkan dulu ke storage\cache\backup-fase11-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase11-surat-suara.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 11' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-1])'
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase11-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
<?php // NESTA-FASE11
$cls   = (string) ($row['class_name'] ?? '');
$total = count($categories);
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot.css')) ?>">

<section class="vote-panel ballot-hero">
  <div class="ballot-kicker">Surat Suara Elektronik</div>
  <h1 class="ballot-title"><?= e($row['election_name']) ?></h1>
  <div class="ballot-voter">
    <span class="ballot-voter-label">Pemilih</span>
    <strong><?= e($row['full_name']) ?></strong>
    <?php if ($cls !== ''): ?><span class="ballot-voter-class"><?= e($cls) ?></span><?php endif; ?>
  </div>
  <p class="ballot-hint">
    Pilih <strong>satu calon di setiap kategori</strong>, lalu tekan "Kirim Suara".
    Suara bersifat rahasia dan tidak dapat diubah setelah dikirim.
  </p>
</section>

<form id="vote-form" method="post" action="<?= e(url('/vote')) ?>" novalidate>
  <?= csrf_field() ?>

  <?php foreach ($categories as $c): ?>
    <?php $cid = (int) $c['id']; ?>
    <fieldset class="vote-cat vote-panel cat-panel" data-cat-name="<?= e($c['category_name']) ?>">
      <legend class="cat-legend">
        <span class="cat-title"><?= e($c['category_name']) ?></span>
        <span class="cat-sub"><?= e(\App\Models\Category::typeLabel((string) $c['category_type'])) ?> &middot; pilih satu</span>
        <span class="cat-state" data-state>Belum dipilih</span>
      </legend>

      <div class="row g-4 justify-content-center">
        <?php foreach ($c['options'] as $o): ?>
          <?php
          $oid = (int) $o['id'];
          $mem = [];
          foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
              if (!empty($o['members'][$pos])) { $mem[$pos] = $o['members'][$pos]; }
          }
          $pair  = count($mem) > 1;
          $hasVM = !empty($o['vision']) || !empty($o['mission']);
          $hasBio = false;
          foreach ($mem as $m) { if (!empty($m['biography'])) { $hasBio = true; } }
          ?>
          <div class="col-12 col-sm-6 col-lg-4">
            <div class="cand">
              <input class="vote-radio" type="radio" name="choice[<?= $cid ?>]" id="opt<?= $oid ?>" value="<?= $oid ?>"
                     data-label="No. <?= (int) $o['ballot_number'] ?> - <?= e($o['option_name']) ?>">
              <label class="cand-card<?= $pair ? ' is-pair' : '' ?>" for="opt<?= $oid ?>">
                <div class="cand-photos<?= $pair ? ' pair' : '' ?>">
                  <?php foreach ($mem as $pos => $m): ?>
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
                <span class="cand-tick" aria-hidden="true">&#10003;</span>
                <div class="cand-info">
                  <?php foreach ($mem as $pos => $m): ?>
                    <div class="cand-m">
                      <?php if ($pair): ?><span class="cand-role"><?= e(\App\Models\Candidate::positionLabel($pos)) ?></span><?php endif; ?>
                      <span class="cand-mname"><?= e($m['full_name']) ?></span>
                      <?php if (!empty($m['class_name'])): ?><span class="cand-mclass"><?= e($m['class_name']) ?></span><?php endif; ?>
                    </div>
                  <?php endforeach; ?>
                </div>
              </label>

              <?php if ($hasVM || $hasBio): ?>
                <details class="cand-vm">
                  <summary>Lihat visi, misi dan profil</summary>
                  <div class="cand-vm-body">
                    <?php if (!empty($o['vision'])): ?>
                      <h4>Visi</h4>
                      <div><?= nl2br(e($o['vision'])) ?></div>
                    <?php endif; ?>
                    <?php if (!empty($o['mission'])): ?>
                      <h4>Misi</h4>
                      <div><?= nl2br(e($o['mission'])) ?></div>
                    <?php endif; ?>
                    <?php foreach ($mem as $pos => $m): ?>
                      <?php if (!empty($m['biography'])): ?>
                        <h4>Profil <?= e($m['full_name']) ?></h4>
                        <div><?= nl2br(e($m['biography'])) ?></div>
                      <?php endif; ?>
                    <?php endforeach; ?>
                  </div>
                </details>
              <?php endif; ?>
            </div>
          </div>
        <?php endforeach; ?>
      </div>
    </fieldset>
  <?php endforeach; ?>

  <div class="vote-actions vote-panel">
    <div class="vote-progress-line">
      <span id="vote-progress-text">Terpilih 0 dari <?= (int) $total ?> kategori</span>
    </div>
    <progress id="vote-progress" class="vote-progress" max="<?= (int) $total ?>" value="0"></progress>
    <div id="vote-error" class="text-danger small mt-2" role="alert" hidden></div>
    <button type="button" id="vote-submit" class="btn btn-nesta btn-lg w-100 mt-3">Kirim Suara</button>
  </div>
</form>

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

$V_VoteMessage = @'
<?php // NESTA-FASE11 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">
<section class="login-card glass qr-state">
  <div class="qr-icon <?= e($tone) ?>"><?= $icon ?></div>
  <h1 class="h4 mb-2"><?= e($heading) ?></h1>
  <p class="text-secondary mb-0"><?= e($text) ?></p>
  <a class="btn btn-nesta btn-lg w-100 mt-4" href="<?= e(url('/login')) ?>">Kembali ke Halaman Login</a>
  <p class="foot-note mt-3 mb-0">NESTA E-VOTING</p>
</section>
'@

$A_BallotCss = @'
/* NESTA-FASE11 - surat suara kartu foto. Tanpa style="" di HTML karena diblokir CSP. */
.vote-wrap { max-width: 1040px; }

/* Panel gelap: semua tulisan berada di atas panel ini, bukan langsung di atas gambar latar */
.vote-panel {
  background: rgba(7, 11, 25, .82);
  border: 1px solid rgba(255, 255, 255, .12);
  border-radius: 24px;
  -webkit-backdrop-filter: blur(12px);
  backdrop-filter: blur(12px);
  box-shadow: 0 18px 50px rgba(0, 0, 0, .45);
}

.ballot-hero { padding: 28px 22px; margin-bottom: 24px; text-align: center; }
.ballot-kicker { font-size: .72rem; letter-spacing: .35em; text-transform: uppercase; color: #7dd3fc; }
.ballot-title {
  margin: 8px 0 14px; color: #fff; font-weight: 700; line-height: 1.2;
  font-family: Georgia, 'Times New Roman', serif; font-size: clamp(1.5rem, 4.5vw, 2.4rem);
}
.ballot-voter {
  display: inline-flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 8px 10px;
  padding: 8px 16px; border-radius: 99px; background: rgba(255, 255, 255, .08); border: 1px solid rgba(255, 255, 255, .14);
}
.ballot-voter-label { font-size: .75rem; letter-spacing: .15em; text-transform: uppercase; color: #94a3b8; }
.ballot-voter-class { font-size: .85rem; color: #cbd5e1; }
.ballot-hint { margin: 16px auto 0; max-width: 560px; color: #cbd5e1; font-size: .95rem; line-height: 1.55; }

.vote-cat.vote-panel.cat-panel { padding: 22px 18px 26px; margin-bottom: 26px; min-width: 0; }
.cat-legend {
  display: flex; flex-wrap: wrap; align-items: baseline; gap: 6px 14px;
  float: none; width: 100%; padding: 0 0 14px; margin: 0 0 20px;
  border-bottom: 1px solid rgba(255, 255, 255, .12);
}
.cat-title { font-family: Georgia, 'Times New Roman', serif; font-size: 1.5rem; font-weight: 700; color: #fff; }
.cat-sub { font-size: .85rem; color: #94a3b8; }
.cat-state {
  margin-left: auto; padding: 4px 12px; border-radius: 99px; font-size: .78rem; font-weight: 600;
  color: #fde68a; background: rgba(250, 204, 21, .14); border: 1px solid rgba(250, 204, 21, .45);
}
.vote-cat.done .cat-state { color: #6ee7b7; background: rgba(52, 211, 153, .14); border-color: rgba(52, 211, 153, .5); }

/* Kartu calon */
.cand {
  position: relative; display: flex; flex-direction: column; height: 100%; overflow: hidden;
  border-radius: 22px; background: #0b1224; border: 2px solid rgba(255, 255, 255, .14);
  transition: transform .2s ease, border-color .2s ease, box-shadow .2s ease;
}
.cand:hover { transform: translateY(-4px); border-color: rgba(56, 189, 248, .65); }
.cand:has(.vote-radio:checked) {
  border-color: #34d399; box-shadow: 0 0 0 4px rgba(52, 211, 153, .28), 0 18px 40px rgba(0, 0, 0, .5);
}
.cand:has(.vote-radio:focus-visible) { outline: 3px solid #38bdf8; outline-offset: 3px; }

.cand-card { position: relative; display: block; flex: 1 1 auto; margin: 0; cursor: pointer; }
.cand-photos { position: relative; display: grid; grid-template-columns: 1fr; aspect-ratio: 4 / 5; background: #111a33; }
.cand-photos.pair { grid-template-columns: 1fr 1fr; }
.cand-ph { position: relative; min-width: 0; overflow: hidden; }
.cand-ph + .cand-ph { border-left: 2px solid rgba(255, 255, 255, .2); }
.cand-ph img {
  position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center 20%;
  transition: transform .5s ease;
}
.cand:hover .cand-ph img { transform: scale(1.04); }
.cand-ph-empty {
  position: absolute; inset: 0; display: grid; place-items: center;
  font-family: Georgia, 'Times New Roman', serif; font-size: 4rem; font-weight: 700; color: rgba(255, 255, 255, .85);
  background: linear-gradient(135deg, #1e3a8a, #6d28d9);
}

.cand-no {
  position: absolute; top: 14px; left: 14px; width: 48px; height: 48px; display: grid; place-items: center;
  border-radius: 14px; border: 2px solid rgba(255, 255, 255, .4); font-size: 1.5rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #2563eb, #7c3aed); box-shadow: 0 6px 18px rgba(0, 0, 0, .45);
}
.cand-tick {
  position: absolute; top: 14px; right: 14px; width: 40px; height: 40px; display: none; place-items: center;
  border-radius: 50%; font-size: 1.2rem; font-weight: 800; color: #052e1b; background: #34d399;
  box-shadow: 0 6px 18px rgba(0, 0, 0, .45);
}
.vote-radio:checked + .cand-card .cand-tick { display: grid; }

/* Nama di atas gradasi gelap pekat agar selalu terbaca di atas foto apa pun */
.cand-info {
  position: absolute; left: 0; right: 0; bottom: 0; padding: 80px 16px 16px; color: #fff;
  text-shadow: 0 1px 3px rgba(0, 0, 0, .8);
  background: linear-gradient(to top, rgba(4, 8, 20, .97) 0%, rgba(4, 8, 20, .9) 48%, rgba(4, 8, 20, 0) 100%);
}
.cand-m + .cand-m { margin-top: 10px; }
.cand-role { display: block; font-size: .68rem; letter-spacing: .2em; text-transform: uppercase; color: #7dd3fc; }
.cand-mname {
  display: block; font-family: Georgia, 'Times New Roman', serif; font-size: 1.5rem; font-weight: 700;
  line-height: 1.2; overflow-wrap: anywhere;
}
.cand-card.is-pair .cand-mname { font-size: 1.15rem; }
.cand-mclass { display: block; margin-top: 2px; font-size: .82rem; color: #cbd5e1; }

/* Visi dan misi: panel gelap solid */
.cand-vm { background: rgba(12, 18, 40, .97); border-top: 1px solid rgba(255, 255, 255, .1); }
.cand-vm summary {
  display: flex; justify-content: space-between; align-items: center; padding: 13px 16px;
  font-weight: 600; color: #7dd3fc; cursor: pointer; list-style: none;
}
.cand-vm summary::-webkit-details-marker { display: none; }
.cand-vm summary::after { content: '+'; font-size: 1.3rem; line-height: 1; }
.cand-vm[open] summary::after { content: '\2212'; }
.cand-vm-body { padding: 0 16px 16px; font-size: .92rem; line-height: 1.6; color: #e2e8f0; }
.cand-vm-body h4 { margin: 14px 0 4px; font-size: .7rem; letter-spacing: .18em; text-transform: uppercase; color: #94a3b8; }

/* Bilah kirim suara + progres */
.vote-actions.vote-panel { padding: 16px 18px; }
.vote-progress-line { margin-bottom: 8px; font-size: .9rem; font-weight: 600; color: #e2e8f0; }
progress.vote-progress {
  display: block; width: 100%; height: 10px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.vote-progress::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.vote-progress::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.vote-progress::-moz-progress-bar { background: #34d399; border-radius: 99px; }

@media (max-width: 575.98px) {
  .ballot-hero { padding: 22px 16px; }
  .vote-cat.vote-panel.cat-panel { padding: 18px 12px 22px; }
  .cat-state { margin-left: 0; }
}
@media (prefers-reduced-motion: reduce) {
  .cand, .cand-ph img { transition: none; }
  .cand:hover { transform: none; }
  .cand:hover .cand-ph img { transform: none; }
}
'@

$A_VoteJs = @'
// NESTA-FASE11
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('vote-form');
  if (!form) { return; }

  var btn     = document.getElementById('vote-submit');
  var err     = document.getElementById('vote-error');
  var list    = document.getElementById('confirm-list');
  var send    = document.getElementById('confirm-send');
  var modalEl = document.getElementById('confirmModal');
  var modal   = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;
  var cats    = form.querySelectorAll('fieldset.vote-cat');
  var bar     = document.getElementById('vote-progress');
  var txt     = document.getElementById('vote-progress-text');

  // Perbarui penanda "Sudah dipilih" dan progres
  function refresh() {
    var n = 0;
    cats.forEach(function (fs) {
      var done = !!fs.querySelector('input[type="radio"]:checked');
      fs.classList.toggle('done', done);
      var st = fs.querySelector('[data-state]');
      if (st) { st.textContent = done ? 'Sudah dipilih' : 'Belum dipilih'; }
      if (done) { n++; }
    });
    if (bar) { bar.max = cats.length; bar.value = n; }
    if (txt) { txt.textContent = 'Terpilih ' + n + ' dari ' + cats.length + ' kategori'; }
  }
  form.addEventListener('change', refresh);
  refresh();

  // Enter tidak boleh mengirim formulir; pengiriman hanya lewat tombol konfirmasi.
  form.addEventListener('submit', function (ev) { ev.preventDefault(); });

  btn.addEventListener('click', function () {
    var missing = [];
    var firstMissing = null;
    list.textContent = '';

    cats.forEach(function (fs) {
      var name = fs.getAttribute('data-cat-name') || 'Kategori';
      var pick = fs.querySelector('input[type="radio"]:checked');
      if (!pick) {
        missing.push(name);
        if (!firstMissing) { firstMissing = fs; }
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
      if (firstMissing && firstMissing.scrollIntoView) {
        firstMissing.scrollIntoView({ behavior: 'smooth', block: 'start' });
      }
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
    Write-Host '    NESTA E-VOTING  |  FASE 11  |  Surat Suara Kartu Foto dan Tombol Kembali ke Login' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 76)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil Fase 06 / 10'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Controllers\VotingController.php','app\Views\voting\ballot.php','app\Views\voting\message.php','app\Views\layouts\vote.php','public\assets\js\vote.js','public\assets\css\vote.css','app\Models\Category.php','app\Models\Candidate.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 06 belum lengkap.'); throw ('File hilang: ' + $need) }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder (tanpa perubahan database dan rute)'
    foreach ($d in @('app/Views/voting','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file'
    Write-Full 'app/Views/voting/ballot.php'   $V_Ballot      'Surat suara dibuat ulang: kartu foto penuh, nomor urut, centang, visi/misi, progres'
    Write-Full 'app/Views/voting/message.php'  $V_VoteMessage 'Ditambah tombol "Kembali ke Halaman Login" (halaman selesai memilih dan halaman pesan lain)'
    Write-Full 'public/assets/css/ballot.css'  $A_BallotCss   'Gaya kartu foto, panel gelap, gradasi nama, progres'
    Write-Full 'public/assets/js/vote.js'      $A_VoteJs       'Ditambah penunjuk progres, status per kategori, gulir ke kategori yang belum dipilih'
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
        try {
            $dp = Invoke-WebRequest -Uri ($baseUrl + '/vote/done') -UseBasicParsing -TimeoutSec 8
            if ($dp.Content -match 'Kembali ke Halaman Login') { Say-Ok '/vote/done memuat tombol "Kembali ke Halaman Login"' }
            else { Say-Warn 'Tombol kembali belum tampil di /vote/done.' }
        } catch { Say-Warn 'Isi /vote/done tidak bisa diperiksa.' }
        foreach ($a in @('/assets/css/ballot.css','/assets/js/vote.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        Say-Info 'Uji surat suara sungguhan (scan QR, pilih, kirim) dilakukan manual, lihat daftar uji di chat.'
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
        'FASE 11 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Surat suara: kartu foto penuh, nama terbaca di atas gradasi gelap,',
        '             visi/misi bisa dibuka, progres "Terpilih X dari Y".',
        'Setelah memilih: tombol "Kembali ke Halaman Login".',
        '',
        'Pemilihan harus berstatus BERLANGSUNG agar bisa diuji.'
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
