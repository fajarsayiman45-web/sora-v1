<#
.SYNOPSIS
    NESTA E-VOTING - Fase 19: Visi di kartu calon, susunan kartu proporsional, dan menu Reset Pemilihan

.DESCRIPTION
    1. Surat suara: visi ditempel di bawah nama calon, ukuran tulisan mengikuti ukuran foto/kartu.
    2. Susunan: jika ada 2 kategori atau lebih, kategori yang calonnya banyak mendapat ruang lebih besar
       (tidak dibagi setengah-setengah). Jika hanya 1 kategori, kartu memenuhi seluruh layar.
    3. Menu "Reset Pemilihan" (khusus Super Admin) untuk uji coba: suara dikosongkan, semua pemilih bisa
       memilih lagi, pemilihan kembali berstatus Berlangsung.

    TIDAK ADA perubahan struktur database. File lama dicadangkan ke storage\cache\backup-fase19-...
    Aman dijalankan berulang kali.
    Syarat: Fase 14 dan Fase 17 (dan 18) sudah dijalankan.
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase19-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Written  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/5 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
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
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
    [void]$script:Written.Add($full)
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
}

# =====================================================================
#  ISI FILE
# =====================================================================

$A_BallotVisCss = @'
/* NESTA-FASE19 - visi di kartu calon, tulisan mengikuti ukuran kartu, mode satu kategori memenuhi layar.
   Dimuat SETELAH ballot-fit.css. Tanpa style="" di HTML karena diblokir CSP. */
