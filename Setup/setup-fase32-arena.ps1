<#
.SYNOPSIS
    NESTA E-VOTING - Fase 32: Dramatic Election Arena (live counting, ranking dinamis, suspense, grand reveal)

.DESCRIPTION
    - Arena Hasil Resmi (setelah hasil dibuka), Simulasi (data acak), Arena Live (opsional, MATI bawaan)
    - Klasemen dinamis (gerak otomatis), notifikasi OVERTAKE, narasi ketegangan otomatis,
      Close Race / Dominant Victory Mode, Suspense countdown, Grand Reveal (peringkat n..2, podium, juara 1),
      Final Result (bisa dicetak)
    - Menu "Arena" untuk Super Admin: kecepatan animasi, musik, countdown, grand reveal, live, simulasi

    TIDAK ADA perubahan struktur database (pengaturan di system_settings, kunci arena_*).
    BACKUP: zip kode + salinan file yang diubah + RESTORE-FASE32.ps1 (mengembalikan semuanya).
    Aman dijalankan berulang kali. Syarat: Fase 02 sampai 31 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$DbUser      = 'root',
    [string]$DbPass      = '',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 32' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|[123][0-9])'
$Stamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase32-' + $Stamp)
$script:Written  = New-Object System.Collections.ArrayList
$script:Changes  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:NewFiles = New-Object System.Collections.ArrayList
$script:mysql = $null
$script:my    = @()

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
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop).StatusCode }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    $r = ($Rel -replace '/', '\')
    $dest = Join-Path $script:BackupDir $r
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
    [void]$script:Backed.Add($r)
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
        [void]$script:NewFiles.Add(($Rel -replace '/', '\'))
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
        Write-Host "  [=] $Rel (tambalan sudah terpasang: $Note)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return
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
    [void]$script:Written.Add($full)
}
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Dibuat otomatis oleh setup-fase32-arena.ps1 - mengembalikan NESTA E-VOTING ke kondisi SEBELUM Fase 32')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    [void]$L.Add('Write-Host ''Mengembalikan file lama...'' -ForegroundColor Cyan')
    foreach ($f in ($script:Backed | Select-Object -Unique)) {
        [void]$L.Add('Copy-Item -LiteralPath (Join-Path $bak ''' + $f + ''') -Destination (Join-Path $root ''' + $f + ''') -Force')
        [void]$L.Add('Write-Host ''  dikembalikan: ' + $f + '''')
    }
    foreach ($f in ($script:NewFiles | Select-Object -Unique)) {
        [void]$L.Add('Remove-Item -LiteralPath (Join-Path $root ''' + $f + ''') -Force -ErrorAction SilentlyContinue')
        [void]$L.Add('Write-Host ''  dihapus     : ' + $f + '''')
    }
    [void]$L.Add('Remove-Item -LiteralPath (Join-Path $root ''app\Views\arena'') -Force -ErrorAction SilentlyContinue')
    if ($script:mysql) {
        [void]$L.Add('try { & ''' + $script:mysql + ''' ' + ($script:my -join ' ') + ' -e "DELETE FROM nesta_evoting.system_settings WHERE setting_key LIKE ''arena%'';" } catch { Write-Host ''Pengaturan arena di database tidak terhapus (tidak masalah).'' }')
    }
    [void]$L.Add('Write-Host ''SELESAI. Tekan Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE32.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# =====================================================================
#  FILE: ArenaService
# =====================================================================
$F_ArenaService = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Services;

/**
 * Data untuk Dramatic Election Arena.
 * payload() dan liveData() memuat perolehan suara: HANYA boleh dipanggil dari ArenaController setelah
 * pemeriksaan akses (hasil sudah dibuka / live diaktifkan Super Admin / simulasi).
 */
final class ArenaService
{
    public const SPEEDS = ['slow' => 'Lambat', 'normal' => 'Normal', 'fast' => 'Cepat'];

    private const COLORS = ['#38bdf8', '#f472b6', '#34d399', '#fbbf24', '#a78bfa', '#fb7185', '#2dd4bf', '#fb923c', '#818cf8', '#a3e635', '#f87171', '#22d3ee'];

    public static function settings(): array
    {
        $sp = SettingService::get('arena_speed', 'normal');
        if (!isset(self::SPEEDS[$sp])) {
            $sp = 'normal';
        }
        $cd = SettingService::get('arena_countdown', '10');
        return [
            'speed'     => $sp,
            'music'     => SettingService::get('arena_music', '1') === '1',
            'countdown' => ctype_digit($cd) ? max(3, min(60, (int) $cd)) : 10,
            'reveal'    => SettingService::get('arena_reveal', '1') === '1',
        ];
    }

    public static function saveSettings(string $speed, bool $music, int $countdown, bool $reveal): void
    {
        SettingService::set('arena_speed', isset(self::SPEEDS[$speed]) ? $speed : 'normal');
        SettingService::set('arena_music', $music ? '1' : '0');
        SettingService::set('arena_countdown', (string) max(3, min(60, $countdown)));
        SettingService::set('arena_reveal', $reveal ? '1' : '0');
    }

    public static function liveEnabled(int $electionId): bool
    {
        return SettingService::get('arena_live_' . $electionId, '0') === '1';
    }

    public static function setLive(int $electionId, bool $on): void
    {
        SettingService::set('arena_live_' . $electionId, $on ? '1' : '0');
    }

    private static function fdt(?string $v): string
    {
        return $v ? date('d/m/Y H:i', (int) strtotime($v)) : '-';
    }

    /** Data lengkap satu pemilihan (untuk mode hasil resmi dan live). */
    public static function payload(array $e, string $mode): array
    {
        $eid = (int) $e['id'];
        $t   = ResultService::tally($eid);
        $cats = [];
        foreach ($t['categories'] as $c) {
            $opts = [];
            foreach ($c['options'] as $o) {
                $photos = [];
                foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                    $m = $o['members'][$pos] ?? null;
                    if ($m && !empty($m['photo'])) {
                        $photos[] = url('/media/' . $m['photo']);
                    }
                }
                $opts[] = [
                    'id' => (int) $o['id'], 'number' => (int) $o['number'], 'name' => (string) $o['name'],
                    'votes' => (int) $o['votes'], 'pct' => (float) $o['pct'], 'winner' => (bool) $o['winner'],
                    'photos' => $photos,
                ];
            }
            usort($opts, static fn($a, $b) => $a['number'] <=> $b['number']);
            foreach ($opts as $i => &$o2) {
                $o2['color'] = self::COLORS[$i % count(self::COLORS)];
            }
            unset($o2);
            $cats[] = [
                'id' => (int) $c['id'], 'name' => (string) $c['name'], 'total' => (int) $c['total'],
                'tie' => (bool) $c['tie'], 'winners' => array_values($c['winner_names']), 'options' => $opts,
            ];
        }
        return [
            'mode' => $mode, 'election' => (string) $e['election_name'], 'code' => (string) $e['election_code'],
            'status' => (string) $e['status'], 'active' => (int) $t['active'], 'voted' => (int) $t['voted'], 'pct' => (float) $t['pct'],
            'closed' => self::fdt((string) $e['end_at']), 'opened' => $mode === 'count' ? ResultService::openedAt($eid) : null,
            'cats' => $cats, 'settings' => self::settings(),
        ];
    }

    /** Angka terbaru untuk polling mode live. */
    public static function liveData(array $e): array
    {
        $t = ResultService::tally((int) $e['id']);
        $m = [];
        foreach ($t['categories'] as $c) {
            foreach ($c['options'] as $o) {
                $m[(int) $c['id']][(int) $o['id']] = (int) $o['votes'];
            }
        }
        return ['status' => (string) $e['status'], 'active' => (int) $t['active'], 'voted' => (int) $t['voted'], 'pct' => (float) $t['pct'], 'counts' => $m, 'now' => time()];
    }

    /** Data SIMULASI acak (tidak menyentuh database suara). */
    public static function demo(int $nCats, int $nCand): array
    {
        $nCats = max(1, min(3, $nCats));
        $nCand = max(2, min(12, $nCand));
        $names = ['Ahmad Rizky', 'Siti Aulia', 'Dimas Putra', 'Nadia Putri', 'Fajar Ramadhan', 'Rina Safitri', 'Bagas Pratama', 'Dewi Anggraini', 'Raka Mahendra', 'Salsa Kirana', 'Yoga Permana', 'Mutiara Sari'];
        $catNames = ['Ketua OSIS', 'Ketua MPK', 'Ketua Pramuka'];
        $active = random_int(400, 1000);
        $voted  = (int) round($active * random_int(72, 96) / 100);
        $cats = [];
        for ($c = 0; $c < $nCats; $c++) {
            $w = [];
            for ($i = 0; $i < $nCand; $i++) {
                $w[] = random_int(5, 100) ** 1.4;
            }
            $sum = array_sum($w);
            $votes = [];
            foreach ($w as $x) {
                $votes[] = (int) floor($voted * $x / $sum);
            }
            $votes[0] += $voted - array_sum($votes);
            $pool = $names;
            shuffle($pool);
            $max = max($votes);
            $opts = [];
            $winners = [];
            foreach ($votes as $i => $v) {
                $win = $max > 0 && $v === $max;
                if ($win) {
                    $winners[] = $pool[$i];
                }
                $opts[] = [
                    'id' => ($c + 1) * 100 + $i + 1, 'number' => $i + 1, 'name' => $pool[$i], 'votes' => $v,
                    'pct' => $voted > 0 ? round($v / $voted * 100, 1) : 0.0, 'winner' => $win, 'photos' => [],
                    'color' => self::COLORS[$i % count(self::COLORS)],
                ];
            }
            $cats[] = ['id' => $c + 1, 'name' => $catNames[$c], 'total' => $voted, 'tie' => count($winners) > 1, 'winners' => $winners, 'options' => $opts];
        }
        return [
            'mode' => 'demo', 'election' => 'Pemilihan Contoh (Simulasi)', 'code' => 'SIMULASI', 'status' => 'published',
            'active' => $active, 'voted' => $voted, 'pct' => round($voted / $active * 100, 1),
            'closed' => date('d/m/Y H:i'), 'opened' => null, 'cats' => $cats, 'settings' => self::settings(),
        ];
    }
}
'@

# =====================================================================
#  FILE: ArenaController
# =====================================================================
$F_ArenaController = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\ArenaService;
use App\Services\AuditService;

final class ArenaController
{
    // ---------------- Pengaturan (Super Admin) ----------------
    public function index(): void
    {
        $rows = array_values(array_filter(Election::all(), static fn($r) => (string) $r['status'] !== 'draft'));
        $live = [];
        foreach ($rows as $r) {
            $live[(int) $r['id']] = ArenaService::liveEnabled((int) $r['id']);
        }
        View::render('arena/index', ['title' => 'Arena Perhitungan', 'rows' => $rows, 'live' => $live, 's' => ArenaService::settings()], 'main');
    }

    public function save(): void
    {
        $speed = Input::str('speed');
        $cd    = Input::str('countdown');
        if ($cd === '' || !ctype_digit($cd) || (int) $cd < 3 || (int) $cd > 60) {
            flash('error', 'Durasi countdown harus 3-60 detik.');
            redirect('/arena-pengaturan');
        }
        ArenaService::saveSettings($speed, Input::flag('music'), (int) $cd, Input::flag('reveal'));
        AuditService::log('arena_settings_saved', 'setting', null, 'Mengubah pengaturan Arena Perhitungan');
        flash('success', 'Pengaturan Arena disimpan.');
        redirect('/arena-pengaturan');
    }

    public function liveToggle(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $on  = Input::str('live') === '1';
        if ($on) {
            if ((string) $e['status'] !== 'active') {
                flash('error', 'Live counting hanya untuk pemilihan yang sedang Berlangsung.');
                redirect('/arena-pengaturan');
            }
            $row = User::findById((int) auth_user()['id']);
            if (!$row || !password_verify((string) ($_POST['password'] ?? ''), (string) $row['password_hash'])) {
                AuditService::log('arena_live_denied', 'election', (string) $eid, 'Mengaktifkan live ditolak: password salah');
                flash('error', 'Password salah. Live counting tidak diaktifkan.');
                redirect('/arena-pengaturan');
            }
        }
        ArenaService::setLive($eid, $on);
        AuditService::log($on ? 'arena_live_enabled' : 'arena_live_disabled', 'election', (string) $eid, ($on ? 'Live counting DIAKTIFKAN: ' : 'Live counting dimatikan: ') . $e['election_code']);
        flash('success', $on ? 'Live counting diaktifkan untuk ' . $e['election_name'] . '. Hanya Super Admin dan Kepala Sekolah yang dapat membukanya.' : 'Live counting dimatikan.');
        redirect('/arena-pengaturan');
    }

    // ---------------- Arena hasil resmi ----------------
    public function show(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        $user = auth_user();
        if ((string) $e['status'] !== 'published') {
            abort(404, 'Hasil belum dibuka.');
        }
        if ($user === null && (int) Election::settings($eid)['result_public'] !== 1) {
            abort(403, 'Hasil pemilihan ini tidak dipublikasikan untuk umum.');
        }
        $this->page(ArenaService::payload($e, 'count'), '', url('/results/' . $eid), $this->back($user, $eid));
    }

    // ---------------- Arena live (opsional, mati bawaan) ----------------
    public function live(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        if (!ArenaService::liveEnabled($eid)) {
            abort(403, 'Live counting belum diaktifkan oleh Super Admin.');
        }
        if ((string) $e['status'] !== 'active') {
            abort(403, 'Live counting hanya tersedia selama pemilihan berlangsung.');
        }
        AuditService::log('arena_live_opened', 'election', (string) $eid, 'Membuka Arena Live ' . $e['election_code']);
        $this->page(ArenaService::payload($e, 'live'), url('/arena/' . $eid . '/live.json'), '', $this->back(auth_user(), $eid));
    }

    public function liveData(string $id): void
    {
        $e = $this->election($id);
        if (!ArenaService::liveEnabled((int) $e['id']) || (string) $e['status'] !== 'active') {
            $this->json(['ok' => false, 'status' => (string) $e['status']], 403);
        }
        $this->json(['ok' => true] + ArenaService::liveData($e));
    }

    // ---------------- Simulasi (Super Admin) ----------------
    public function demo(): void
    {
        $n = isset($_GET['n']) && is_string($_GET['n']) && ctype_digit($_GET['n']) ? (int) $_GET['n'] : 8;
        $c = isset($_GET['c']) && is_string($_GET['c']) && ctype_digit($_GET['c']) ? (int) $_GET['c'] : 1;
        $this->page(ArenaService::demo($c, $n), '', '', url('/arena-pengaturan'));
    }

    // ------------------------------------------------------------------
    private function page(array $payload, string $liveUrl, string $finalUrl, string $backUrl): void
    {
        View::render('arena/show', [
            'title' => 'Arena Perhitungan', 'payload' => $payload, 'liveUrl' => $liveUrl, 'finalUrl' => $finalUrl, 'backUrl' => $backUrl,
        ], 'stage');
    }

    private function back(?array $user, int $eid): string
    {
        $role = (string) ($user['role'] ?? '');
        if ($role === 'kepala_sekolah') {
            return url('/ceremony');
        }
        if ($role === 'super_admin') {
            return url('/arena-pengaturan');
        }
        if ($role === 'admin') {
            return url('/dashboard');
        }
        return url('/login');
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
#  VIEW: arena/show.php
# =====================================================================
$V_Show = @'
<?php // NESTA-FASE32
$mode = (string) $payload['mode'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/arena.css')) ?>?v=32">

<div id="arena" class="ar ar-<?= e($mode) ?>"
     data-json="<?= e((string) json_encode($payload, JSON_UNESCAPED_UNICODE)) ?>"
     data-live-url="<?= e($liveUrl) ?>"
     data-final="<?= e($finalUrl) ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>"
     data-champ-src="<?= e(url('/assets/sounds/champions.mp3')) ?>">
  <div class="ar-bg"></div>
  <div class="ar-flash" id="ar-flash"></div>
  <div class="ar-confetti" id="ar-confetti" aria-hidden="true"></div>

  <header class="ar-top">
    <div class="ar-brand">NESTA ELECTION ARENA</div>
    <?php if ($mode === 'demo'): ?><div class="ar-ribbon">DATA SIMULASI &bull; BUKAN HASIL RESMI</div>
    <?php elseif ($mode === 'live'): ?><div class="ar-ribbon">HASIL SEMENTARA &bull; BUKAN HASIL RESMI</div><?php endif; ?>
    <div class="ar-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="ar-mute">Suara: Hidup</button>
      <button type="button" class="btn btn-sm btn-outline-light" id="ar-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e($backUrl) ?>">Keluar</a>
    </div>
  </header>

  <main class="ar-main">

    <section class="ar-panel ar-center" data-step="intro">
      <div class="ar-kicker">DRAMATIC ELECTION ARENA</div>
      <h1 class="ar-election"><?= e($payload['election']) ?></h1>
      <p class="ar-sub" id="ar-intro-sub">
        <?php if ($mode === 'live'): ?>Penghitungan langsung. Angka dan klasemen diperbarui otomatis tiap beberapa detik.
        <?php elseif ($mode === 'demo'): ?>Simulasi dengan data acak untuk latihan. Tidak memakai suara asli.
        <?php else: ?>Hasil resmi dihitung kategori demi kategori, lalu diumumkan dari peringkat terbawah sampai juara 1.<?php endif; ?>
      </p>
      <button type="button" id="ar-start" class="btn btn-nesta btn-lg ar-btn"><?= $mode === 'live' ? 'Buka Arena Live' : 'Mulai Perhitungan' ?></button>
    </section>

    <section class="ar-panel ar-board-panel" data-step="board" hidden>
      <div class="ar-head">
        <span class="ar-badge" id="ar-badge">LIVE</span>
        <span class="ar-modebadge" id="ar-modebadge"></span>
        <div class="ar-head-txt">
          <div class="ar-title" id="ar-title"></div>
          <div class="ar-catline" id="ar-catline"></div>
        </div>
      </div>
      <div class="ar-tabs" id="ar-tabs" hidden></div>
      <div class="ar-stats">
        <div class="ar-stat"><span>TOTAL SUARA MASUK</span><b id="ar-total">0</b><small id="ar-part"></small></div>
        <div class="ar-stat"><span>PARTISIPASI</span><b id="ar-pct">0%</b><small>dari pemilih aktif</small></div>
        <div class="ar-stat ar-stat-gap"><span>SELISIH JUARA 1 &amp; 2</span><b id="ar-gap">0</b><small>suara</small></div>
        <div class="ar-stat"><span>KANDIDAT UNGGUL</span><b id="ar-lead">-</b><small>sementara</small></div>
      </div>
      <div class="ar-narr" id="ar-narr">&nbsp;</div>
      <div class="ar-boardwrap" id="ar-boardwrap"><div class="ar-board" id="ar-board"></div></div>
      <div class="ar-bnext"><button type="button" id="ar-bnext" class="btn btn-nesta btn-lg ar-btn" hidden>Lanjut</button></div>
      <div class="ar-over" id="ar-over" hidden></div>
    </section>

    <section class="ar-panel ar-center" data-step="suspense" hidden>
      <div class="ar-kicker">FINAL RESULT PREPARATION</div>
      <h2 class="ar-big">HASIL AKHIR SEGERA DIBUKA</h2>
      <div class="ar-cd" id="ar-cd">10</div>
      <div class="ar-sub">HITUNG MUNDUR PENGUMUMAN</div>
      <div class="ar-big ar-small">SIAPAKAH PEMENANGNYA?</div>
      <div class="ar-sub">Seluruh hasil telah dikunci dan diverifikasi.</div>
      <div class="ar-sil" id="ar-sil"></div>
    </section>

    <section class="ar-panel ar-center" data-step="reveal" hidden>
      <div class="ar-rcat" id="ar-rcat"></div>
      <div class="ar-rcard" id="ar-rcard"></div>
      <div class="ar-podium" id="ar-podium"></div>
      <button type="button" id="ar-next" class="btn btn-nesta btn-lg ar-btn" hidden>Lanjut</button>
    </section>

    <section class="ar-panel ar-final" data-step="final" hidden>
      <div class="ar-kicker">NESTA ELECTION ARENA &bull; <span id="ar-final-badge">FINAL RESULT</span></div>
      <h2 class="ar-election ar-election-s" id="ar-final-title"></h2>
      <div class="ar-sub" id="ar-final-meta"></div>
      <div id="ar-final-body"></div>
      <div class="ar-final-btns">
        <button type="button" class="btn btn-nesta ar-btn" id="ar-print">Cetak / Simpan PDF</button>
        <a class="btn btn-outline-light ar-btn" id="ar-detail" href="<?= e($finalUrl) ?>"<?= $finalUrl === '' ? ' hidden' : '' ?>>Rincian dan Grafik</a>
        <button type="button" class="btn btn-outline-light ar-btn" id="ar-again">Putar Ulang</button>
      </div>
    </section>

  </main>
</div>
<script src="<?= e(url('/assets/js/arena.js')) ?>?v=32"></script>
'@

# =====================================================================
#  VIEW: arena/index.php (pengaturan)
# =====================================================================
$V_Index = @'
<?php // NESTA-FASE32 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Arena Perhitungan</h2>
  <p class="text-secondary mb-0">
    Klasemen dinamis, notifikasi perubahan peringkat, suspense countdown, dan grand reveal.
    Angka selalu dari database; admin tidak dapat mengubah jumlah suara atau urutan hasil.
  </p>
</div>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Pengaturan tampilan</h3>
  <form method="post" action="<?= e(url('/arena-pengaturan')) ?>" novalidate>
    <?= csrf_field() ?>
    <div class="row g-3">
      <div class="col-md-4">
        <label class="form-label" for="speed">Kecepatan animasi</label>
        <select class="form-select" id="speed" name="speed">
          <?php foreach (\App\Services\ArenaService::SPEEDS as $k => $l): ?>
            <option value="<?= e($k) ?>"<?= $s['speed'] === $k ? ' selected' : '' ?>><?= e($l) ?></option>
          <?php endforeach; ?>
        </select>
      </div>
      <div class="col-md-4">
        <label class="form-label" for="countdown">Durasi countdown pengumuman (detik)</label>
        <input type="number" class="form-control" id="countdown" name="countdown" min="3" max="60" value="<?= (int) $s['countdown'] ?>">
      </div>
      <div class="col-md-4 pt-md-4">
        <div class="form-check form-switch mb-2">
          <input class="form-check-input" type="checkbox" role="switch" id="music" name="music" value="1"<?= $s['music'] ? ' checked' : '' ?>>
          <label class="form-check-label" for="music">Musik suspense dan lagu pemenang</label>
        </div>
        <div class="form-check form-switch">
          <input class="form-check-input" type="checkbox" role="switch" id="reveal" name="reveal" value="1"<?= $s['reveal'] ? ' checked' : '' ?>>
          <label class="form-check-label" for="reveal">Suspense dan Grand Reveal</label>
        </div>
      </div>
    </div>
    <button type="submit" class="btn btn-nesta mt-3" data-loading-text="Menyimpan...">Simpan Pengaturan</button>
  </form>
  <p class="small text-secondary mt-3 mb-0">Publikasi hasil (publik atau khusus panitia) diatur per pemilihan di halaman Ubah Pemilihan.</p>
</div>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Simulasi (data acak)</h3>
  <p class="small text-secondary">Untuk latihan dan melihat tampilan. Tidak memakai suara asli dan diberi label SIMULASI.</p>
  <form method="get" action="<?= e(url('/arena-demo')) ?>" class="row g-2 align-items-end">
    <div class="col-auto">
      <label class="form-label small" for="n">Jumlah kandidat</label>
      <select class="form-select" id="n" name="n"><?php for ($i = 2; $i <= 12; $i++): ?><option value="<?= $i ?>"<?= $i === 8 ? ' selected' : '' ?>><?= $i ?></option><?php endfor; ?></select>
    </div>
    <div class="col-auto">
      <label class="form-label small" for="c">Jumlah kategori</label>
      <select class="form-select" id="c" name="c"><?php for ($i = 1; $i <= 3; $i++): ?><option value="<?= $i ?>"><?= $i ?></option><?php endfor; ?></select>
    </div>
    <div class="col-auto"><button type="submit" class="btn btn-nesta">Buka Simulasi</button></div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <h3 class="h5 px-2 pt-2">Pemilihan</h3>
  <div class="alert alert-warning mx-2" role="alert">
    <strong>Live counting menampilkan hasil sementara sebelum pembukaan resmi.</strong> Bawaannya MATI. Bila dinyalakan, hanya Super Admin
    dan Kepala Sekolah yang bisa melihat, dan setiap pembukaan tercatat di Audit. Untuk pemilihan sungguhan sebaiknya jangan dinyalakan.
  </div>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th>Arena</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="3" class="text-center text-secondary py-4">Belum ada pemilihan yang dijadwalkan atau berlangsung.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $id = (int) $r['id']; $on = !empty($live[$id]); ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td>
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/arena/' . $id)) ?>">Buka Arena (hasil resmi)</a>
            <?php elseif ($r['status'] === 'active'): ?>
              <form method="post" action="<?= e(url('/arena-live/' . $id)) ?>" class="d-flex flex-wrap gap-2 align-items-center">
                <?= csrf_field() ?>
                <?php if ($on): ?>
                  <a class="btn btn-sm btn-nesta" href="<?= e(url('/arena/' . $id . '/live')) ?>">Buka Arena Live</a>
                  <button type="submit" name="live" value="0" class="btn btn-sm btn-outline-danger">Matikan live</button>
                <?php else: ?>
                  <input type="password" class="form-control form-control-sm" name="password" placeholder="Password Anda" autocomplete="current-password">
                  <button type="submit" name="live" value="1" class="btn btn-sm btn-outline-warning">Aktifkan live</button>
                <?php endif; ?>
              </form>
            <?php else: ?>
              <span class="small text-secondary">Tersedia setelah hasil dibuka Kepala Sekolah</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

# =====================================================================
#  CSS
# =====================================================================
$A_Css = @'
/* NESTA-FASE32 - Dramatic Election Arena. Tanpa style="" di HTML (CSP); ukuran/warna diatur arena.js lewat CSSOM. */
[hidden] { display: none !important; }
.ar {
  --g: var(--nt-glow, #f2d28b); --g2: var(--nt-glow2, #c99a3c);
  position: relative; height: 100vh; height: 100dvh; display: flex; flex-direction: column; overflow: hidden; color: #eef2fa;
}
.ar-bg {
  position: absolute; inset: 0; transition: background-color .6s ease;
  background: radial-gradient(circle at 50% 25%, rgba(var(--nt-p-rgb, 37, 99, 235), .42), transparent 55%),
              radial-gradient(circle at 88% 96%, rgba(var(--nt-s-rgb, 124, 58, 237), .30), transparent 45%), #050816;
}
.ar.dark .ar-bg { background: radial-gradient(circle at 50% 40%, rgba(var(--nt-p-rgb, 37, 99, 235), .25), transparent 60%), #01030c; }
.ar.hot .ar-bg { animation: arhot .7s ease-in-out infinite; }
@keyframes arhot { 0%, 100% { box-shadow: inset 0 0 90px 10px rgba(220, 38, 38, 0); } 50% { box-shadow: inset 0 0 160px 30px rgba(220, 38, 38, .45); } }
.ar-flash { position: fixed; inset: 0; z-index: 60; background: #fff; opacity: 0; pointer-events: none; transition: opacity .7s ease; }
.ar-flash.on { opacity: .9; transition: none; }
.ar-confetti { position: fixed; inset: 0; z-index: 50; pointer-events: none; overflow: hidden; }
.ar-piece { position: absolute; top: -16px; width: 10px; height: 16px; opacity: .92; animation: arfall linear forwards; }
@keyframes arfall { to { transform: translateY(112vh) rotate(720deg); } }

.ar-top { position: relative; z-index: 3; display: flex; align-items: center; gap: 14px; padding: 8px 16px; }
.ar-brand { font-weight: 800; letter-spacing: .16em; color: #fff; font-size: .9rem; }
.ar-ribbon { padding: 3px 12px; border-radius: 99px; font-size: .72rem; font-weight: 800; letter-spacing: .1em; color: #2a1c00; background: linear-gradient(135deg, #fde68a, #f59e0b); }
.ar-tools { margin-left: auto; display: flex; gap: 8px; }

.ar-main { position: relative; z-index: 2; flex: 1 1 0; min-height: 0; display: flex; justify-content: center; padding: 4px 16px 44px; }
.ar-panel { width: 100%; max-width: 1180px; min-height: 0; display: flex; flex-direction: column; animation: arin .5s ease both; }
@keyframes arin { from { opacity: 0; transform: translateY(12px) scale(.98); } to { opacity: 1; transform: none; } }
.ar-center { align-items: center; justify-content: center; text-align: center; gap: 14px; max-width: 900px; }
.ar-kicker { letter-spacing: .45em; font-size: .78rem; color: var(--g); text-transform: uppercase; }
.ar-election { margin: 0; font-weight: 800; color: #fff; font-size: clamp(1.6rem, 4.6vw, 3.2rem); font-family: var(--nt-hf, Georgia, serif); }
.ar-election-s { font-size: clamp(1.2rem, 3vw, 2rem); }
.ar-sub { margin: 0; color: #cbd5e1; font-size: 1.02rem; }
.ar-btn { min-width: 240px; font-weight: 800; }
.ar-big { margin: 0; font-weight: 900; color: #fff; font-size: clamp(1.8rem, 6vh, 3.6rem); text-shadow: 0 0 36px rgba(242, 210, 139, .5); animation: arzoom .9s cubic-bezier(.2, .9, .3, 1.2) both; }
.ar-small { font-size: clamp(1.1rem, 3vh, 1.9rem); }
@keyframes arzoom { from { opacity: 0; transform: scale(.5); } to { opacity: 1; transform: none; } }

/* ---------- Papan klasemen ---------- */
.ar-board-panel { gap: 8px; }
.ar-head { display: flex; align-items: center; gap: 12px; flex: 0 0 auto; }
.ar-head-txt { min-width: 0; }
.ar-title { font-weight: 800; color: #fff; font-size: clamp(1rem, 2.4vh, 1.6rem); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ar-catline { font-size: .85rem; color: #cbd5e1; }
.ar-badge { padding: 4px 14px; border-radius: 99px; font-weight: 900; letter-spacing: .14em; font-size: .78rem; color: #fff; background: #dc2626; box-shadow: 0 0 18px rgba(220, 38, 38, .6); animation: arlive 1.4s ease-in-out infinite; }
.ar-badge.final { background: #16a34a; box-shadow: 0 0 18px rgba(22, 163, 74, .6); animation: none; }
@keyframes arlive { 0%, 100% { opacity: 1; } 50% { opacity: .55; } }
.ar-modebadge { padding: 3px 12px; border-radius: 99px; font-size: .7rem; font-weight: 700; color: var(--g); border: 1px solid var(--g); }
.ar-tabs { display: flex; flex-wrap: wrap; gap: 6px; flex: 0 0 auto; }
.ar-tab { padding: 4px 14px; border-radius: 99px; font-size: .82rem; font-weight: 700; cursor: pointer; color: #dbe4f5; background: rgba(8, 13, 30, .85); border: 1px solid rgba(255, 255, 255, .25); }
.ar-tab.active { color: #fff; border-color: transparent; background: linear-gradient(135deg, var(--nt-p, #2563eb), var(--nt-s, #7c3aed)); }

.ar-stats { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px; flex: 0 0 auto; }
.ar-stat { padding: 8px 14px; border-radius: 16px; background: rgba(8, 12, 28, .85); border: 1px solid rgba(255, 255, 255, .14); display: flex; flex-direction: column; }
.ar-stat span { font-size: .62rem; letter-spacing: .2em; color: #94a3b8; }
.ar-stat b { font-size: clamp(1.3rem, 3.6vh, 2.2rem); font-weight: 900; line-height: 1.1; color: #fff; font-variant-numeric: tabular-nums; }
.ar-stat small { font-size: .72rem; color: #94a3b8; }
.ar-closemode .ar-stat-gap { border-color: var(--g); box-shadow: 0 0 0 2px rgba(242, 210, 139, .25); animation: arglow 1.6s ease-in-out infinite; }
@keyframes arglow { 0%, 100% { box-shadow: 0 0 0 2px rgba(242, 210, 139, .2); } 50% { box-shadow: 0 0 0 6px rgba(242, 210, 139, .35); } }

.ar-narr { flex: 0 0 auto; text-align: center; font-weight: 900; letter-spacing: .16em; font-size: clamp(.9rem, 2.4vh, 1.4rem); padding: 4px; transition: color .3s ease; color: #94a3b8; }
.ar-narr.lv1 { color: #f87171; animation: arlive .9s ease-in-out infinite; }
.ar-narr.lv2 { color: #fb923c; }
.ar-narr.lv3 { color: #fbbf24; }
.ar-narr.lv4 { color: #2dd4bf; }
.ar-narr.lv5 { color: #60a5fa; }

.ar-boardwrap { position: relative; flex: 1 1 0; min-height: 0; overflow-y: auto; scrollbar-width: thin; }
.ar-board { position: relative; width: 100%; }
.ar-row {
  position: absolute; left: 0; right: 0; top: 0; display: flex; align-items: center; gap: 12px; padding: 0 14px; box-sizing: border-box;
  border-radius: 16px; background: rgba(8, 12, 28, .9); border: 1.5px solid rgba(255, 255, 255, .14);
  transition: transform .7s cubic-bezier(.3, .8, .3, 1), border-color .3s ease, box-shadow .3s ease;
  font-size: clamp(.78rem, 2.1vh, 1.12rem);
}
.ar-board.noanim .ar-row { transition: none; }
.ar-row.lead { border-color: var(--g); box-shadow: 0 0 0 2px rgba(242, 210, 139, .3), 0 0 30px rgba(242, 210, 139, .28); }
.ar-dommode .ar-row.lead { box-shadow: 0 0 0 3px rgba(242, 210, 139, .4), 0 0 46px rgba(242, 210, 139, .45); }
.ar-rk { flex: 0 0 auto; width: 2.6em; font-weight: 900; font-size: 1.15em; color: var(--g); font-variant-numeric: tabular-nums; }
.ar-ph { flex: 0 0 auto; height: 78%; aspect-ratio: 1; border-radius: 50%; border: 3px solid #64748b; overflow: hidden; display: grid; place-items: center; font-weight: 800; color: #fff; background: #111a33; }
.ar-ph img { width: 100%; height: 100%; object-fit: cover; object-position: center 20%; }
.ar-no { flex: 0 0 auto; width: 2.1em; height: 2.1em; display: grid; place-items: center; border-radius: 10px; font-weight: 900; color: #06101f; font-size: .95em; }
.ar-mid { flex: 1 1 0; min-width: 0; }
.ar-nm { font-weight: 700; color: #fff; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ar-bar { height: .6em; margin-top: .3em; border-radius: 99px; background: rgba(255, 255, 255, .12); overflow: hidden; }
.ar-bar span { display: block; height: 100%; width: 0; border-radius: 99px; transition: width .35s ease; }
.ar-v { flex: 0 0 auto; min-width: 4.6em; text-align: right; font-weight: 900; font-size: 1.2em; color: #fff; font-variant-numeric: tabular-nums; }
.ar-p { flex: 0 0 auto; min-width: 3.9em; text-align: right; color: #cbd5e1; font-variant-numeric: tabular-nums; }
.ar-mv { flex: 0 0 auto; width: 1.4em; text-align: center; font-weight: 900; }
.ar-mv.up { color: #34d399; } .ar-mv.down { color: #f87171; }
.ar-bnext { flex: 0 0 auto; text-align: center; }

/* Notifikasi OVERTAKE */
.ar-over {
  position: absolute; right: 8px; top: 120px; z-index: 20; width: min(340px, 86vw); padding: 12px 16px; border-radius: 16px;
  background: rgba(8, 12, 28, .96); border: 2px solid var(--g); box-shadow: 0 14px 34px rgba(0, 0, 0, .55); animation: arslide .4s ease both;
}
@keyframes arslide { from { opacity: 0; transform: translateX(40px); } to { opacity: 1; transform: none; } }
.ar-over-h { font-size: .72rem; letter-spacing: .24em; font-weight: 900; color: var(--g); }
.ar-over-up { color: #34d399; font-weight: 800; margin-top: 6px; }
.ar-over-dn { color: #f87171; font-weight: 800; margin-top: 8px; }
.ar-over small { display: block; color: #cbd5e1; font-weight: 400; }

/* ---------- Suspense ---------- */
.ar-cd { font-size: clamp(5rem, 24vh, 13rem); font-weight: 900; line-height: 1; font-variant-numeric: tabular-nums;
  background: linear-gradient(135deg, var(--g), var(--g2)); -webkit-background-clip: text; background-clip: text; color: transparent; }
.ar-cd.tick { animation: artick .9s ease-out; }
@keyframes artick { 0% { transform: scale(1.35); opacity: .3; } 100% { transform: scale(1); opacity: 1; } }
.ar-sil { display: flex; flex-wrap: wrap; justify-content: center; gap: 10px; margin-top: 6px; }
.ar-sil-c { width: clamp(46px, 8vh, 80px); aspect-ratio: .8; display: grid; place-items: center; border-radius: 12px; font-weight: 900; font-size: 1.6rem; color: rgba(255, 255, 255, .5);
  background: linear-gradient(160deg, #0d1535, #060a1c); border: 1.5px dashed rgba(242, 210, 139, .4); animation: arlive 1.6s ease-in-out infinite; }

/* ---------- Grand Reveal ---------- */
.ar-rcat { letter-spacing: .4em; text-transform: uppercase; font-size: .85rem; color: var(--g); }
.ar-rcard { display: flex; flex-direction: column; align-items: center; gap: 8px; min-height: 0; animation: arzoom .8s cubic-bezier(.2, .9, .3, 1.15) both; }
.ar-w-label { letter-spacing: .5em; font-weight: 900; font-size: clamp(1rem, 2.6vh, 1.6rem); color: var(--g); }
.ar-w-label.tie { color: #fde68a; }
.ar-w-phs { display: flex; justify-content: center; gap: 12px; }
.ar-w-ph { height: clamp(100px, 24vh, 260px); width: auto; max-width: 40vw; object-fit: cover; border-radius: 20px; border: 4px solid var(--g); box-shadow: 0 0 46px rgba(242, 210, 139, .55); }
.ar-w-init { display: grid; place-items: center; width: clamp(100px, 20vh, 200px); height: clamp(100px, 20vh, 200px); border-radius: 50%; font-size: 4rem; font-weight: 900; color: #fff; background: linear-gradient(135deg, #1e3a8a, #6d28d9); border: 4px solid var(--g); }
.ar-w-name { font-weight: 900; line-height: 1.1; color: #fff; font-size: clamp(1.4rem, 4.8vh, 3.2rem); font-family: var(--nt-hf, Georgia, serif); text-shadow: 0 0 34px rgba(242, 210, 139, .55); overflow-wrap: anywhere; }
.ar-w-votes { font-size: clamp(1rem, 2.4vh, 1.6rem); color: #e2e8f0; }
.ar-w-votes b { color: var(--g); }
.ar-cd3 { font-size: clamp(5rem, 22vh, 12rem); font-weight: 900; line-height: 1; color: #fff; animation: artick .9s ease-out; text-shadow: 0 0 40px rgba(242, 210, 139, .7); }

.ar-podium { display: flex; justify-content: center; align-items: flex-end; gap: 10px; margin-top: 6px; }
.ar-pod { width: clamp(90px, 18vw, 170px); display: flex; flex-direction: column; align-items: center; opacity: .15; transition: opacity .5s ease, transform .5s ease; transform: translateY(14px); }
.ar-pod.on { opacity: 1; transform: none; }
.ar-pod-name { font-size: .78rem; font-weight: 700; text-align: center; min-height: 2.4em; color: #fff; overflow-wrap: anywhere; }
.ar-pod-bar { width: 100%; display: grid; place-items: center; font-weight: 900; font-size: 1.6rem; color: #2a1c00; border-radius: 12px 12px 0 0; background: linear-gradient(180deg, #fff3c4, #d9a441); }
.ar-pod.p1 .ar-pod-bar { height: clamp(70px, 14vh, 120px); }
.ar-pod.p2 .ar-pod-bar { height: clamp(52px, 10vh, 90px); background: linear-gradient(180deg, #f1f5f9, #94a3b8); }
.ar-pod.p3 .ar-pod-bar { height: clamp(38px, 7vh, 64px); background: linear-gradient(180deg, #fed7aa, #c2813b); }

/* ---------- Final Result ---------- */
.ar-final { align-items: center; text-align: center; gap: 8px; overflow-y: auto; padding-bottom: 12px; }
#ar-final-body { width: 100%; text-align: left; }
.ar-fcat { margin: 14px 0 6px; font-weight: 800; color: #fff; font-size: 1.2rem; display: flex; flex-wrap: wrap; justify-content: space-between; gap: 4px 12px; }
.ar-fcat small { font-weight: 400; color: #94a3b8; font-size: .8rem; }
.ar-ft { width: 100%; border-collapse: collapse; }
.ar-ft th { font-size: .7rem; letter-spacing: .14em; text-transform: uppercase; color: #94a3b8; padding: 6px 8px; text-align: left; }
.ar-ft td { padding: 7px 8px; border-top: 1px solid rgba(255, 255, 255, .1); }
.ar-ft tr.w td { background: rgba(242, 210, 139, .12); font-weight: 800; }
.ar-ft .num { text-align: right; font-variant-numeric: tabular-nums; }
.ar-ft .mini { display: inline-block; width: 34px; height: 34px; border-radius: 50%; object-fit: cover; vertical-align: middle; margin-right: 8px; border: 2px solid var(--g); }
.ar-final-btns { display: flex; flex-wrap: wrap; justify-content: center; gap: 10px; margin-top: 14px; }

@media (max-width: 767.98px) {
  .ar-stats { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 6px; }
  .ar-stat { padding: 5px 10px; }
  .ar-stat small { display: none; }
  .ar-row { gap: 7px; padding: 0 8px; }
  .ar-p { display: none; }
  .ar-over { top: 90px; }
  .ar-brand { font-size: .72rem; }
  .ar-btn { min-width: 190px; }
}
@media (prefers-reduced-motion: reduce) {
  .ar *, .ar *::before, .ar *::after { animation: none !important; transition: none !important; }
}
@media print {
  html, body { height: auto !important; overflow: visible !important; background: #fff !important; }
  .ar { height: auto; overflow: visible; color: #111; }
  .ar-bg, .ar-top, .ar-final-btns, .ar-flash, .ar-confetti, .app-foot { display: none !important; }
  .ar-main { padding: 0; }
  .ar-final { overflow: visible; }
  .ar-election, .ar-fcat, .ar-ft td, .ar-sub { color: #111 !important; }
  .ar-ft th, .ar-fcat small { color: #444 !important; }
  .ar-ft tr.w td { background: #fff3c4 !important; }
}
'@

# =====================================================================
#  JAVASCRIPT
# =====================================================================
$A_Js = @'
// NESTA-FASE32 - Dramatic Election Arena
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('arena');
  if (!root) { return; }
  var d = root.dataset, data = null;
  try { data = JSON.parse(d.json || 'null'); } catch (e) { data = null; }

  function byId(id) { return document.getElementById(id); }
  function el(tag, cls, text) {
    var x = document.createElement(tag);
    if (cls) { x.className = cls; }
    if (text !== undefined) { x.textContent = text; }
    return x;
  }
  function wait(ms, fn) { return window.setTimeout(fn, ms); }
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(n) { try { return Number(n).toLocaleString('id-ID'); } catch (e) { return String(n); } }
  function raf(fn) { return window.requestAnimationFrame(fn); }

  var panels = {};
  root.querySelectorAll('[data-step]').forEach(function (p) { panels[p.getAttribute('data-step')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }

  if (!data || !data.cats || !data.cats.length) {
    var im = byId('ar-intro-sub'); if (im) { im.textContent = 'Belum ada kategori atau data untuk ditampilkan.'; }
    var sb = byId('ar-start'); if (sb) { sb.hidden = true; }
    return;
  }

  var mode = data.mode, S = data.settings || {}, cats = data.cats, N = cats.length, idx = 0;
  var speedMul = ({ slow: 1.7, normal: 1, fast: 0.45 })[S.speed] || 1;
  var muted = false, bgm = null, champ = null;

  // =====================================================================
  //  SUARA (WebAudio, tanpa berkas)
  // =====================================================================
  var ctx = null, noiseBuf = null;
  function audio() {
    if (!ctx) { var C = window.AudioContext || window.webkitAudioContext; if (C) { try { ctx = new C(); } catch (e) { ctx = null; } } }
    if (ctx && ctx.state === 'suspended') { try { ctx.resume(); } catch (e) { /* abaikan */ } }
    return ctx;
  }
  function tone(freq, dur, vol, type, delay, endFreq) {
    if (muted) { return; }
    var c = audio(); if (!c) { return; }
    try {
      var t = c.currentTime + (delay || 0), o = c.createOscillator(), g = c.createGain();
      o.type = type || 'sine'; o.frequency.setValueAtTime(freq, t);
      if (endFreq) { o.frequency.exponentialRampToValueAtTime(endFreq, t + dur); }
      g.gain.setValueAtTime(vol || 0.08, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      o.connect(g); g.connect(c.destination); o.start(t); o.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function noise(dur, vol, ftype, f0, f1, delay) {
    if (muted) { return; }
    var c = audio(); if (!c) { return; }
    try {
      if (!noiseBuf) {
        noiseBuf = c.createBuffer(1, c.sampleRate * 2, c.sampleRate);
        var ch = noiseBuf.getChannelData(0);
        for (var i = 0; i < ch.length; i++) { ch[i] = Math.random() * 2 - 1; }
      }
      var t = c.currentTime + (delay || 0), s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
      s.buffer = noiseBuf; s.loop = true; f.type = ftype;
      f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur);
      g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      s.connect(f); f.connect(g); g.connect(c.destination); s.start(t); s.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function thump(v, delay) { tone(80, 0.25, v || 0.35, 'sine', delay, 40); }
  function boom(v) { var x = v || 0.5; tone(90, 1.3, x, 'sine', 0, 28); noise(1.0, x * 0.7, 'lowpass', 1200, 60, 0); }
  function roll(ms) { var n = Math.floor(ms / 62); for (var i = 0; i < n; i++) { var v = 0.05 + 0.25 * (i / n); noise(0.07, v, 'highpass', 1800, 1800, i * 0.062); if (i % 2 === 0) { thump(v * 0.8, i * 0.062); } } }
  function fanfare() {
    [523, 659, 784, 1047].forEach(function (f, i) { tone(f, 0.55, 0.12, 'triangle', i * 0.17); });
    tone(1047, 1.5, 0.1, 'triangle', 0.7); tone(784, 1.5, 0.08, 'triangle', 0.7); tone(523, 1.5, 0.08, 'triangle', 0.7);
    noise(1.6, 0.18, 'highpass', 3000, 7000, 0.6);
  }
  function mk(src, loop, vol) { if (!src) { return null; } var a = new Audio(); a.preload = 'auto'; a.loop = loop; a.volume = vol; a.src = src; return a; }
  function play(a) { if (a && !a.error && !muted) { var p = a.play(); if (p && p.catch) { p.catch(function () {}); } } }
  function stopA(a) { if (a) { try { a.pause(); a.currentTime = 0; } catch (e) { /* abaikan */ } } }

  // =====================================================================
  //  EFEK VISUAL
  // =====================================================================
  function flash() { var f = byId('ar-flash'); if (!f) { return; } f.classList.add('on'); wait(70, function () { f.classList.remove('on'); }); }
  function confetti(n) {
    var layer = byId('ar-confetti'); if (!layer) { return; }
    var pal = ['#f2d28b', '#34d399', '#38bdf8', '#a78bfa', '#f472b6', '#facc15'];
    for (var i = 0; i < n; i++) {
      var c = el('div', 'ar-piece');
      c.style.left = (Math.random() * 100) + '%'; c.style.backgroundColor = pal[i % pal.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's'; c.style.animationDelay = (Math.random() * 1.3) + 's';
      layer.appendChild(c);
    }
    wait(9500, function () { layer.textContent = ''; });
  }

  // =====================================================================
  //  KLASEMEN DINAMIS
  // =====================================================================
  var rows = [], opts = [], cur = null, counts = [], prevPos = [], rowH = 56, ready = false, lastOver = 0, overT = 0;

  function initial(o) { return (o.name || '?').charAt(0).toUpperCase(); }

  function buildBoard(c) {
    cur = c; opts = c.options; rows = [];
    var holder = byId('ar-board'); holder.textContent = ''; holder.classList.add('noanim');
    opts.forEach(function (o, i) {
      var r = el('div', 'ar-row');
      var rk = el('span', 'ar-rk', '#' + (i + 1));
      var ph = el('span', 'ar-ph'); ph.style.borderColor = o.color;
      if (o.photos && o.photos.length) {
        var img = el('img'); img.alt = '';
        img.addEventListener('error', function () { img.hidden = true; ph.textContent = initial(o); });
        img.src = o.photos[0]; ph.appendChild(img);
      } else { ph.textContent = initial(o); }
      var no = el('span', 'ar-no', pad(o.number)); no.style.background = o.color;
      var mid = el('div', 'ar-mid'), nm = el('div', 'ar-nm', o.name), bar = el('div', 'ar-bar'), fill = el('span');
      fill.style.background = o.color; bar.appendChild(fill); mid.appendChild(nm); mid.appendChild(bar);
      var v = el('span', 'ar-v', '0'), p = el('span', 'ar-p', '0.0%'), mv = el('span', 'ar-mv', '');
      [rk, ph, no, mid, v, p, mv].forEach(function (x) { r.appendChild(x); });
      holder.appendChild(r);
      rows.push({ r: r, rk: rk, v: v, p: p, fill: fill, mv: mv, t: 0 });
    });
    counts = opts.map(function () { return 0; });
    prevPos = opts.map(function (_, i) { return i; });
    ready = false;
    size();
    view(counts);
    raf(function () { raf(function () { holder.classList.remove('noanim'); }); });
  }

  function size() {
    var wrap = byId('ar-boardwrap'), n = rows.length; if (!n) { return; }
    var h = wrap.clientHeight || 400;
    rowH = Math.max(46, Math.floor(h / n));
    byId('ar-board').style.height = (rowH * n) + 'px';
    rows.forEach(function (x) { x.r.style.height = (rowH - 8) + 'px'; });
    if (counts.length) { view(counts); }
  }
  if (window.ResizeObserver) { new ResizeObserver(function () { raf(size); }).observe(byId('ar-boardwrap')); }
  window.addEventListener('resize', function () { raf(size); });

  function order(cs) {
    var ix = cs.map(function (_, i) { return i; });
    ix.sort(function (a, b) { return (cs[b] - cs[a]) || (opts[a].number - opts[b].number); });
    return ix;
  }
  function sum(a) { return a.reduce(function (s, x) { return s + x; }, 0); }

  function tension(diffPct) {
    if (diffPct <= 2) { return ['PERSAINGAN SENGIT!', 1]; }
    if (diffPct <= 5) { return ['SELISIH SEMAKIN TIPIS!', 2]; }
    if (diffPct <= 15) { return ['KANDIDAT MULAI UNGGUL!', 3]; }
    if (diffPct <= 30) { return ['DOMINASI MULAI TERLIHAT!', 4]; }
    return ['KEUNGGULAN SANGAT BESAR!', 5];
  }
  function setMode(diffPct) {
    var close = diffPct <= 5;
    root.classList.toggle('ar-closemode', close); root.classList.toggle('ar-dommode', !close);
    byId('ar-modebadge').textContent = close ? 'Close Race Mode' : 'Dominant Victory Mode';
  }
  function finalDiff(c) {
    var v = c.options.map(function (o) { return o.votes; }).sort(function (a, b) { return b - a; });
    var t = sum(v); if (v.length < 2 || t === 0) { return 100; }
    return (v[0] - v[1]) / t * 100;
  }

  function view(cs) {
    counts = cs;
    var ix = order(cs), total = sum(cs), pos = [];
    ix.forEach(function (oi, p) { pos[oi] = p; });
    var topClear = cs.length < 2 || cs[ix[0]] > cs[ix[1]];
    rows.forEach(function (x, i) {
      var rank = 1; for (var j = 0; j < cs.length; j++) { if (cs[j] > cs[i]) { rank++; } }
      var pc = total ? cs[i] / total * 100 : 0;
      x.rk.textContent = '#' + rank;
      x.v.textContent = fmt(cs[i]);
      x.p.textContent = (Math.round(pc * 10) / 10).toFixed(1) + '%';
      x.fill.style.width = pc + '%';
      x.r.style.transform = 'translateY(' + (pos[i] * rowH) + 'px)';
      x.r.style.zIndex = String(100 - pos[i]);
      x.r.classList.toggle('lead', pos[i] === 0 && cs[i] > 0 && topClear);
      var dlt = prevPos[i] - pos[i];
      if (dlt !== 0 && ready) {
        x.mv.textContent = dlt > 0 ? '\u25B2' : '\u25BC'; x.mv.className = 'ar-mv ' + (dlt > 0 ? 'up' : 'down');
        window.clearTimeout(x.t); x.t = wait(1600, function () { x.mv.textContent = ''; });
      }
    });
    overtake(pos);
    prevPos = pos;

    var act = data.active || 0;
    byId('ar-total').textContent = fmt(total);
    byId('ar-part').textContent = 'dari ' + fmt(act) + ' pemilih';
    byId('ar-pct').textContent = (act ? Math.round(total / act * 1000) / 10 : 0) + '%';
    var second = ix.length > 1 ? cs[ix[1]] : 0;
    byId('ar-gap').textContent = fmt(Math.max(0, cs[ix[0]] - second));
    byId('ar-lead').textContent = (total > 0 && topClear) ? '#' + pad(opts[ix[0]].number) : (total > 0 ? 'Seri' : '-');

    var nr = byId('ar-narr'), lv = 0, txt = '\u00A0';
    if (opts.length < 2) { txt = 'CALON TUNGGAL'; }
    else if (total === 0) { txt = 'MENUNGGU SUARA MASUK...'; }
    else { var t = tension((cs[ix[0]] - second) / total * 100); txt = t[0]; lv = t[1]; if (mode === 'live') { setMode((cs[ix[0]] - second) / total * 100); } }
    nr.textContent = txt; nr.className = 'ar-narr' + (lv ? ' lv' + lv : '');
  }

  function overtake(pos) {
    if (!ready) { return; }
    var up = -1, dn = -1, i, j;
    for (i = 0; i < pos.length; i++) { if (pos[i] < prevPos[i] && pos[i] <= 2 && (up < 0 || pos[i] < pos[up])) { up = i; } }
    if (up < 0) { return; }
    for (j = 0; j < pos.length; j++) { if (pos[j] > prevPos[j] && prevPos[j] >= pos[up] && (dn < 0 || prevPos[j] < prevPos[dn])) { dn = j; } }
    var now = Date.now(); if (now - lastOver < 1900) { return; } lastOver = now;
    var box = byId('ar-over'); box.textContent = '';
    box.appendChild(el('div', 'ar-over-h', 'PERUBAHAN PERINGKAT!'));
    var u = el('div', 'ar-over-up', '\u2191 #' + pad(opts[up].number) + ' ' + opts[up].name);
    u.appendChild(el('small', null, 'Naik dari posisi ' + (prevPos[up] + 1) + ' ke posisi ' + (pos[up] + 1)));
    box.appendChild(u);
    if (dn >= 0) {
      var w = el('div', 'ar-over-dn', '\u2193 #' + pad(opts[dn].number) + ' ' + opts[dn].name);
      w.appendChild(el('small', null, 'Turun dari posisi ' + (prevPos[dn] + 1) + ' ke posisi ' + (pos[dn] + 1)));
      box.appendChild(w);
    }
    box.hidden = false; tone(660, 0.12, 0.05, 'triangle'); tone(990, 0.18, 0.05, 'triangle', 0.12);
    window.clearTimeout(overT); overT = wait(3300, function () { box.hidden = true; });
  }

  function setBadge(kind) {
    var b = byId('ar-badge');
    b.textContent = kind; b.className = 'ar-badge' + (kind === 'FINAL' ? ' final' : '');
  }
  function setHead(c) {
    byId('ar-title').textContent = data.election;
    byId('ar-catline').textContent = c.name + (N > 1 ? '  \u2022  Perhitungan ' + (idx + 1) + ' dari ' + N : '');
  }

  // =====================================================================
  //  MODE HASIL / SIMULASI: menghitung surat suara satu per satu
  // =====================================================================
  function startCat() {
    root.classList.remove('dark', 'hot');
    var c = cats[idx];
    show('board'); setHead(c); setMode(finalDiff(c)); setBadge('LIVE');
    byId('ar-bnext').hidden = true;
    buildBoard(c);
    var ballots = [];
    c.options.forEach(function (o, i) { for (var k = 0; k < o.votes; k++) { ballots.push(i); } });
    for (var i = ballots.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = ballots[i]; ballots[i] = ballots[j]; ballots[j] = t; }
    var T = ballots.length;
    if (T === 0) { wait(1200, function () { afterCount(c); }); return; }
    var cs = c.options.map(function () { return 0; }), shown = 0;
    var dur = Math.max(4000, Math.min(24000, Math.max(9000, T * 90)) * speedMul);
    var t0 = null, lastTick = 0, lastBeat = 0;
    function curve(p) { return p < 0.7 ? (p / 0.7) * 0.85 : 0.85 + ((p - 0.7) / 0.3) * 0.15; }
    function frame(ts) {
      if (t0 === null) { t0 = ts; }
      var p = Math.min(1, (ts - t0) / dur), target = p >= 1 ? T : Math.floor(curve(p) * T);
      while (shown < target) { cs[ballots[shown]]++; shown++; }
      if (p > 0.05) { ready = true; }
      view(cs.slice());
      if (p < 1 && ts - lastTick > 90) { tone(240 + p * 700, 0.05, 0.02, 'triangle'); lastTick = ts; }
      if (p > 0.82 && p < 1 && ts - lastBeat > 600) { thump(0.3); thump(0.2, 0.17); lastBeat = ts; root.classList.add('hot'); }
      if (p < 1) { raf(frame); return; }
      root.classList.remove('hot'); ready = false;
      view(c.options.map(function (o) { return o.votes; }));
      setBadge('FINAL'); boom(0.4);
      wait(1600, function () { afterCount(c); });
    }
    raf(frame);
  }

  function afterCount(c) {
    if (S.reveal === false) {
      var b = byId('ar-bnext'); b.textContent = labelNext(); b.hidden = false; return;
    }
    suspense(c);
  }
  function labelNext() { return idx < N - 1 ? 'Lanjut ke Perhitungan ' + (idx + 2) : 'Lihat Hasil Final'; }
  function goNext() { stopA(champ); idx++; if (idx < N) { startCat(); } else { showFinal(); } }
  byId('ar-bnext').addEventListener('click', goNext);
  byId('ar-next').addEventListener('click', goNext);

  // =====================================================================
  //  SUSPENSE
  // =====================================================================
  function suspense(c) {
    show('suspense'); root.classList.add('dark');
    var box = byId('ar-sil'); box.textContent = '';
    c.options.forEach(function () { box.appendChild(el('div', 'ar-sil-c', '?')); });
    var n = parseInt(S.countdown, 10) || 10, num = byId('ar-cd');
    function bump() { num.classList.remove('tick'); void num.offsetWidth; num.classList.add('tick'); }
    num.textContent = n; bump(); thump(0.35); thump(0.22, 0.16);
    var tm = window.setInterval(function () {
      n--; num.textContent = n; bump();
      if (n > 0) { thump(0.3 + 0.25 * (1 - n / (parseInt(S.countdown, 10) || 10))); thump(0.2, 0.16); return; }
      window.clearInterval(tm); boom(0.7); noise(1.2, 0.2, 'bandpass', 400, 5000, 0);
      wait(500, function () { grand(c); });
    }, 1000);
  }

  // =====================================================================
  //  GRAND REVEAL
  // =====================================================================
  function rankOf(list, o) { var r = 1; list.forEach(function (x) { if (x.votes > o.votes) { r++; } }); return r; }

  function buildPodium(n) {
    var box = byId('ar-podium'); box.textContent = '';
    var ids = n >= 3 ? ['p2', 'p1', 'p3'] : (n === 2 ? ['p2', 'p1'] : ['p1']);
    ids.forEach(function (k) {
      var p = el('div', 'ar-pod ' + k); p.id = 'pod-' + k;
      p.appendChild(el('div', 'ar-pod-name', '')); p.appendChild(el('div', 'ar-pod-bar', k.charAt(1)));
      box.appendChild(p);
    });
  }
  function fillPod(pos, name) {
    var p = byId('pod-p' + pos); if (!p) { return; }
    p.firstChild.textContent = name; p.classList.add('on');
  }
  function photoBlock(o, big) {
    var wrap = el('div', 'ar-w-phs'), ph = (o.photos || []).slice(0, 2);
    if (!ph.length) { wrap.appendChild(el('div', 'ar-w-init', initial(o))); return wrap; }
    ph.forEach(function (u) { var im = el('img', 'ar-w-ph'); im.alt = ''; im.addEventListener('error', function () { im.hidden = true; }); im.src = u; wrap.appendChild(im); });
    return wrap;
  }
  function putCard(label, o, tieCls) {
    var card = byId('ar-rcard'); card.textContent = '';
    var lb = el('div', 'ar-w-label' + (tieCls ? ' tie' : ''), label); card.appendChild(lb);
    card.appendChild(photoBlock(o));
    card.appendChild(el('div', 'ar-w-name', 'No. ' + o.number + '  ' + o.name));
    var v = el('div', 'ar-w-votes'); v.appendChild(el('b', null, fmt(o.votes) + ' suara')); v.appendChild(document.createTextNode(' (' + o.pct + '%)'));
    card.appendChild(v);
    card.style.animation = 'none'; void card.offsetWidth; card.style.animation = '';
  }

  function grand(c) {
    show('reveal'); root.classList.add('dark');
    byId('ar-rcat').textContent = c.name;
    var card = byId('ar-rcard'); card.textContent = '';
    var nx = byId('ar-next'); nx.hidden = true;
    var sorted = c.options.slice().sort(function (a, b) { return (b.votes - a.votes) || (a.number - b.number); });
    var n = sorted.length;
    buildPodium(n);
    if (c.total === 0) { card.appendChild(el('div', 'ar-w-name', 'Belum ada suara masuk')); finishReveal(); return; }
    var seq = []; for (var p = n; p >= 2; p--) { seq.push(p); }
    var i = 0;
    function step() {
      if (i >= seq.length) { finale(); return; }
      var pos = seq[i++], o = sorted[pos - 1], r = rankOf(sorted, o);
      putCard(pos >= 4 ? 'PERINGKAT ' + r : 'JUARA ' + r, o, false);
      thump(0.4); tone(440 + (n - pos) * 60, 0.3, 0.08, 'triangle');
      if (pos <= 3) { fillPod(pos, o.name); boom(0.3); }
      wait(Math.max(900, (pos <= 3 ? 2800 : 1700) * speedMul), step);
    }
    function finale() {
      card.textContent = '';
      card.appendChild(el('div', 'ar-w-label', 'JUARA 1'));
      var cn = el('div', 'ar-cd3', '3'); card.appendChild(cn);
      roll(3000); var k = 3;
      var tm = window.setInterval(function () {
        k--; if (k > 0) { cn.textContent = k; cn.style.animation = 'none'; void cn.offsetWidth; cn.style.animation = ''; thump(0.5); return; }
        window.clearInterval(tm); winner();
      }, 1000);
    }
    function winner() {
      var ws = sorted.filter(function (o) { return o.winner; });
      card.textContent = '';
      if (c.tie || ws.length > 1) {
        card.appendChild(el('div', 'ar-w-label tie', 'SERI'));
        var ph = el('div', 'ar-w-phs');
        ws.forEach(function (o) { ph.appendChild(photoBlock(o)); });
        card.appendChild(ph);
        card.appendChild(el('div', 'ar-w-name', ws.map(function (o) { return o.name; }).join(' / ')));
        card.appendChild(el('div', 'ar-w-votes', 'Perolehan suara sama'));
        fillPod(1, ws.map(function (o) { return o.name; }).join(' / '));
      } else {
        putCard('PEMENANG', sorted[0], false);
        fillPod(1, sorted[0].name);
      }
      flash(); boom(0.55); fanfare(); confetti(c.tie ? 50 : 170); play(champ);
      finishReveal();
    }
    function finishReveal() {
      wait(900, function () { nx.textContent = labelNext(); nx.hidden = false; try { nx.focus(); } catch (e) { /* abaikan */ } });
    }
    wait(700, step);
  }

  // =====================================================================
  //  FINAL RESULT
  // =====================================================================
  function showFinal() {
    stopA(champ); root.classList.remove('dark', 'hot');
    show('final');
    byId('ar-final-badge').textContent = mode === 'demo' ? 'SIMULASI' : 'FINAL RESULT';
    byId('ar-final-title').textContent = data.election;
    var meta = [];
    meta.push('Status: ' + (mode === 'demo' ? 'SIMULASI (bukan hasil resmi)' : 'FINAL'));
    meta.push('Pemilihan ditutup: ' + data.closed);
    if (data.opened) { meta.push('Hasil dibuka: ' + data.opened); }
    meta.push('Pemilih ikut memilih: ' + fmt(data.voted) + ' dari ' + fmt(data.active) + ' (' + data.pct + '%)');
    byId('ar-final-meta').textContent = meta.join('  \u2022  ');
    var body = byId('ar-final-body'); body.textContent = '';
    cats.forEach(function (c) {
      var h = el('div', 'ar-fcat', c.name); h.appendChild(el('small', null, fmt(c.total) + ' suara sah')); body.appendChild(h);
      var tb = el('table', 'ar-ft'), th = el('thead'), hr = el('tr');
      ['Peringkat', 'No.', 'Kandidat', 'Suara', '%'].forEach(function (t, k) { hr.appendChild(el('th', k > 2 ? 'num' : null, t)); });
      th.appendChild(hr); tb.appendChild(th);
      var tbody = el('tbody'), sorted = c.options.slice().sort(function (a, b) { return (b.votes - a.votes) || (a.number - b.number); });
      sorted.forEach(function (o) {
        var tr = el('tr', o.winner && c.total > 0 ? 'w' : null);
        tr.appendChild(el('td', null, String(rankOf(sorted, o)))); tr.appendChild(el('td', null, pad(o.number)));
        var td = el('td');
        if (o.photos && o.photos.length) { var im = el('img', 'mini'); im.alt = ''; im.addEventListener('error', function () { im.hidden = true; }); im.src = o.photos[0]; td.appendChild(im); }
        td.appendChild(document.createTextNode(o.name)); tr.appendChild(td);
        tr.appendChild(el('td', 'num', fmt(o.votes))); tr.appendChild(el('td', 'num', o.pct + '%'));
        tbody.appendChild(tr);
      });
      tb.appendChild(tbody); body.appendChild(tb);
    });
  }
  byId('ar-print').addEventListener('click', function () { window.print(); });
  byId('ar-again').addEventListener('click', function () { window.location.reload(); });

  // =====================================================================
  //  MODE LIVE (opsional): polling tiap 5 detik
  // =====================================================================
  var liveTimer = 0, tweenId = 0;
  function tweenTo(target) {
    var from = counts.slice(), t0 = null, id = ++tweenId;
    function f(ts) {
      if (id !== tweenId) { return; }
      if (t0 === null) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / 1800), e = 1 - Math.pow(1 - k, 3);
      view(from.map(function (v, i) { return Math.round(v + (target[i] - v) * e); }));
      if (k < 1) { raf(f); }
    }
    raf(f);
  }
  function selectCat(i) {
    idx = i; var c = cats[i];
    setHead(c); setBadge('LIVE'); buildBoard(c); ready = true;
    view(c.options.map(function (o) { return o.votes; }));
    setMode(finalDiff(c));
    byId('ar-tabs').querySelectorAll('.ar-tab').forEach(function (b, k) { b.classList.toggle('active', k === i); });
  }
  function stopLive(msg) {
    window.clearInterval(liveTimer);
    var nr = byId('ar-narr'); nr.textContent = msg; nr.className = 'ar-narr lv2'; setBadge('FINAL');
  }
  function poll() {
    fetch(d.liveUrl, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(function (j) {
        if (!j.ok || j.status !== 'active') { stopLive('VOTING DITUTUP. HASIL TERKUNCI SAMPAI DIBUKA KEPALA SEKOLAH.'); return; }
        data.active = j.active; data.voted = j.voted;
        var m = (j.counts || {})[cur.id] || {};
        tweenTo(opts.map(function (o) { return m[o.id] || 0; }));
      })
      .catch(function () { stopLive('LIVE COUNTING DIHENTIKAN (akses ditutup atau koneksi terputus).'); });
  }
  function startLive() {
    show('board');
    var tabs = byId('ar-tabs');
    if (N > 1) {
      tabs.hidden = false; tabs.textContent = '';
      cats.forEach(function (c, i) { var b = el('button', 'ar-tab', c.name); b.type = 'button'; b.addEventListener('click', function () { selectCat(i); }); tabs.appendChild(b); });
    }
    selectCat(0);
    liveTimer = window.setInterval(poll, 5000);
  }

  // =====================================================================
  //  Kontrol umum
  // =====================================================================
  byId('ar-start').addEventListener('click', function () {
    audio();
    champ = mk(d.champSrc, true, 0.9);
    if (S.music !== false && mode !== 'live') { bgm = mk(d.musicSrc, true, 0.3); play(bgm); }
    if (mode === 'live') { startLive(); } else { startCat(); }
  });
  var mu = byId('ar-mute');
  mu.addEventListener('click', function () {
    muted = !muted; mu.textContent = muted ? 'Suara: Mati' : 'Suara: Hidup';
    [bgm, champ].forEach(function (a) { if (a) { a.muted = muted; } });
  });
  var fs = byId('ar-full');
  fs.addEventListener('click', function () {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  });
  document.addEventListener('fullscreenchange', function () { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; raf(size); });
  window.addEventListener('pagehide', function () { stopA(bgm); stopA(champ); window.clearInterval(liveTimer); });

  show('intro');
});
'@

# =====================================================================
#  UJI PHP
# =====================================================================
$T_Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $s = App\Services\ArenaService::settings();
    $d = App\Services\ArenaService::demo(3, 8);
    $ok = count($d['cats']) === 3 && count($d['cats'][0]['options']) === 8 && array_sum(array_column($d['cats'][0]['options'], 'votes')) === $d['voted'];
    $p = App\Services\ArenaService::payload(['id' => 0, 'election_name' => 'x', 'election_code' => 'x', 'status' => 'published', 'end_at' => date('Y-m-d H:i:s')], 'count');
    echo 'SET_' . (isset($s['speed']) ? 'y' : 'n') . ' DEMO_' . ($ok ? 'y' : 'n') . ' PAY_' . (is_array($p['cats']) ? 'y' : 'n');
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew   = "`n`n    // ---- Fase 32: Dramatic Election Arena ----`n" +
    "    ['GET',  '/arena-pengaturan',      'ArenaController@index',      ['auth', 'role:super_admin']],`n" +
    "    ['POST', '/arena-pengaturan',      'ArenaController@save',       ['auth', 'role:super_admin', 'csrf']],`n" +
    "    ['POST', '/arena-live/{id}',       'ArenaController@liveToggle', ['auth', 'role:super_admin', 'csrf']],`n" +
    "    ['GET',  '/arena-demo',            'ArenaController@demo',       ['auth', 'role:super_admin']],`n" +
    "    ['GET',  '/arena/{id}',            'ArenaController@show',       []],`n" +
    "    ['GET',  '/arena/{id}/live',       'ArenaController@live',       ['auth', 'role:super_admin,kepala_sekolah']],`n" +
    "    ['GET',  '/arena/{id}/live.json',  'ArenaController@liveData',   ['auth', 'role:super_admin,kepala_sekolah']],`n" +
    "];`n"

$P_NavRegex = "\['/backgrounds',\s+'Latar Halaman',\s+'image',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/arena-pengaturan', 'Arena Perhitungan',   'activity',   ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

$P_CerOld = '<a class="btn btn-sm btn-outline-light" href="<?= e(url(''/results/'' . (int) $r[''id''])) ?>">Lihat Hasil</a>'
$P_CerNew = $P_CerOld + "`n              " + '<a class="btn btn-sm btn-nesta" href="<?= e(url(''/arena/'' . (int) $r[''id''])) ?>">Arena</a>'

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 32  |  Dramatic Election Arena' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 60)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Services\ResultService.php','app\Services\SettingService.php','app\Services\AuditService.php','app\Models\Election.php','app\Models\User.php','app\Helpers\Input.php','app\Views\layouts\stage.php','app\Views\layouts\main.php','app\Views\ceremony\index.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need + '. Pastikan Fase 02 sampai 31 sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }
    $script:mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($script:mysql) {
        $script:my = @('-u', $DbUser, '--default-character-set=utf8mb4')
        if ($DbPass -ne '') { $script:my += ('-p' + $DbPass) }
        $t = Invoke-Native $script:mysql ($script:my + @('-N','-B','-e','SELECT COUNT(*) FROM nesta_evoting.system_settings;'))
        if ($t.Code -eq 0) { Say-Ok 'Database bisa diakses (TIDAK ada perubahan struktur)' } else { Say-Warn 'Database belum bisa diakses. Klik Start All di Laragon.' }
    }

    # ---------------- 2 ----------------
    Show-Step 2 'BACKUP sebelum mengubah apa pun'
    New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null
    $bdir = Join-Path $ProjectRoot 'storage\backups'
    if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Path $bdir -Force | Out-Null }
    $zip = Join-Path $bdir ('kode-sebelum-fase32-' + $Stamp + '.zip')
    try {
        $items = @('app','bootstrap','config','public','routes','database','.env','composer.json') | ForEach-Object { Join-Path $ProjectRoot $_ } | Where-Object { Test-Path $_ }
        Compress-Archive -Path $items -DestinationPath $zip -CompressionLevel Optimal -Force
        Say-Ok ('Zip seluruh kode: ' + $zip)
    } catch { Say-Warn ('Zip kode gagal dibuat: ' + $_.Exception.Message + '. Salinan per file tetap dibuat.') }
    Say-Info ('Salinan file yang diubah akan disimpan di: ' + $script:BackupDir)
    Say-Info 'Skrip pemulihan (RESTORE-FASE32.ps1) dibuat otomatis di folder itu.'
    Say-Info 'Saran: buat juga cadangan database lewat menu Backup di aplikasi.'

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file baru'
    foreach ($d in @('app/Services','app/Controllers','app/Views/arena','public/assets/css','public/assets/js','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'app/Services/ArenaService.php'       $F_ArenaService    'data arena, pengaturan, simulasi'
    Write-Full 'app/Controllers/ArenaController.php' $F_ArenaController 'halaman arena, live (opsional), simulasi, pengaturan'
    Write-Full 'app/Views/arena/show.php'            $V_Show            'tampilan arena'
    Write-Full 'app/Views/arena/index.php'           $V_Index           'menu pengaturan Arena (Super Admin)'
    Write-Full 'public/assets/css/arena.css'         $A_Css             'gaya arena'
    Write-Full 'public/assets/js/arena.js'           $A_Js              'klasemen dinamis, overtake, suspense, grand reveal, final'

    # ---------------- 4 ----------------
    Show-Step 4 'Menambal file yang sudah ada (perubahan kecil)'
    Patch-File 'routes/web.php'               $P_RoutesRegex $P_RoutesNew '7 rute Arena di paling bawah' -Regex -Guard 'ArenaController@index'
    Patch-File 'app/Views/layouts/main.php'   $P_NavRegex    $P_NavNew    'menu "Arena Perhitungan" (Super Admin)' -Regex -Guard "'/arena-pengaturan'"
    Patch-File 'app/Views/ceremony/index.php' $P_CerOld      $P_CerNew    'tombol "Arena" di daftar Pembukaan Hasil' -Guard '/arena/'

    # ---------------- 5 ----------------
    Show-Step 5 'Memeriksa sintaks dan uji layanan'
    if ($php) {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $r = Invoke-Native $php @('-l', $f)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Say-Fail $f; Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase32test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'SET_y DEMO_y PAY_y') { Say-Ok 'Uji layanan berhasil: pengaturan, data simulasi, dan data hasil terbentuk' }
        else { Say-Warn ('Uji layanan belum lolos: ' + $r.Output.Trim()) }
    }
    $node = Find-Tool 'node' @()
    if ($node) {
        $r = Invoke-Native $node @('--check', (Join-Path $ProjectRoot 'public\assets\js\arena.js'))
        if ($r.Code -eq 0) { Say-Ok 'arena.js bebas kesalahan sintaks' } else { Say-Warn ('arena.js bermasalah: ' + $r.Output.Trim()) }
    } else { Say-Info 'Node.js tidak ada; sintaks arena.js akan terlihat saat dibuka di browser (F12 > Console).' }

    # ---------------- 6 ----------------
    Show-Step 6 'Uji Apache dan skrip pemulihan'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/arena-pengaturan','/arena-demo','/arena/1/live','/arena/1/live.json')) {
            $c = Get-HttpStatus ($baseUrl + $pth)
            if ($c -eq 302 -or $c -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') } else { Say-Warn ($pth + ' memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        }
        $c = Get-HttpStatus ($baseUrl + '/arena/999999')
        if ($c -eq 404) { Say-Ok '/arena untuk pemilihan yang tidak ada ditolak (404)' } else { Say-Warn ('/arena/999999 memberi kode ' + $c) }
        foreach ($a in @('/assets/css/arena.css','/assets/js/arena.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.'; $baseUrl = $candidates[0] }

    $rs = New-RestoreScript
    Say-Ok ('Skrip pemulihan dibuat: ' + $rs)

    Write-Host ''
    Show-Box @(
        'FASE 32 SELESAI',
        '',
        'Coba dulu tanpa data asli:',
        '  Super Admin > ikon "Arena Perhitungan" > Buka Simulasi.',
        'Hasil asli: setelah hasil dibuka, tombol "Arena" di menu Pembukaan Hasil',
        '  (atau alamat /arena/{id}).',
        'Arena Live: MATI bawaan, aktifkan per pemilihan (perlu password).',
        '',
        'TIDAK COCOK? Jalankan untuk mengembalikan semuanya:',
        ('  ' + $rs),
        ('Zip seluruh kode : ' + $zip),
        '',
        'Tekan Ctrl+F5 di browser.'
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
    if (Test-Path $script:BackupDir) { Say-Info ('Cadangan ada di: ' + $script:BackupDir) }
    Say-Info 'Salin pesan di atas dan kirim ke saya agar bisa dibantu perbaiki.'
}
finally {
    Write-Host ''
    [void](Read-Host '  Tekan ENTER untuk menutup jendela ini')
}