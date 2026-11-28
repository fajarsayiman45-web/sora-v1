<#
.SYNOPSIS
    NESTA E-VOTING - Fase 22: Tombol "Ulangi" pembukaan hasil + perhitungan dramatis per kategori

.DESCRIPTION
    1. Tombol "Ulangi" (pemutaran ulang) pembukaan hasil untuk Kepala Sekolah.
       Memutar lagi: PIN > scan tangan > countdown > perhitungan. TIDAK mengubah data suara apa pun.
       Berguna untuk latihan / koreksi tampilan sebelum aplikasi dipakai sungguhan.
    2. Layar perhitungan baru: setiap kategori dihitung SENDIRI-SENDIRI (2 kategori = 2 kali perhitungan).
       Judul babak, surat suara dihitung satu per satu, bar naik, pemimpin berganti-ganti, detak jantung
       di akhir, drumroll, kilatan layar, pengumuman pemenang, konfeti, ringkasan akhir.

    TIDAK ADA perubahan database. File lama dicadangkan ke storage\cache\backup-fase22-...
    Aman dijalankan berulang kali.
    Syarat: Fase 07 sudah dijalankan (Fase 09 boleh sudah/belum).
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-2])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase22-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
#  CeremonyController (diganti utuh: ditambah method replay + mode ulang)
# =====================================================================
$F_CeremonyController = @'
<?php
// NESTA-FASE22
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\CeremonyService;
use App\Services\MonitorService;

/** Pembukaan hasil. Semua rute di sini hanya untuk peran kepala_sekolah (diatur di routes/web.php). */
final class CeremonyController
{
    public function index(): void
    {
        $row = User::findById((int) auth_user()['id']);
        View::render('ceremony/index', [
            'title'     => 'Pembukaan Hasil',
            'elections' => CeremonyService::listForCeremony(),
            'hasPin'    => $row && $row['pin_hash'] !== null,
        ], 'main');
    }

    public function stage(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        if ($e['status'] === 'published') {
            redirect('/results/' . $eid);
        }
        if ($e['status'] !== 'closed') {
            flash('error', 'Hasil baru dapat dibuka setelah pemilihan ditutup oleh panitia.');
            redirect('/ceremony');
        }
        $row = User::findById((int) auth_user()['id']);
        if (!$row || $row['pin_hash'] === null) {
            flash('error', 'Buat PIN rahasia Anda terlebih dahulu.');
            redirect('/pin');
        }
        View::render('ceremony/stage', [
            'title'    => 'Pembukaan Hasil',
            'e'        => $e,
            'settings' => Election::settings($eid),
        ], 'stage');
    }

    /** Fase 22: putar ulang pembukaan hasil. Tidak mengubah data suara maupun status pemilihan. */
    public function replay(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        if ($e['status'] !== 'published') {
            flash('error', 'Pemutaran ulang hanya untuk pemilihan yang hasilnya sudah dibuka.');
            redirect('/ceremony');
        }
        $row = User::findById((int) auth_user()['id']);
        if (!$row || $row['pin_hash'] === null) {
            flash('error', 'Buat PIN rahasia Anda terlebih dahulu.');
            redirect('/pin');
        }
        View::render('ceremony/stage', [
            'title'    => 'Pemutaran Ulang Hasil',
            'e'        => $e,
            'settings' => Election::settings($eid),
            'replay'   => true,
        ], 'stage');
    }

    /** Langkah 1: periksa PIN. Mengembalikan JSON. Juga dipakai untuk pemutaran ulang. */
    public function authorize(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];
        $replay = $e['status'] === 'published';

        if ($e['status'] !== 'closed' && !$replay) {
            $this->json(['ok' => false, 'message' => 'Pemilihan belum ditutup.'], 409);
        }
        $row = User::findById($uid);
        if (!$row || $row['pin_hash'] === null) {
            $this->json(['ok' => false, 'message' => 'PIN rahasia belum dibuat.'], 409);
        }
        if (CeremonyService::isLocked($uid)) {
            AuditService::log('result_locked', 'election', (string) $eid, 'Percobaan PIN ditolak: terkunci sementara');
            $this->json(['ok' => false, 'message' => 'Terlalu banyak PIN salah. Coba lagi dalam ' . CeremonyService::lockMinutes() . ' menit.'], 429);
        }

        $pin = (string) ($_POST['pin'] ?? '');
        if (!preg_match('/^\d{6}$/', $pin)) {
            $this->json(['ok' => false, 'message' => 'PIN harus 6 angka.'], 422);
        }
        if (!password_verify($pin, (string) $row['pin_hash'])) {
            CeremonyService::recordFailure($uid);
            CeremonyService::logOpening($eid, $uid, 'failed', $replay ? 'PIN salah (pemutaran ulang)' : 'PIN salah');
            AuditService::log('result_pin_failed', 'election', (string) $eid, 'PIN pembukaan hasil salah di ' . $e['election_code']);
            $left = CeremonyService::attemptsLeft($uid);
            $msg = $left > 0
                ? 'PIN salah. Sisa percobaan: ' . $left . '.'
                : 'PIN salah. Terkunci ' . CeremonyService::lockMinutes() . ' menit.';
            $this->json(['ok' => false, 'message' => $msg], 401);
        }