.cand-info { display: flex; flex-direction: column; align-items: center; }
.cand-sel { align-self: center; }
.cand-vis {
  order: 9; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; overflow: hidden;
  margin-top: 6px; padding-top: 5px; width: 100%; border-top: 1px solid rgba(242, 210, 139, .45);
  font-size: .7rem; line-height: 1.35; color: #eef2fa; text-align: center;
}
.cand-vis::before { content: 'Visi: '; font-weight: 700; color: var(--gold, #f2d28b); }

@supports (width: 1cqw) {
  .cand-info { padding-top: clamp(30px, 24cqh, 130px); }
  .cand-vis  { font-size: clamp(.5rem, min(4.3cqw, 3.4cqh), .95rem); }
  .bl-fill .cand-mname { font-size: clamp(1rem, min(8cqw, 6.5cqh), 3.2rem); }
  .bl-fill .cand-mclass { font-size: clamp(.75rem, min(4cqw, 3.2cqh), 1.3rem); }
  .bl-fill .cand-vis { font-size: clamp(.7rem, min(3.6cqw, 2.8cqh), 1.4rem); }
  .bl-fill .cand-no { width: clamp(34px, min(12cqw, 10cqh), 80px); height: clamp(34px, min(12cqw, 10cqh), 80px); font-size: clamp(1.1rem, min(7cqw, 6cqh), 2.4rem); }
}
@container (min-height: 340px) { .cand-vis { -webkit-line-clamp: 4; line-clamp: 4; } }
@container (min-height: 480px) { .cand-vis { -webkit-line-clamp: 6; line-clamp: 6; } }
@container (max-height: 190px) { .cand-vis { display: none; } }
@container (max-width: 130px)  { .cand-vis { display: none; } }
'@

$A_VoteJs = @'
// NESTA-FASE19
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('vote-form');
  if (!form) { return; }

  var root    = document.getElementById('ballot');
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
  //  Susunan otomatis
  // ---------------------------------------------------------------
  var GAP = 10, MAXW = 640;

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

  // Atur lajur kategori. wts (opsional) = bobot ruang per kategori (dipakai saat tersusun 1 kolom atau 1 baris)
  function tracks(c, wts) {
    var N = cats.length, r = Math.ceil(N / c), rem = N % c, i, cols = [], rows = [];
    for (i = 0; i < c; i++) { cols.push('minmax(0, ' + ((c === N && wts) ? wts[i] : 1) + 'fr)'); }
    for (i = 0; i < r; i++) { rows.push('minmax(0, ' + ((c === 1 && wts) ? wts[i] : 1) + 'fr)'); }
    main.style.gridTemplateColumns = cols.join(' ');
    main.style.gridTemplateRows = rows.join(' ');
    cats.forEach(function (cat, idx) {
      cat.style.gridColumn = (idx === N - 1 && rem !== 0) ? 'span ' + (c - rem + 1) : '';
    });
  }

  function boxOf(cat) { return cat.querySelector('.bl-cands'); }
  function countOf(cat) { return cat.querySelectorAll('.cand').length; }
  function arOf(cat) { return parseFloat(boxOf(cat).getAttribute('data-ar')) || 0.8; }

  function measure(cat) {
    var box = boxOf(cat);
    return fitGrid(box.clientWidth, box.clientHeight, countOf(cat), arOf(cat));
  }
  function score() {
    var min = Infinity, sum = 0;
    cats.forEach(function (cat) { var a = measure(cat).area; if (a < min) { min = a; } sum += a; });
    return { min: min, sum: sum };
  }

  // Satu kategori: kartu memenuhi SELURUH area (tidak dikunci rasio)
  function fillOne(cat) {
    var box = boxOf(cat), grid = cat.querySelector('.bl-grid');
    var n = countOf(cat), ar = arOf(cat);
    var w = box.clientWidth, h = box.clientHeight;
    var bestK = 1, bestDev = Infinity;
    for (var k = 1; k <= n; k++) {
      var r = Math.ceil(n / k);
      var cw = (w - GAP * (k - 1)) / k, ch = (h - GAP * (r - 1)) / r;
      if (cw <= 0 || ch <= 0) { continue; }
      var dev = Math.abs(Math.log((cw / ch) / ar)) + (k * r - n) * 0.25;
      if (dev < bestDev) { bestDev = dev; bestK = k; }
    }
    var rows = Math.max(1, Math.ceil(n / bestK));
    grid.style.gridTemplateColumns = 'repeat(' + bestK + ', minmax(0, 1fr))';
    grid.style.gridTemplateRows = 'repeat(' + rows + ', minmax(0, 1fr))';
    grid.setAttribute('data-fit', '1');
  }

  function layout() {
    var N = cats.length;
    if (!N || !main || !main.clientWidth) { return; }
    if (root) { root.classList.toggle('bl-fill', N === 1); }

    if (N === 1) { tracks(1, null); fillOne(cats[0]); return; }

    // 2 kategori atau lebih: coba beberapa susunan, pilih yang kartunya paling besar.
    var ns = [], sq = [];
    cats.forEach(function (cat) { var n = Math.max(1, countOf(cat)); ns.push(n); sq.push(Math.sqrt(n)); });
    var opts = [];
    for (var c = 1; c <= N; c++) {
      opts.push({ c: c, w: null });
      if (c === 1 || c === N) { opts.push({ c: c, w: ns }); opts.push({ c: c, w: sq }); }
    }
    var best = null, bestS = null;
    opts.forEach(function (o) {
      tracks(o.c, o.w);
      var s = score();
      if (!best || s.min > bestS.min * 1.02) { best = o; bestS = s; }
    });
    tracks(best.c, best.w);

    cats.forEach(function (cat) {
      var f = measure(cat), grid = cat.querySelector('.bl-grid');
      grid.style.gridTemplateColumns = 'repeat(' + f.k + ', ' + f.cw + 'px)';
      grid.style.gridTemplateRows = 'repeat(' + Math.max(1, Math.ceil(countOf(cat) / f.k)) + ', ' + f.ch + 'px)';
      grid.setAttribute('data-fit', '1');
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

$F_ResetService = @'
<?php
// NESTA-FASE19
declare(strict_types=1);

namespace App\Services;

/**
 * Reset pemilihan UNTUK UJI COBA: mengosongkan suara dan hak pilih yang terpakai.
 * Untuk pemilihan sungguhan, matikan dengan ALLOW_RESET=false di file .env.
 */
final class ResetService
{
    public static function allowed(): bool
    {
        return filter_var(env('ALLOW_RESET', 'true'), FILTER_VALIDATE_BOOLEAN);
    }

    public static function canReset(array $e): bool
    {
        return in_array((string) $e['status'], ['active', 'closed', 'published'], true);
    }

    public static function overview(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.status, e.end_at,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted,
                  (SELECT COUNT(*) FROM votes v WHERE v.election_id = e.id) AS vote_rows
                FROM elections e WHERE e.status <> 'draft' ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
    }

    /** @return array{ok:bool,message:string} */
    public static function reset(array $e): array
    {
        if (!self::canReset($e)) {
            return ['ok' => false, 'message' => 'Hanya pemilihan berstatus Berlangsung, Ditutup, atau Hasil dibuka yang bisa direset.'];
        }
        $eid = (int) $e['id'];
        $pdo = db();
        $now = time();
        $extend = strtotime((string) $e['end_at']) < $now + 3600;
        $newEnd = date('Y-m-d H:i:s', $now + 86400);
        $newExp = date('Y-m-d H:i:s', $now + 2 * 86400);

        $pdo->beginTransaction();
        try {
            $s1 = $pdo->prepare('DELETE FROM votes WHERE election_id = :e');
            $s1->execute(['e' => $eid]);
            $votes = $s1->rowCount();

            $s2 = $pdo->prepare('DELETE FROM voter_participation WHERE election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)');
            $s2->execute(['e' => $eid]);
            $voters = $s2->rowCount();

            $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $eid]);

            if ($extend) {
                $pdo->prepare("UPDATE elections SET status = 'active', end_at = :x WHERE id = :e")->execute(['x' => $newEnd, 'e' => $eid]);
                $pdo->prepare(
                    'UPDATE qr_tokens SET expires_at = :x WHERE revoked_at IS NULL AND expires_at < :x2
                     AND election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)'
                )->execute(['x' => $newExp, 'x2' => $newExp, 'e' => $eid]);
            } else {
                $pdo->prepare("UPDATE elections SET status = 'active' WHERE id = :e")->execute(['e' => $eid]);
            }
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[reset] ' . $ex->getMessage());
            return ['ok' => false, 'message' => 'Reset gagal dan dibatalkan. Tidak ada data yang berubah.'];
        }

        $msg = $votes . ' baris suara dihapus, ' . $voters . ' hak pilih dikembalikan. Pemilihan berstatus Berlangsung lagi'
            . ($extend ? ' (waktu selesai diperpanjang 24 jam dari sekarang).' : '.');
        return ['ok' => true, 'message' => $msg];
    }
}
'@

$F_ResetController = @'
<?php
// NESTA-FASE19
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\ResetService;

/** Reset pemilihan untuk uji coba. Hanya Super Admin (diatur di routes/web.php). */
final class ResetController
{
    public function index(): void
    {
        View::render('reset/index', [
            'title'   => 'Reset Pemilihan',
            'rows'    => ResetService::overview(),
            'allowed' => ResetService::allowed(),
        ], 'main');
    }

    public function run(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        $eid = (int) $e['id'];

        if (!ResetService::allowed()) {
            flash('error', 'Fitur reset dimatikan (ALLOW_RESET=false di file .env).');
            redirect('/reset');
        }

        $uid = (int) auth_user()['id'];
        $row = User::findById($uid);
        $pw  = (string) ($_POST['password'] ?? '');
        if (!$row || !password_verify($pw, (string) $row['password_hash'])) {
            AuditService::log('reset_failed', 'election', (string) $eid, 'Reset ditolak: password salah (' . $e['election_code'] . ')');
            flash('error', 'Password Anda salah. Reset dibatalkan.');
            redirect('/reset');
        }
        if (strtoupper(Input::str('confirm')) !== 'RESET') {
            flash('error', 'Ketik kata RESET (huruf besar) pada kolom konfirmasi.');
            redirect('/reset');
        }

        $r = ResetService::reset($e);
        if (!$r['ok']) {
            AuditService::log('reset_failed', 'election', (string) $eid, 'Reset gagal: ' . $r['message']);
            flash('error', $r['message']);
            redirect('/reset');
        }

        AuditService::log('election_reset', 'election', (string) $eid, 'RESET UJI COBA ' . $e['election_code'] . ': ' . $r['message']);
        flash('success', $e['election_name'] . ': ' . $r['message']);
        redirect('/reset');
    }
}
'@

$V_ResetIndex = @'
<?php // NESTA-FASE19 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Reset Pemilihan (Uji Coba)</h2>
  <p class="text-secondary mb-0">
    Mengosongkan semua suara, mengembalikan hak pilih semua pemilih, dan menjadikan pemilihan Berlangsung lagi.
    QR Code yang sudah dicetak tetap bisa dipakai.
  </p>
</div>

<?php if (!$allowed): ?>
  <div class="alert alert-secondary" role="alert">Fitur reset sedang dimatikan (<code>ALLOW_RESET=false</code> di file <code>.env</code>).</div>
<?php else: ?>
  <div class="alert alert-warning" role="alert">
    <strong>Hati-hati:</strong> reset <u>menghapus permanen</u> suara dan catatan pembukaan hasil pemilihan itu.
    Gunakan hanya untuk uji coba, dan buat <a class="alert-link" href="<?= e(url('/backup')) ?>">cadangan</a> lebih dulu bila ragu.
    Untuk pemilihan sungguhan, isi <code>ALLOW_RESET=false</code> di file <code>.env</code>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th><th class="text-center">Baris suara</th><th>Reset</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $can = $allowed && \App\Services\ResetService::canReset($r); ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="text-center"><?= (int) $r['vote_rows'] ?></td>
          <td>
            <?php if ($can): ?>
              <form method="post" action="<?= e(url('/reset/' . (int) $r['id'])) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                    data-confirm="Reset pemilihan ini? Semua suara dihapus dan semua pemilih bisa memilih lagi.">
                <?= csrf_field() ?>
                <input type="password" class="form-control form-control-sm w-input-md" name="password" placeholder="Password Anda" autocomplete="current-password" required>
                <input type="text" class="form-control form-control-sm w-input-sm" name="confirm" placeholder="ketik RESET" autocomplete="off" required>
                <button type="submit" class="btn btn-sm btn-outline-danger">Reset</button>
              </form>
            <?php else: ?>
              <span class="small text-secondary"><?= $allowed ? 'Belum ada suara yang perlu direset' : 'Dimatikan' ?></span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

# ---------------- Tambalan ----------------

$P_VisOld = @'
<span class="cand-sel">&#10003; Dipilih</span>
'@
$P_VisNew = @'
<span class="cand-sel">&#10003; Dipilih</span>
                      <?php if (!empty($o['vision'])): ?><span class="cand-vis"><?= e(mb_strimwidth((string) $o['vision'], 0, 300, '...')) ?></span><?php endif; ?>
'@

$P_LinkOld = @'
<div id="ballot" class="bl" data-total="<?= (int) $total ?>">
'@
$P_LinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-vis.css')) ?>?v=19">
<div id="ballot" class="bl" data-total="<?= (int) $total ?>">
'@

$P_VerOld = @'
vote.js')) ?>?v=18"
'@
$P_VerNew = @'
vote.js')) ?>?v=19"
'@

$P_RoutesRegex = @'
\n\];\s*$
'@
$P_RoutesNew = @'


    // ---- Fase 19: reset pemilihan untuk uji coba (HANYA Super Admin) ----
    ['GET',  '/reset',        'ResetController@index', ['auth', 'role:super_admin']],
    ['POST', '/reset/{id}',   'ResetController@run',   ['auth', 'role:super_admin', 'csrf']],
];