        if (!$replay) {
            $ov = MonitorService::overview($eid);
            if (!$ov['consistent']) {
                CeremonyService::logOpening($eid, $uid, 'failed', 'Jumlah suara tidak cocok dengan jumlah pemilih');
                AuditService::log('result_blocked', 'election', (string) $eid, 'Pembukaan hasil diblokir: jumlah suara tidak konsisten');
                $this->json(['ok' => false, 'message' => 'Jumlah suara tidak cocok dengan jumlah pemilih. Hasil tidak dapat dibuka. Hubungi panitia.'], 409);
            }
        }

        CeremonyService::clearFailures($uid);
        CeremonyService::arm($eid, $uid);
        AuditService::log(
            $replay ? 'result_replay_authorized' : 'result_authorized',
            'election',
            (string) $eid,
            ($replay ? 'PIN benar, pemutaran ulang hasil ' : 'PIN benar, otorisasi pembukaan hasil ') . $e['election_code']
        );
        $this->json(['ok' => true, 'countdown' => (int) Election::settings($eid)['countdown_seconds']]);
    }

    /** Langkah 2: setelah countdown, buka hasil (atau, pada pemutaran ulang, langsung ke layar perhitungan). */
    public function open(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];

        if (!CeremonyService::isArmed($eid, $uid)) {
            $this->json(['ok' => false, 'message' => 'Otorisasi sudah berakhir. Ulangi dari awal.'], 403);
        }

        if ($e['status'] === 'published') {
            CeremonyService::disarm();
            AuditService::log('result_replayed', 'election', (string) $eid, 'Hasil diputar ulang: ' . $e['election_code']);
            $this->json(['ok' => true, 'url' => url('/results/' . $eid) . '?c=1']);
        }

        $err = CeremonyService::publish($eid, $uid);
        if ($err !== null) {
            AuditService::log('result_open_failed', 'election', (string) $eid, 'Pembukaan hasil gagal: ' . $err);
            $this->json(['ok' => false, 'message' => $err], 409);
        }
        AuditService::log('result_opened', 'election', (string) $eid, 'Hasil resmi dibuka: ' . $e['election_code']);
        $this->json(['ok' => true, 'url' => url('/results/' . $eid) . '?c=1']);
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private function json(array $data, int $code = 200): never
    {
        session_write_close();
        http_response_code($code);
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        echo json_encode($data, JSON_UNESCAPED_UNICODE);
        exit;
    }
}
'@

# =====================================================================
#  ResultController (diganti utuh: mode animasi memakai layar perhitungan baru)
# =====================================================================
$F_ResultController = @'
<?php
// NESTA-FASE22
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\ResultService;

/**
 * Halaman hasil. Perolehan suara HANYA dihitung dan dikirim jika status pemilihan = published.
 * Publik boleh melihat bila pengaturan "hasil publik" aktif; pengguna panel yang login selalu boleh.
 * Fase 22: dengan ?c=1 (dan animasi pemenang aktif) tampil layar perhitungan dramatis per kategori.
 */
final class ResultController
{
    public function show(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Hasil tidak ditemukan.');
        }
        $eid       = (int) $e['id'];
        $user      = auth_user();
        $published = $e['status'] === 'published';
        $settings  = Election::settings($eid);

        if (!$published && $user === null) {
            abort(404, 'Hasil belum tersedia.');
        }
        if ($published && $user === null && (int) $settings['result_public'] !== 1) {
            abort(403, 'Hasil pemilihan ini tidak dipublikasikan untuk umum.');
        }

        $backUrl = '';
        if ($user !== null) {
            $backUrl = ($user['role'] ?? '') === 'kepala_sekolah' ? '/ceremony' : '/elections/' . $eid;
        }

        $data = [
            'title'    => 'Hasil Pemilihan',
            'e'        => $e,
            'locked'   => !$published,
            'backUrl'  => $backUrl,
            'settings' => $settings,
            'animate'  => false,
            't'        => ['categories' => [], 'voted' => 0, 'active' => 0, 'pct' => 0.0],
            'opened'   => null,
        ];
        if ($published) {
            $data['t']       = ResultService::tally($eid);
            $data['opened']  = ResultService::openedAt($eid);
            $data['animate'] = (($_GET['c'] ?? '') === '1') && (int) $settings['show_winner_anim'] === 1;
        }

        if ($published && $data['animate']) {
            $data['reveal']   = self::revealData($e, $data['t']);
            $data['finalUrl'] = url('/results/' . $eid);
            View::render('results/reveal', $data, 'stage');
            return;
        }

        View::render('results/show', $data, $user !== null ? 'main' : 'vote');
    }

    /** Data untuk layar perhitungan (dikirim ke JavaScript). Berisi perolehan suara: hanya dipanggil setelah published. */
    private static function revealData(array $e, array $t): array
    {
        $cats = [];
        foreach ($t['categories'] as $c) {
            $opts = [];
            foreach ($c['options'] as $o) {
                $photos = [];
                $names  = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    $m = $o['members'][$pos] ?? null;
                    if (!$m) {
                        continue;
                    }
                    $names[] = (string) $m['full_name'];
                    if (!empty($m['photo'])) {
                        $photos[] = url('/media/' . $m['photo']);
                    }
                }
                $opts[] = [
                    'id'     => (int) $o['id'],
                    'number' => (int) $o['number'],
                    'name'   => (string) $o['name'],
                    'votes'  => (int) $o['votes'],
                    'pct'    => (float) $o['pct'],
                    'winner' => (bool) $o['winner'],
                    'photos' => $photos,
                ];
            }
            usort($opts, static fn($a, $b) => $a['number'] <=> $b['number']);
            $cats[] = [
                'id'      => (int) $c['id'],
                'name'    => (string) $c['name'],
                'total'   => (int) $c['total'],
                'tie'     => (bool) $c['tie'],
                'winners' => array_values($c['winner_names']),
                'options' => $opts,
            ];
        }
        return ['election' => (string) $e['election_name'], 'cats' => $cats];
    }
}
'@

# =====================================================================
#  Tampilan layar perhitungan
# =====================================================================
$V_Reveal = @'
<?php // NESTA-FASE22
$eid = (int) $e['id'];
$n   = count($reveal['cats']);
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal.css')) ?>?v=22">

<div id="reveal" class="rv"
     data-json="<?= e((string) json_encode($reveal, JSON_UNESCAPED_UNICODE)) ?>"
     data-final="<?= e($finalUrl) ?>"
     data-effects="<?= (int) $settings['enable_effects'] ?>"
     data-sound="<?= (int) $settings['enable_scan_sound'] ?>"
     data-music="<?= (int) $settings['enable_music'] ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>">
  <div class="rv-bg"></div>
  <div class="rv-flash" id="rv-flash"></div>
  <div class="rv-confetti" id="rv-confetti" aria-hidden="true"></div>

  <header class="rv-top">
    <div class="rv-brand">NESTA E-VOTING</div>
    <div class="rv-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="rv-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e($finalUrl) ?>">Lewati animasi</a>
    </div>
  </header>

  <main class="rv-main">

    <section class="rv-panel" data-step="intro">
      <div class="rv-kicker">HASIL RESMI</div>
      <h1 class="rv-election"><?= e($e['election_name']) ?></h1>
      <p class="rv-sub">
        <?= $n > 1
            ? 'Terdapat ' . $n . ' kategori. Setiap kategori dihitung satu per satu.'
            : 'Perhitungan suara akan dimulai.' ?>
      </p>
      <button type="button" id="rv-start" class="btn btn-nesta btn-lg rv-btn">
        <?= $n > 1 ? 'Mulai Perhitungan 1' : 'Mulai Perhitungan' ?>
      </button>
    </section>

    <section class="rv-panel" data-step="title" hidden>
      <div class="rv-round" id="rv-round"></div>
      <h2 class="rv-bigtitle" id="rv-title"></h2>
      <p class="rv-sub" id="rv-title-sub"></p>
    </section>

    <section class="rv-panel rv-wide" data-step="count" hidden>
      <div class="rv-count-head">
        <div>
          <div class="rv-round rv-round-s" id="rv-round2"></div>
          <h2 class="rv-cat" id="rv-cat"></h2>
        </div>
        <div class="rv-total">Surat suara dihitung <b id="rv-counted">0</b> / <span id="rv-all">0</span></div>
      </div>
      <div class="rv-prog"><span id="rv-prog"></span></div>
      <div class="rv-cands" id="rv-cands"></div>
    </section>

    <section class="rv-panel" data-step="drum" hidden>
      <div class="rv-round" id="rv-drum-cat"></div>
      <h2 class="rv-bigtitle rv-pulse">Dan pemenangnya adalah</h2>
      <div class="rv-dots"><span></span><span></span><span></span></div>
    </section>

    <section class="rv-panel" data-step="winner" hidden>
      <div class="rv-win" id="rv-win"></div>
      <button type="button" id="rv-next" class="btn btn-nesta btn-lg rv-btn">Lanjut</button>
    </section>

    <section class="rv-panel" data-step="final" hidden>
      <div class="rv-kicker">PERHITUNGAN SELESAI</div>
      <h2 class="rv-bigtitle">Ringkasan Pemenang</h2>
      <div class="rv-summary" id="rv-summary"></div>
      <div class="rv-final-btns">
        <a class="btn btn-nesta btn-lg rv-btn" href="<?= e($finalUrl) ?>">Lihat Rincian dan Grafik</a>
        <button type="button" id="rv-again" class="btn btn-outline-light btn-lg rv-btn">Putar Ulang Animasi</button>
      </div>
    </section>

  </main>
</div>
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=22"></script>
'@

# =====================================================================
#  CSS
# =====================================================================
$A_RevealCss = @'
/* NESTA-FASE22 - layar perhitungan dramatis. Tanpa style="" di HTML karena diblokir CSP.
   Lebar bar, posisi konfeti, dll diatur lewat JavaScript (CSSOM, diizinkan CSP). */