'@

$P_NavRegex = @'
\['/backgrounds',\s+'Latar Halaman',\s+'image',\s+\['super_admin'\]\],
'@
$P_NavNew = @'
['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/reset',           'Reset Pemilihan',      'alert',      ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")
$P_RoutesRegex = $P_RoutesRegex.TrimEnd("`r","`n")
$P_NavRegex = $P_NavRegex.TrimEnd("`r","`n")
$P_VisOld = $P_VisOld.TrimEnd("`r","`n")
$P_VisNew = $P_VisNew.TrimEnd("`r","`n")
$P_LinkOld = $P_LinkOld.TrimEnd("`r","`n")
$P_LinkNew = $P_LinkNew.TrimEnd("`r","`n")
$P_VerOld = $P_VerOld.TrimEnd("`r","`n")
$P_VerNew = $P_VerNew.TrimEnd("`r","`n")

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 19 | Surat suara (visi, susunan) dan Reset Pemilihan' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\voting\ballot.php','app\Views\layouts\vote.php','app\Views\layouts\main.php','app\Models\User.php','app\Models\Election.php','app\Helpers\Input.php','app\Helpers\Icon.php','public\assets\css\ballot-fit.css','public\assets\js\vote.js','routes\web.php')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 14 dan Fase 17.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file baru dan mengganti vote.js'
    foreach ($d in @('app/Views/reset','app/Services','app/Controllers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'public/assets/css/ballot-vis.css'     $A_BallotVisCss   'gaya visi di kartu dan mode satu kategori'
    Write-Full 'public/assets/js/vote.js'              $A_VoteJs         'susunan proporsional, satu kategori memenuhi layar'
    Write-Full 'app/Services/ResetService.php'         $F_ResetService   'logika reset pemilihan'
    Write-Full 'app/Controllers/ResetController.php'   $F_ResetController 'halaman reset (Super Admin)'
    Write-Full 'app/Views/reset/index.php'             $V_ResetIndex     'tampilan menu Reset Pemilihan'

    Show-Step 3 'Menambal file lama'
    Patch-File 'app/Views/voting/ballot.php' $P_VisOld  $P_VisNew  'visi ditempel setelah nama calon' -Guard 'cand-vis'
    Patch-File 'app/Views/voting/ballot.php' $P_LinkOld $P_LinkNew 'memuat ballot-vis.css' -Guard 'ballot-vis.css'
    Patch-File 'app/Views/layouts/vote.php'  $P_VerOld  $P_VerNew  'vote.js versi 19 (menghindari cache lama)'
    Patch-File 'routes/web.php'              $P_RoutesRegex $P_RoutesNew 'rute /reset' -Regex -Guard 'ResetController@index'
    Patch-File 'app/Views/layouts/main.php'  $P_NavRegex $P_NavNew 'ikon menu Reset Pemilihan' -Regex -Guard "'/reset'"
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa sintaks PHP'
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $o = & $php -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Write-Host ('  [x] ' + $f + ' : ' + ($o -join ' ')) -ForegroundColor Red }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
    }

    Show-Step 5 'Uji cepat lewat Apache'
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        $c = Get-HttpStatus ($baseUrl + '/reset')
        if ($c -eq 302) { Say-Ok '/reset terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ("/reset memberi kode $c tanpa login. Seharusnya 302.") }
        $c = Get-HttpStatus ($baseUrl + '/assets/css/ballot-vis.css')
        if ($c -eq 200) { Say-Ok 'ballot-vis.css dapat dimuat' } else { Say-Warn ("ballot-vis.css memberi kode $c") }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 19 SELESAI. Buka surat suara lalu tekan Ctrl+F5.' -ForegroundColor Green
    Write-Host '  Menu baru: ikon segitiga peringatan "Reset Pemilihan" (Super Admin).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