[hidden] { display: none !important; }
:root { --gold: #f2d28b; --gold2: #c99a3c; }

.rv { position: relative; height: 100vh; height: 100dvh; display: flex; flex-direction: column; overflow: hidden; color: #eef2fa; }
.rv-bg {
  position: absolute; inset: 0;
  background: radial-gradient(circle at 50% 30%, rgba(37, 99, 235, .38), transparent 55%),
              radial-gradient(circle at 85% 95%, rgba(201, 154, 60, .25), transparent 45%), #050816;
  transition: background-color .4s ease;
}
.rv.hot .rv-bg { animation: hot .62s ease-in-out infinite; }
@keyframes hot {
  0%, 100% { box-shadow: inset 0 0 90px 10px rgba(220, 38, 38, 0); }
  50%      { box-shadow: inset 0 0 160px 30px rgba(220, 38, 38, .5); }
}
.rv-flash { position: fixed; inset: 0; z-index: 60; background: #fff; opacity: 0; pointer-events: none; transition: opacity .7s ease; }
.rv-flash.on { opacity: .9; transition: none; }

.rv-top { position: relative; z-index: 3; display: flex; justify-content: space-between; align-items: center; padding: 12px 18px; }
.rv-brand { font-weight: 800; letter-spacing: .14em; color: #fff; }
.rv-tools { display: flex; gap: 8px; }

.rv-main { position: relative; z-index: 2; flex: 1 1 0; min-height: 0; display: flex; align-items: center; justify-content: center; padding: 6px 18px 40px; }
.rv-panel {
  width: 100%; max-width: 720px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 14px;
  animation: rvin .6s ease both;
}
.rv-panel.rv-wide { max-width: 1240px; height: 100%; justify-content: flex-start; }
@keyframes rvin { from { opacity: 0; transform: scale(.92) translateY(14px); } to { opacity: 1; transform: none; } }

.rv-kicker { letter-spacing: .5em; font-size: .85rem; color: var(--gold); }
.rv-election { margin: 0; font-family: Georgia, 'Times New Roman', serif; font-weight: 700; font-size: clamp(1.6rem, 4.6vw, 3.2rem); color: #fff; }
.rv-sub { margin: 0; color: #cbd5e1; font-size: 1.05rem; }
.rv-btn { min-width: 260px; font-weight: 800; letter-spacing: .04em; }

.rv-round { letter-spacing: .38em; font-size: clamp(.8rem, 1.8vw, 1.1rem); color: var(--gold); text-transform: uppercase; }
.rv-round-s { font-size: .75rem; }
.rv-bigtitle {
  margin: 0; font-family: Georgia, 'Times New Roman', serif; font-weight: 800; line-height: 1.1; color: #fff;
  font-size: clamp(2rem, 7vw, 5rem); text-shadow: 0 0 40px rgba(242, 210, 139, .55);
  animation: zoom 1s cubic-bezier(.2, .9, .3, 1.2) both;
}
@keyframes zoom { from { opacity: 0; transform: scale(.4); letter-spacing: .3em; } to { opacity: 1; transform: none; } }
.rv-pulse { animation: zoom 1s ease both, beat 1.1s ease-in-out 1s infinite; }
@keyframes beat { 0%, 100% { transform: scale(1); } 50% { transform: scale(1.06); } }
.rv-dots { display: flex; gap: 14px; margin-top: 8px; }
.rv-dots span { width: 18px; height: 18px; border-radius: 50%; background: var(--gold); animation: blink 1s ease-in-out infinite; }
.rv-dots span:nth-child(2) { animation-delay: .25s; } .rv-dots span:nth-child(3) { animation-delay: .5s; }
@keyframes blink { 0%, 100% { opacity: .15; transform: scale(.7); } 50% { opacity: 1; transform: scale(1.2); } }

/* ---------- Perhitungan ---------- */
.rv-count-head { width: 100%; display: flex; justify-content: space-between; align-items: flex-end; gap: 12px; flex-wrap: wrap; text-align: left; }
.rv-cat { margin: 0; font-family: Georgia, serif; font-weight: 800; color: #fff; font-size: clamp(1.4rem, 3.6vw, 2.6rem); }
.rv-total { font-size: clamp(1rem, 2.4vw, 1.6rem); color: #e2e8f0; }
.rv-total b { color: var(--gold); font-size: 1.3em; font-variant-numeric: tabular-nums; }
.rv-prog { width: 100%; height: 8px; border-radius: 99px; background: rgba(255, 255, 255, .12); overflow: hidden; }
.rv-prog span { display: block; height: 100%; width: 0; background: linear-gradient(90deg, var(--gold), #34d399); }

.rv-cands {
  width: 100%; flex: 1 1 0; min-height: 0; overflow: auto; padding: 4px; display: grid; gap: 14px; align-content: center;
  grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
}
.rv-c {
  position: relative; display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 18px 12px 14px;
  border-radius: 20px; background: rgba(8, 12, 28, .88); border: 2px solid rgba(255, 255, 255, .16);
  transition: border-color .25s ease, box-shadow .25s ease, transform .25s ease;
}
.rv-c.lead { border-color: var(--gold); box-shadow: 0 0 0 3px rgba(242, 210, 139, .3), 0 0 36px rgba(242, 210, 139, .35); transform: translateY(-4px); }
.rv-c-no {
  position: absolute; top: -12px; left: -8px; width: 40px; height: 40px; display: grid; place-items: center; border-radius: 12px;
  font-size: 1.3rem; font-weight: 800; color: #fff; border: 2px solid rgba(255, 255, 255, .45);
  background: linear-gradient(135deg, #2563eb, #7c3aed);
}
.rv-c-phs { display: flex; justify-content: center; }
.rv-c-ph { width: 96px; height: 120px; object-fit: cover; object-position: center 20%; border-radius: 14px; border: 2px solid rgba(255, 255, 255, .25); }
.rv-c-phs .rv-c-ph + .rv-c-ph { margin-left: -16px; }
.rv-c-ph-empty { display: grid; place-items: center; font-family: Georgia, serif; font-size: 2.4rem; font-weight: 700; color: #fff; background: linear-gradient(135deg, #1e3a8a, #6d28d9); }
.rv-c-name { font-family: Georgia, serif; font-weight: 700; font-size: 1.05rem; color: #fff; overflow-wrap: anywhere; }
.rv-c-v { font-size: clamp(2.4rem, 6vw, 4rem); font-weight: 900; line-height: 1; color: #fff; font-variant-numeric: tabular-nums; }
.rv-c.lead .rv-c-v { color: var(--gold); }
.rv-bar { width: 100%; height: 12px; border-radius: 99px; background: rgba(255, 255, 255, .12); overflow: hidden; }
.rv-bar span { display: block; height: 100%; width: 0; border-radius: 99px; background: linear-gradient(90deg, var(--gold), #34d399); }
.rv-c-pct { font-size: .9rem; color: #cbd5e1; font-variant-numeric: tabular-nums; }

/* ---------- Pemenang ---------- */
.rv-win { display: flex; flex-direction: column; align-items: center; gap: 10px; animation: zoom 1s cubic-bezier(.2, .9, .3, 1.2) both; }
.rv-win-cat { letter-spacing: .3em; font-size: .9rem; text-transform: uppercase; color: #cbd5e1; }
.rv-win-label { letter-spacing: .55em; font-size: clamp(1rem, 2.4vw, 1.5rem); font-weight: 800; color: var(--gold); }
.rv-win-label.tie { color: #fde68a; }
.rv-win-phs { display: flex; justify-content: center; }
.rv-win-ph {
  width: clamp(130px, 22vw, 210px); height: clamp(165px, 28vw, 265px); object-fit: cover; object-position: center 20%;
  border-radius: 22px; border: 4px solid var(--gold); box-shadow: 0 0 50px rgba(242, 210, 139, .6);
}
.rv-win-phs .rv-win-ph + .rv-win-ph { margin-left: -24px; }
.rv-win-name { font-family: Georgia, serif; font-weight: 800; line-height: 1.1; color: #fff; font-size: clamp(1.8rem, 5.6vw, 3.8rem); text-shadow: 0 0 36px rgba(242, 210, 139, .6); overflow-wrap: anywhere; }
.rv-win-votes { font-size: clamp(1.1rem, 2.6vw, 1.8rem); color: #e2e8f0; }
.rv-win-votes b { color: var(--gold); }
.rv-mini { margin-top: 6px; width: 100%; max-width: 560px; }
.rv-mini-row { display: flex; justify-content: space-between; gap: 10px; padding: 5px 2px; border-top: 1px solid rgba(255, 255, 255, .14); font-size: .95rem; text-align: left; }
.rv-mini-row.w { color: var(--gold); font-weight: 700; }

/* ---------- Ringkasan akhir ---------- */
.rv-summary { width: 100%; display: flex; flex-direction: column; gap: 10px; }
.rv-sum-row { display: flex; justify-content: space-between; align-items: center; gap: 12px; padding: 12px 16px; border-radius: 16px; background: rgba(8, 12, 28, .88); border: 1px solid rgba(242, 210, 139, .4); text-align: left; }
.rv-sum-cat { font-size: .78rem; letter-spacing: .2em; text-transform: uppercase; color: #cbd5e1; }
.rv-sum-name { font-family: Georgia, serif; font-weight: 800; font-size: 1.3rem; color: #fff; }
.rv-sum-v { font-weight: 800; color: var(--gold); white-space: nowrap; }
.rv-final-btns { display: flex; flex-wrap: wrap; gap: 12px; justify-content: center; margin-top: 6px; }

/* ---------- Konfeti ---------- */
.rv-confetti { position: fixed; inset: 0; z-index: 50; pointer-events: none; overflow: hidden; }
.rv-piece { position: absolute; top: -16px; width: 10px; height: 16px; opacity: .92; animation: rvfall linear forwards; }
@keyframes rvfall { to { transform: translateY(112vh) rotate(720deg); } }

@media (max-width: 575.98px) {
  .rv-cands { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }
  .rv-c { padding: 14px 8px 10px; }
  .rv-c-ph { width: 70px; height: 88px; }
  .rv-btn { min-width: 200px; }
}
@media (prefers-reduced-motion: reduce) {
  .rv *, .rv *::before, .rv *::after { animation: none !important; }
}
'@

# =====================================================================
#  JavaScript
# =====================================================================
$A_RevealJs = @'
// NESTA-FASE22 - layar perhitungan dramatis, satu kategori per babak
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('reveal');
  if (!root) { return; }
  var d = root.dataset;
  var data = null;
  try { data = JSON.parse(d.json || 'null'); } catch (e) { data = null; }
  if (!data || !data.cats || !data.cats.length) { window.location.href = d.final; return; }

  var effects = d.effects === '1', sound = d.sound === '1', music = d.music === '1';
  var cats = data.cats, N = cats.length, idx = 0, bgm = null;

  var panels = {};
  root.querySelectorAll('[data-step]').forEach(function (p) { panels[p.getAttribute('data-step')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }
  function byId(id) { return document.getElementById(id); }
  function el(tag, cls, text) {
    var x = document.createElement(tag);
    if (cls) { x.className = cls; }
    if (text !== undefined) { x.textContent = text; }
    return x;
  }
  function wait(ms, fn) { return window.setTimeout(fn, ms); }

  // ---------------- Suara (WebAudio, tanpa berkas) ----------------
  var ctx = null;
  function audio() {
    if (!ctx) {
      var C = window.AudioContext || window.webkitAudioContext;
      if (C) { try { ctx = new C(); } catch (e) { ctx = null; } }
    }
    return ctx;
  }
  function tone(freq, dur, vol, type, delay) {
    if (!sound) { return; }
    var c = audio();
    if (!c) { return; }
    try {
      var t = c.currentTime + (delay || 0);
      var o = c.createOscillator(), g = c.createGain();
      o.type = type || 'sine';
      o.frequency.setValueAtTime(freq, t);
      g.gain.setValueAtTime(vol || 0.08, t);
      g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      o.connect(g); g.connect(c.destination);
      o.start(t); o.stop(t + dur + 0.02);
    } catch (e) { /* abaikan */ }
  }
  function thump(vol, delay) {
    var v = vol || 0.35;
    tone(70, 0.22, v, 'sine', delay);
    tone(45, 0.3, v * 0.8, 'sine', delay);
  }
  function drumroll(ms) {
    var n = Math.floor(ms / 65);
    for (var i = 0; i < n; i++) { thump(0.07 + 0.3 * (i / n), i * 0.065); }
  }
  function fanfare() {
    [523, 659, 784, 1047].forEach(function (f, i) { tone(f, 0.55, 0.12, 'triangle', i * 0.17); });
    tone(1047, 1.4, 0.1, 'triangle', 0.7);
    tone(784, 1.4, 0.08, 'triangle', 0.7);
    tone(523, 1.4, 0.08, 'triangle', 0.7);
  }
  function startMusic() {
    if (!music) { return; }
    try {
      bgm = new Audio(d.musicSrc);
      bgm.loop = true;
      bgm.volume = 0.35;
      var p = bgm.play();
      if (p && p.catch) { p.catch(function () {}); }
    } catch (e) { /* berkas musik opsional */ }
  }

  // ---------------- Efek visual ----------------
  function flash() {
    var f = byId('rv-flash');
    if (!f || !effects) { return; }
    f.classList.add('on');
    wait(70, function () { f.classList.remove('on'); });
  }
  function confetti(n) {
    if (!effects) { return; }
    var layer = byId('rv-confetti');
    if (!layer) { return; }
    var pal = ['#f2d28b', '#34d399', '#38bdf8', '#a78bfa', '#f472b6', '#facc15'];
    for (var i = 0; i < n; i++) {
      var c = el('div', 'rv-piece');
      c.style.left = (Math.random() * 100) + '%';
      c.style.backgroundColor = pal[i % pal.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's';
      c.style.animationDelay = (Math.random() * 1.3) + 's';
      layer.appendChild(c);
    }
    wait(9500, function () { layer.textContent = ''; });
  }

  // ---------------- Babak: judul ----------------
  function startCat() {
    var cat = cats[idx];
    root.classList.remove('hot');
    byId('rv-round').textContent = N > 1 ? 'PERHITUNGAN ' + (idx + 1) + ' DARI ' + N : 'PERHITUNGAN SUARA';
    byId('rv-title').textContent = cat.name;
    byId('rv-title-sub').textContent = cat.total + ' suara sah akan dihitung';
    show('title');
    thump(0.4); thump(0.4, 0.5);
    tone(220, 1.2, 0.07, 'sawtooth', 0); tone(330, 1.2, 0.05, 'sawtooth', 0.5);
    wait(3200, function () { runCount(cat); });
  }

  // ---------------- Babak: menghitung surat suara satu per satu ----------------
  function runCount(cat) {
    show('count');
    byId('rv-round2').textContent = N > 1 ? 'PERHITUNGAN ' + (idx + 1) + ' DARI ' + N : 'PERHITUNGAN SUARA';
    byId('rv-cat').textContent = cat.name;

    var box = byId('rv-cands');
    box.textContent = '';
    var rows = [];
    cat.options.forEach(function (o) {
      var card = el('div', 'rv-c');
      card.appendChild(el('span', 'rv-c-no', String(o.number)));
      var phs = el('div', 'rv-c-phs');
      var ph = o.photos || [];
      ph.slice(0, 2).forEach(function (u) {
        var im = el('img', 'rv-c-ph');
        im.alt = '';
        im.addEventListener('error', function () { im.hidden = true; });
        im.src = u;
        phs.appendChild(im);
      });
      if (!ph.length) { phs.appendChild(el('div', 'rv-c-ph rv-c-ph-empty', (o.name || '?').charAt(0).toUpperCase())); }
      card.appendChild(phs);
      card.appendChild(el('div', 'rv-c-name', o.name));
      var votes = el('div', 'rv-c-v', '0');
      card.appendChild(votes);
      var bar = el('div', 'rv-bar'), fill = el('span');
      bar.appendChild(fill);
      card.appendChild(bar);
      var pct = el('div', 'rv-c-pct', '0%');
      card.appendChild(pct);
      box.appendChild(card);
      rows.push({ card: card, votes: votes, fill: fill, pct: pct, o: o });
    });

    // Surat suara dihitung dalam urutan acak (urutan asli tidak disimpan demi kerahasiaan);
    // jumlah akhirnya PERSIS sama dengan hasil resmi.
    var ballots = [];
    cat.options.forEach(function (o, i) { for (var k = 0; k < o.votes; k++) { ballots.push(i); } });
    for (var i = ballots.length - 1; i > 0; i--) {
      var j = Math.floor(Math.random() * (i + 1)), t = ballots[i];
      ballots[i] = ballots[j]; ballots[j] = t;
    }
    var T = ballots.length;
    var counts = rows.map(function () { return 0; });
    var shown = 0;
    byId('rv-all').textContent = String(T);
    byId('rv-counted').textContent = '0';
    byId('rv-prog').style.width = '0%';
    if (T === 0) { wait(1500, function () { announce(cat); }); return; }

    var dur = Math.max(9000, Math.min(24000, T * 90));
    var t0 = null, lastTick = 0, lastBeat = 0;
    function curve(p) { return p < 0.7 ? (p / 0.7) * 0.85 : 0.85 + ((p - 0.7) / 0.3) * 0.15; }   // 15% terakhir diperlambat

    function paint() {
      var max = 0;
      counts.forEach(function (c) { if (c > max) { max = c; } });
      var leaders = counts.filter(function (c) { return c === max; }).length;
      rows.forEach(function (r, k) {
        var p = counts[k] / T * 100;
        r.votes.textContent = String(counts[k]);
        r.fill.style.width = p + '%';
        r.pct.textContent = (Math.round(p * 10) / 10) + '%';
        r.card.classList.toggle('lead', max > 0 && counts[k] === max && leaders === 1);
      });
      byId('rv-counted').textContent = String(shown);
      byId('rv-prog').style.width = (shown / T * 100) + '%';
    }

    function frame(ts) {
      if (t0 === null) { t0 = ts; }
      var p = Math.min(1, (ts - t0) / dur);
      var target = p >= 1 ? T : Math.floor(curve(p) * T);
      while (shown < target) { counts[ballots[shown]]++; shown++; }
      paint();
      if (p < 1 && ts - lastTick > 85) { tone(260 + p * 700, 0.05, 0.025, 'triangle'); lastTick = ts; }
      if (p > 0.85 && p < 1 && ts - lastBeat > 620) { thump(0.3); lastBeat = ts; root.classList.add('hot'); }
      if (p < 1) { window.requestAnimationFrame(frame); }
      else {
        root.classList.remove('hot');
        rows.forEach(function (r) { r.pct.textContent = r.o.pct + '%'; });
        wait(1000, function () { announce(cat); });
      }
    }
    window.requestAnimationFrame(frame);
  }

  // ---------------- Babak: drumroll ----------------
  function announce(cat) {
    byId('rv-drum-cat').textContent = cat.name;
    show('drum');
    drumroll(3400);
    wait(3500, function () { showWinner(cat); });
  }

  // ---------------- Babak: pemenang ----------------
  function showWinner(cat) {
    var box = byId('rv-win');
    box.textContent = '';
    box.appendChild(el('div', 'rv-win-cat', cat.name));

    if (cat.total === 0) {
      box.appendChild(el('div', 'rv-win-label', 'TIDAK ADA SUARA'));
      box.appendChild(el('div', 'rv-win-name', 'Belum ada suara masuk'));
    } else if (cat.tie) {
      box.appendChild(el('div', 'rv-win-label tie', 'SERI'));
      box.appendChild(el('div', 'rv-win-name', cat.winners.join(' / ')));
      box.appendChild(el('div', 'rv-win-votes', 'Perolehan suara sama'));
    } else {
      var w = cat.options.filter(function (o) { return o.winner; })[0];
      box.appendChild(el('div', 'rv-win-label', 'PEMENANG'));
      if (w && w.photos && w.photos.length) {
        var phs = el('div', 'rv-win-phs');
        w.photos.slice(0, 2).forEach(function (u) {
          var im = el('img', 'rv-win-ph');
          im.alt = '';
          im.addEventListener('error', function () { im.hidden = true; });
          im.src = u;
          phs.appendChild(im);
        });
        box.appendChild(phs);
      }
      box.appendChild(el('div', 'rv-win-name', w ? ('No. ' + w.number + '  ' + w.name) : cat.winners[0]));
      if (w) {
        var v = el('div', 'rv-win-votes');
        var b = el('b', null, w.votes + ' suara');
        v.appendChild(b);
        v.appendChild(document.createTextNode(' (' + w.pct + '%)'));
        box.appendChild(v);
      }
    }

    var mini = el('div', 'rv-mini');
    cat.options.slice().sort(function (a, b) { return b.votes - a.votes; }).forEach(function (o) {
      var row = el('div', 'rv-mini-row' + (o.winner && cat.total > 0 ? ' w' : ''));
      row.appendChild(el('span', null, 'No. ' + o.number + '  ' + o.name));
      row.appendChild(el('span', null, o.votes + ' suara (' + o.pct + '%)'));
      mini.appendChild(row);
    });
    box.appendChild(mini);

    var next = byId('rv-next');
    next.textContent = (idx < N - 1) ? 'Lanjut ke Perhitungan ' + (idx + 2) : 'Lihat Ringkasan Akhir';
    show('winner');
    flash();
    fanfare();
    confetti(cat.total > 0 && !cat.tie ? 150 : 40);
    wait(900, function () { try { next.focus(); } catch (e) { /* abaikan */ } });
  }

  byId('rv-next').addEventListener('click', function () {
    idx++;
    if (idx < N) { startCat(); } else { showFinal(); }
  });

  // ---------------- Ringkasan akhir ----------------
  function showFinal() {
    var box = byId('rv-summary');
    box.textContent = '';
    cats.forEach(function (c) {
      var row = el('div', 'rv-sum-row');
      var left = el('div');
      left.appendChild(el('div', 'rv-sum-cat', c.name));
      var nm = c.total === 0 ? 'Belum ada suara' : (c.tie ? 'SERI: ' + c.winners.join(' / ') : c.winners[0]);
      left.appendChild(el('div', 'rv-sum-name', nm));
      row.appendChild(left);
      var top = c.options.filter(function (o) { return o.winner; })[0];
      row.appendChild(el('div', 'rv-sum-v', (top && c.total > 0) ? top.votes + ' suara' : ''));
      box.appendChild(row);
    });
    show('final');
    flash();
    fanfare();
    confetti(200);
  }

  byId('rv-again').addEventListener('click', function () { window.location.reload(); });

  // ---------------- Mulai dan layar penuh ----------------
  byId('rv-start').addEventListener('click', function () {
    audio();
    startMusic();
    startCat();
  });

  var fs = byId('rv-full');
  function toggleFull() {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  }
  if (fs) { fs.addEventListener('click', toggleFull); }
  document.addEventListener('fullscreenchange', function () {
    if (fs) { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; }
  });
  window.addEventListener('pagehide', function () { if (bgm) { bgm.pause(); } });

  show('intro');
});
'@

# =====================================================================
#  Tambalan
# =====================================================================
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 22: putar ulang pembukaan hasil (HANYA Kepala Sekolah) ----
    ['GET',  '/ceremony/{id}/replay',  'CeremonyController@replay', ['auth', 'role:kepala_sekolah']],
];

'@

$P_ShowOld = @'
<?php if ($backUrl !== ''): ?>
  <div class="mb-3"><a class="small" href="<?= e(url($backUrl)) ?>">&larr; Kembali</a></div>
<?php endif; ?>
'@
$P_ShowNew = @'
<?php if ($backUrl !== ''): ?>
  <div class="mb-3 d-flex flex-wrap gap-3 align-items-center">
    <a class="small" href="<?= e(url($backUrl)) ?>">&larr; Kembali</a>
    <?php if (!$locked && (auth_user()['role'] ?? '') === 'kepala_sekolah'): ?>
      <a class="btn btn-sm btn-outline-warning" href="<?= e(url('/ceremony/' . $id . '/replay')) ?>">Ulangi Pembukaan Hasil</a>
    <?php elseif (!$locked): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>?c=1">Putar Animasi Perhitungan</a>
    <?php endif; ?>
  </div>
<?php endif; ?>
'@

$P_IdxOld = @'
<a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . (int) $r['id'])) ?>">Lihat Hasil</a>
'@
$P_IdxNew = @'
<a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . (int) $r['id'])) ?>">Lihat Hasil</a>
              <a class="btn btn-sm btn-outline-warning" href="<?= e(url('/ceremony/' . (int) $r['id'] . '/replay')) ?>">Ulangi</a>
'@

$P_KickOld = @'
<div class="stage-kicker">OFFICIAL RESULT</div>
'@
$P_KickNew = @'
<div class="stage-kicker"><?= !empty($replay) ? 'PEMUTARAN ULANG' : 'OFFICIAL RESULT' ?></div>
'@

foreach ($n in 'P_RoutesRegex','P_RoutesNew','P_ShowOld','P_ShowNew','P_IdxOld','P_IdxNew','P_KickOld','P_KickNew') {
    Set-Variable -Name $n -Value ((Get-Variable -Name $n -ValueOnly).TrimEnd("`r","`n"))
}
$P_RoutesNew = $P_RoutesNew + "`n"   # routes: pertahankan baris kosong dan penutup array

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 22 | Tombol Ulangi dan perhitungan dramatis per kategori' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 07'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Controllers\CeremonyController.php','app\Controllers\ResultController.php','app\Services\CeremonyService.php','app\Services\ResultService.php','app\Views\ceremony\stage.php','app\Views\ceremony\index.php','app\Views\results\show.php','app\Views\layouts\stage.php','routes\web.php')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 07.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file baru dan mengganti controller'
    foreach ($d in @('app/Views/results','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'app/Controllers/CeremonyController.php' $F_CeremonyController 'ditambah method replay dan mode ulang pada authorize/open'
    Write-Full 'app/Controllers/ResultController.php'   $F_ResultController   'mode animasi memakai layar perhitungan baru'
    Write-Full 'app/Views/results/reveal.php'           $V_Reveal             'tampilan layar perhitungan dramatis'
    Write-Full 'public/assets/css/reveal.css'           $A_RevealCss          'gaya layar perhitungan'
    Write-Full 'public/assets/js/reveal.js'             $A_RevealJs           'animasi hitung per kategori, drumroll, pemenang, konfeti'

    Show-Step 3 'Menambal file lama'
    Patch-File 'routes/web.php'                $P_RoutesRegex $P_RoutesNew 'rute /ceremony/{id}/replay' -Regex -Guard 'CeremonyController@replay'
    Patch-File 'app/Views/results/show.php'    $P_ShowOld $P_ShowNew 'tombol Ulangi Pembukaan Hasil di halaman hasil' -Guard '/replay'
    Patch-File 'app/Views/ceremony/index.php'  $P_IdxOld  $P_IdxNew  'tombol Ulangi di daftar pembukaan hasil' -Guard '/replay'
    Patch-File 'app/Views/ceremony/stage.php'  $P_KickOld $P_KickNew 'tulisan PEMUTARAN ULANG pada layar upacara' -Guard 'PEMUTARAN ULANG'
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
        $c = Get-HttpStatus ($baseUrl + '/ceremony/1/replay')
        if ($c -eq 302) { Say-Ok '/ceremony/1/replay terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ("/ceremony/1/replay memberi kode $c tanpa login. Seharusnya 302.") }
        foreach ($a in @('/assets/css/reveal.css','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 22 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Uji: Pembukaan Hasil > Ulangi (pemilihan yang hasilnya sudah dibuka).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
