<#
.SYNOPSIS
    NESTA E-VOTING - Fase 07: Pembukaan Hasil (Result Ceremony)

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 06:
      - Menu "Pembukaan Hasil" khusus Kepala Sekolah
      - Layar upacara: RESULT LOCKED -> PIN -> animasi scan tangan -> countdown -> RESULT OPENED
      - PIN diperiksa di server, dibatasi percobaan salah, semua tercatat di result_openings dan audit
      - Status pemilihan berubah Ditutup -> Hasil dibuka (published) hanya lewat jalur ini
      - Halaman hasil (grafik, persentase, pemenang, deteksi seri), publik sesuai pengaturan pemilihan
      - Hasil TIDAK bisa dibuka bila jumlah suara tidak cocok dengan jumlah pemilih

    TIDAK ADA perubahan struktur database.
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase07-...
    Aman dijalankan berulang kali.
    PENTING: JANGAN jalankan ulang skrip fase sebelumnya setelah ini.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase07-ceremony.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 07' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames    = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN
# =====================================================================
function Pause-Ms { param([int]$Ms) if (-not $NoAnimation) { Start-Sleep -Milliseconds $Ms } }
function Write-Typing { param([string]$Text,[ConsoleColor]$Color='White',[int]$Delay=12)
    foreach ($c in $Text.ToCharArray()) { Write-Host $c -NoNewline -ForegroundColor $Color; Pause-Ms $Delay }
    Write-Host ''
}
function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }

function Show-Banner {
    Clear-Host
    $rows = @(
        ' _   _  _____  ____   _____     _    ',
        '| \ | || ____|/ ___| |_   _|   / \   ',
        '|  \| ||  _|  \___ \   | |    / _ \  ',
        '| |\  || |___  ___) |  | |   / ___ \ ',
        '|_| \_||_____||____/   |_|  /_/   \_\'
    )
    $colors = @('Cyan','Cyan','Blue','Magenta','Magenta')
    Write-Host ''
    for ($i = 0; $i -lt $rows.Count; $i++) { Write-Host ('    ' + $rows[$i]) -ForegroundColor $colors[$i]; Pause-Ms 90 }
    Write-Host ''
    Write-Host '    ' -NoNewline
    Write-Typing 'FASE 07  |  Pembukaan Hasil (Result Ceremony)' 'White' 14
    Write-Host ('    ' + ('=' * 52)) -ForegroundColor DarkGray
    Write-Host ''
}
function Draw-Bar { param([int]$Percent,[string]$Label='')
    $w = 30; $f = [int][math]::Floor($w * $Percent / 100)
    Write-Host "`r  [" -NoNewline -ForegroundColor DarkGray
    Write-Host ($BLOCK * $f) -NoNewline -ForegroundColor Cyan
    Write-Host ($SHADE * ($w - $f)) -NoNewline -ForegroundColor DarkGray
    Write-Host ('] {0,3}%  {1}' -f $Percent, $Label.PadRight(40)) -NoNewline -ForegroundColor White
}
function Move-Bar { param([int]$From,[int]$To,[string]$Label='')
    for ($p = $From; $p -lt $To; $p += 2) { Draw-Bar $p $Label; Pause-Ms 10 }
    Draw-Bar $To $Label; Write-Host ''
}
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}
function Show-Spin { param([string]$Text,[int]$Ms=700)
    if ($NoAnimation) { return }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($sw.ElapsedMilliseconds -lt $Ms) {
        Write-Host ("`r  {0} {1}   " -f $script:Frames[$i % $script:Frames.Count], $Text) -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds 80; $i++
    }
    Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline
}
function Show-Box { param([string[]]$Lines,[ConsoleColor]$Color='Green')
    $w = ($Lines | Measure-Object -Property Length -Maximum).Maximum + 4
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
    foreach ($l in $Lines) { Write-Host ('  |  ' + $l.PadRight($w - 2) + '|') -ForegroundColor $Color }
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
}

# =====================================================================
#  FUNGSI BANTU
# =====================================================================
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
function Mysql-Scalar { param([string]$Sql)
    $r = Invoke-Native $mysql ($my + @('-N','-B','-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
    return $r.Output.Trim()
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase07-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isStub = ($old -match 'Dibuat otomatis oleh installer')
        $isMine = ($old -match 'NESTA-FASE0[2-7]')
        if (-not ($isStub -or $isMine -or $Force)) {
            Write-Host ('  [=] {0}  (sudah Anda ubah sendiri, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak diganti. Gunakan -Force jika ingin diganti (file lama dicadangkan).")
            return
        }
        if (($old -replace "`r`n", "`n") -eq $c) {
            Write-Host ('  [=] {0}  (sudah sama)' -f $Rel) -ForegroundColor DarkGray
            [void]$script:Written.Add($full); return
        }
        if (-not $isStub) { Backup-ProjectFile $full $Rel }
        [System.IO.File]::WriteAllText($full, $c, $enc)
        if ($isStub) {
            Write-Host ('  [+] {0}  (kerangka kosong diisi)' -f $Rel) -ForegroundColor Green
            [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIISI'; Rel = $Rel; Note = $Note })
        }
        else {
            Write-Host ('  [~] {0}  (DIGANTI)' -f $Rel) -ForegroundColor Yellow
            [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIGANTI'; Rel = $Rel; Note = $Note })
        }
    }
    else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host ('  [+] {0}  (baru)' -f $Rel) -ForegroundColor Green
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'BARU'; Rel = $Rel; Note = $Note })
    }
    [void]$script:Written.Add($full)
    Pause-Ms 18
}

function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch 'NESTA-FASE0[2-7]') -and -not $Force) {
        Say-Warn ($Rel + ' sudah Anda ubah sendiri, tidak ditambal. Gunakan -Force untuk memaksa.'); return
    }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if ($text.Contains($newN)) {
        Write-Host ('  [=] {0}  (tambalan sudah terpasang)' -f $Rel) -ForegroundColor DarkGray
        [void]$script:Written.Add($full); return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn ($Rel + ': bagian yang akan diganti ditemukan ' + $ms.Count + ' kali (harus 1). Dilewati, kirim pesan ini ke saya.'); return }
        $m = $ms[0]
        $text = $text.Substring(0, $m.Index) + $newN + $text.Substring($m.Index + $m.Length)
    }
    else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn ($Rel + ': bagian yang akan diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya.'); return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('  [~] {0}  (DITAMBAL)' -f $Rel) -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
    Pause-Ms 18
}

# =====================================================================
#  SERVICE
# =====================================================================

$F_ResultService = @'
<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Category;
use App\Models\Voter;

/** Penghitungan suara. Hanya dipanggil dari halaman hasil yang sudah berstatus "published". */
final class ResultService
{
    public static function tally(int $electionId): array
    {
        $st = db()->prepare('SELECT ballot_option_id, COUNT(*) AS c FROM votes WHERE election_id = :e GROUP BY ballot_option_id');
        $st->execute(['e' => $electionId]);
        $counts = [];
        foreach ($st->fetchAll() as $r) {
            $counts[(int) $r['ballot_option_id']] = (int) $r['c'];
        }

        $options = Candidate::options($electionId);
        $cats = [];
        foreach (Category::forElection($electionId) as $c) {
            $cid  = (int) $c['id'];
            $rows = [];
            $total = 0;
            $max = 0;
            foreach ($options as $o) {
                if ((int) $o['category_id'] !== $cid || (int) $o['is_active'] !== 1) {
                    continue;
                }
                $n = $counts[(int) $o['id']] ?? 0;
                $total += $n;
                $max = max($max, $n);
                $rows[] = [
                    'id'      => (int) $o['id'],
                    'number'  => (int) $o['ballot_number'],
                    'name'    => (string) $o['option_name'],
                    'votes'   => $n,
                    'members' => $o['members'],
                ];
            }
            foreach ($rows as &$r) {
                $r['pct']    = $total > 0 ? round($r['votes'] / $total * 100, 1) : 0.0;
                $r['winner'] = $max > 0 && $r['votes'] === $max;
            }
            unset($r);
            usort($rows, static fn($a, $b) => [$b['votes'], $a['number']] <=> [$a['votes'], $b['number']]);

            $winnerNames = [];
            foreach ($rows as $r) {
                if ($r['winner']) {
                    $winnerNames[] = $r['name'];
                }
            }
            $cats[] = [
                'id'           => $cid,
                'name'         => (string) $c['category_name'],
                'total'        => $total,
                'options'      => $rows,
                'winner_names' => $winnerNames,
                'tie'          => count($winnerNames) > 1,
            ];
        }

        $stats  = Voter::electionStats($electionId);
        $active = (int) $stats['active_total'];
        $voted  = (int) $stats['voted'];
        return [
            'categories' => $cats,
            'voted'      => $voted,
            'active'     => $active,
            'pct'        => $active > 0 ? min(100.0, round($voted / $active * 100, 1)) : 0.0,
        ];
    }

    public static function openedAt(int $electionId): ?string
    {
        $st = db()->prepare("SELECT opened_at FROM result_openings WHERE election_id = :e AND status = 'success' ORDER BY id DESC LIMIT 1");
        $st->execute(['e' => $electionId]);
        $v = $st->fetchColumn();
        return $v === false ? null : (string) $v;
    }

    /** Foto calon boleh dilihat publik hanya jika pemilihannya sudah dibuka dan hasilnya diatur publik. */
    public static function photoIsPublic(string $photo): bool
    {
        $st = db()->prepare(
            "SELECT 1 FROM candidate_members m
             JOIN ballot_options b ON b.id = m.ballot_option_id
             JOIN elections e ON e.id = b.election_id
             LEFT JOIN election_settings s ON s.election_id = e.id
             WHERE m.photo = :p AND e.status = 'published' AND COALESCE(s.result_public, 1) = 1 LIMIT 1"
        );
        $st->execute(['p' => $photo]);
        return (bool) $st->fetchColumn();
    }
}
'@

$F_CeremonyService = @'
<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Services;

/**
 * Aturan pembukaan hasil:
 *  1. PIN Kepala Sekolah benar  -> sesi "armed" (berlaku 5 menit, hanya untuk satu pemilihan)
 *  2. Setelah animasi + countdown, browser meminta "open"
 *  3. Server memeriksa armed + status Ditutup + jumlah suara cocok, lalu mengubah status ke published
 * Hasil tidak pernah dikirim sebelum langkah 3 berhasil.
 */
final class CeremonyService
{
    private const ARM_SECONDS = 300;

    public static function listForCeremony(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.status, e.end_at,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id WHERE ev.election_id = e.id) AS voted,
                  (SELECT MAX(r.opened_at) FROM result_openings r WHERE r.election_id = e.id AND r.status = 'success') AS opened_at
                FROM elections e WHERE e.status IN ('active', 'closed', 'published')
                ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
    }

    // ------------------------------------------------------------------
    //  Pembatas percobaan PIN salah
    // ------------------------------------------------------------------

    private static function ident(int $uid): string
    {
        return 'ks' . $uid;
    }

    public static function maxAttempts(): int
    {
        return max(1, (int) config('security.pin_max_attempts', 5));
    }

    public static function lockMinutes(): int
    {
        return max(1, (int) config('security.lockout_minutes', 15));
    }

    public static function failures(int $uid): int
    {
        $mins = self::lockMinutes();
        $st = db()->prepare(
            "SELECT COUNT(*) FROM login_attempts
             WHERE identifier = :i AND attempt_type = 'pin' AND success = 0 AND created_at > (NOW() - INTERVAL {$mins} MINUTE)"
        );
        $st->execute(['i' => self::ident($uid)]);
        return (int) $st->fetchColumn();
    }

    public static function isLocked(int $uid): bool
    {
        return self::failures($uid) >= self::maxAttempts();
    }

    public static function attemptsLeft(int $uid): int
    {
        return max(0, self::maxAttempts() - self::failures($uid));
    }

    public static function recordFailure(int $uid): void
    {
        $st = db()->prepare("INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES (:i, 'pin', :ip, 0)");
        $st->execute(['i' => self::ident($uid), 'ip' => client_ip()]);
    }

    public static function clearFailures(int $uid): void
    {
        $st = db()->prepare("DELETE FROM login_attempts WHERE identifier = :i AND attempt_type = 'pin' AND success = 0");
        $st->execute(['i' => self::ident($uid)]);
    }

    // ------------------------------------------------------------------
    //  Catatan pembukaan (result_openings)
    // ------------------------------------------------------------------

    public static function logOpening(int $electionId, int $uid, string $status, string $note): void
    {
        try {
            $st = db()->prepare(
                'INSERT INTO result_openings (election_id, authorized_by, opened_at, ip_address, status, note)
                 VALUES (:e, :u, NOW(), :ip, :s, :n)'
            );
            $st->execute(['e' => $electionId, 'u' => $uid, 'ip' => client_ip(), 's' => $status, 'n' => substr($note, 0, 255)]);
        } catch (\Throwable $e) {
            error_log('[ceremony-log] ' . $e->getMessage());
        }
    }

    // ------------------------------------------------------------------
    //  Otorisasi sementara di session
    // ------------------------------------------------------------------

    public static function arm(int $electionId, int $uid): void
    {
        $_SESSION['_ceremony'] = ['eid' => $electionId, 'uid' => $uid, 'at' => time()];
    }

    public static function isArmed(int $electionId, int $uid): bool
    {
        $a = $_SESSION['_ceremony'] ?? null;
        return is_array($a)
            && (int) ($a['eid'] ?? 0) === $electionId
            && (int) ($a['uid'] ?? 0) === $uid
            && (time() - (int) ($a['at'] ?? 0)) <= self::ARM_SECONDS;
    }

    public static function disarm(): void
    {
        unset($_SESSION['_ceremony']);
    }

    // ------------------------------------------------------------------
    //  Membuka hasil
    // ------------------------------------------------------------------

    /** @return string|null pesan kesalahan, atau null jika hasil berhasil dibuka */
    public static function publish(int $electionId, int $uid): ?string
    {
        $ov = MonitorService::overview($electionId);
        if (!$ov['consistent']) {
            return 'Jumlah suara tidak cocok dengan jumlah pemilih. Hasil tidak dapat dibuka. Hubungi panitia.';
        }

        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("UPDATE elections SET status = 'published' WHERE id = :id AND status = 'closed'");
            $st->execute(['id' => $electionId]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Status pemilihan sudah berubah. Muat ulang halaman.';
            }
            $pdo->prepare(
                "INSERT INTO result_openings (election_id, authorized_by, opened_at, ip_address, status, note)
                 VALUES (:e, :u, NOW(), :ip, 'success', :n)"
            )->execute(['e' => $electionId, 'u' => $uid, 'ip' => client_ip(), 'n' => 'Hasil dibuka setelah PIN Kepala Sekolah']);
            $pdo->commit();
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[ceremony] ' . $e->getMessage());
            return 'Hasil gagal dibuka. Coba lagi.';
        }
        self::disarm();
        return null;
    }
}
'@

# =====================================================================
#  CONTROLLER
# =====================================================================

$F_CeremonyController = @'
<?php
// NESTA-FASE07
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

    /** Langkah 1: periksa PIN. Mengembalikan JSON. */
    public function authorize(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];

        if ($e['status'] !== 'closed') {
            $this->json(['ok' => false, 'message' => 'Pemilihan belum ditutup atau hasilnya sudah dibuka.'], 409);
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
            CeremonyService::logOpening($eid, $uid, 'failed', 'PIN salah');
            AuditService::log('result_pin_failed', 'election', (string) $eid, 'PIN pembukaan hasil salah di ' . $e['election_code']);
            $left = CeremonyService::attemptsLeft($uid);
            $msg = $left > 0
                ? 'PIN salah. Sisa percobaan: ' . $left . '.'
                : 'PIN salah. Terkunci ' . CeremonyService::lockMinutes() . ' menit.';
            $this->json(['ok' => false, 'message' => $msg], 401);
        }

        $ov = MonitorService::overview($eid);
        if (!$ov['consistent']) {
            CeremonyService::logOpening($eid, $uid, 'failed', 'Jumlah suara tidak cocok dengan jumlah pemilih');
            AuditService::log('result_blocked', 'election', (string) $eid, 'Pembukaan hasil diblokir: jumlah suara tidak konsisten');
            $this->json(['ok' => false, 'message' => 'Jumlah suara tidak cocok dengan jumlah pemilih. Hasil tidak dapat dibuka. Hubungi panitia.'], 409);
        }

        CeremonyService::clearFailures($uid);
        CeremonyService::arm($eid, $uid);
        AuditService::log('result_authorized', 'election', (string) $eid, 'PIN benar, otorisasi pembukaan hasil ' . $e['election_code']);
        $this->json(['ok' => true, 'countdown' => (int) Election::settings($eid)['countdown_seconds']]);
    }

    /** Langkah 2: setelah countdown, buka hasil. Mengembalikan JSON. */
    public function open(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];

        if (!CeremonyService::isArmed($eid, $uid)) {
            $this->json(['ok' => false, 'message' => 'Otorisasi sudah berakhir. Ulangi dari awal.'], 403);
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

$F_ResultController = @'
<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\ResultService;

/**
 * Halaman hasil. Perolehan suara HANYA dihitung dan dikirim jika status pemilihan = published.
 * Publik boleh melihat bila pengaturan "hasil publik" aktif; pengguna panel yang login selalu boleh.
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
        View::render('results/show', $data, $user !== null ? 'main' : 'vote');
    }
}
'@

$F_MediaController = @'
<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Controllers;

use App\Services\ResultService;
use App\Services\UploadService;

/**
 * Menampilkan foto calon dari storage (tidak bisa dibuka langsung).
 * Boleh dibuka oleh: admin yang login, pemilih yang sedang punya sesi memilih,
 * atau siapa saja jika pemilihannya sudah dibuka hasilnya dan diatur publik (Fase 07).
 */
final class MediaController
{
    public function show(string $name): void
    {
        $isAdmin = auth_user() !== null;
        $isVoter = is_array($_SESSION['voter'] ?? null) && !empty($_SESSION['voter']['ev_id']);
        if (!UploadService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        if (!$isAdmin && !$isVoter && !ResultService::photoIsPublic($name)) {
            abort(403, 'Akses ditolak.');
        }
        $file = UploadService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();   // supaya banyak foto bisa dimuat bersamaan
        header('Content-Type: image/jpeg');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}
'@

# =====================================================================
#  TAMPILAN
# =====================================================================

$V_LayoutStage = @'
<?php // NESTA-FASE07 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Pembukaan Hasil') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/ceremony.css')) ?>" rel="stylesheet">
</head>
<body class="stage-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/ceremony.js')) ?>"></script>
</body>
</html>
'@

$V_CeremonyIndex = @'
<?php // NESTA-FASE07 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Pembukaan Hasil</h2>
  <p class="text-secondary mb-0">Hasil hanya dapat dibuka oleh Kepala Sekolah dengan PIN rahasia, setelah pemilihan ditutup oleh panitia.</p>
</div>

<?php if (!$hasPin): ?>
  <div class="alert alert-warning" role="alert">
    Anda belum membuat PIN rahasia. <a class="alert-link" href="<?= e(url('/pin')) ?>">Buat PIN sekarang</a>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Suara masuk</th><th>Dibuka</th><th></th></tr></thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan yang berlangsung, ditutup, atau dibuka hasilnya.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?></td>
          <td class="small text-secondary"><?= $r['opened_at'] ? e(date('d/m/Y H:i', strtotime((string) $r['opened_at']))) : '-' ?></td>
          <td class="text-end">
            <?php if ($r['status'] === 'closed'): ?>
              <a class="btn btn-sm btn-nesta<?= $hasPin ? '' : ' disabled' ?>" href="<?= e(url('/ceremony/' . (int) $r['id'])) ?>">Buka Hasil</a>
            <?php elseif ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . (int) $r['id'])) ?>">Lihat Hasil</a>
            <?php else: ?>
              <span class="small text-secondary">Masih berlangsung. Minta panitia menutup pemilihan.</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_CeremonyStage = @'
<?php // NESTA-FASE07
$id = (int) $e['id'];
?>
<div id="stage" class="stage"
     data-authorize-url="<?= e(url('/ceremony/' . $id . '/authorize')) ?>"
     data-open-url="<?= e(url('/ceremony/' . $id . '/open')) ?>"
     data-countdown="<?= (int) $settings['countdown_seconds'] ?>"
     data-sound="<?= (int) $settings['enable_scan_sound'] ?>"
     data-music="<?= (int) $settings['enable_music'] ?>"
     data-effects="<?= (int) $settings['enable_effects'] ?>"
     data-fullscreen="<?= (int) $settings['fullscreen_mode'] ?>"
     data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>">
  <div class="stage-bg"></div>
  <header class="stage-top">
    <div class="stage-brand"><span class="brand-dot">N</span> NESTA E-VOTING</div>
    <div class="stage-tools">
      <button type="button" class="btn btn-sm btn-outline-light" id="btn-full">Layar penuh</button>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/ceremony')) ?>">Keluar</a>
    </div>
  </header>

  <main class="stage-main">
    <div class="stage-kicker">OFFICIAL RESULT</div>
    <h1 class="stage-election"><?= e($e['election_name']) ?></h1>

    <section class="panel" data-panel="locked">
      <div class="lock-ring">
        <svg class="lock-svg" viewBox="0 0 64 64" aria-hidden="true">
          <rect x="14" y="28" width="36" height="28" rx="6"/>
          <path d="M22 28v-8a10 10 0 0 1 20 0v8" fill="none"/>
        </svg>
      </div>
      <div class="stage-state">RESULT LOCKED</div>
      <p class="stage-sub">Menunggu otorisasi Kepala Sekolah</p>
      <form id="pin-form" class="pin-form" method="post" action="<?= e(url('/ceremony/' . $id . '/authorize')) ?>" novalidate autocomplete="off">
        <?= csrf_field() ?>
        <label for="pin" class="visually-hidden">PIN rahasia</label>
        <input id="pin" name="pin" type="password" inputmode="numeric" pattern="[0-9]*" maxlength="6"
               class="pin-input" placeholder="PIN 6 angka" autocomplete="off" autofocus>
        <button type="submit" id="btn-auth" class="btn btn-nesta btn-lg">Otorisasi</button>
        <div id="pin-error" class="pin-error" role="alert" hidden></div>
      </form>
    </section>

    <section class="panel" data-panel="scan" hidden>
      <div class="stage-state scanning">HAND SCAN</div>
      <div class="hand-wrap">
        <svg class="hand-svg" viewBox="0 0 200 260" aria-hidden="true">
          <rect class="hp" x="54" y="118" width="94" height="120" rx="34"/>
          <rect class="hp" x="54" y="52" width="18" height="100" rx="9"/>
          <rect class="hp" x="76" y="30" width="18" height="120" rx="9"/>
          <rect class="hp" x="98" y="24" width="18" height="126" rx="9"/>
          <rect class="hp" x="120" y="44" width="18" height="110" rx="9"/>
          <rect class="hp" x="14" y="128" width="18" height="84" rx="9" transform="rotate(-38 23 170)"/>
        </svg>
        <div class="scan-line"></div>
      </div>
      <p id="scan-text" class="stage-sub">Memindai identitas...</p>
    </section>

    <section class="panel" data-panel="count" hidden>
      <div id="count-label" class="count-label">PEMBUKAAN HASIL DALAM</div>
      <div id="count-num" class="count-num">10</div>
    </section>

    <section class="panel" data-panel="open" hidden>
      <div class="stage-state open">RESULT OPENED</div>
      <p class="stage-sub">Hasil pemilihan resmi ditampilkan...</p>
    </section>

    <section class="panel" data-panel="fail" hidden>
      <div class="stage-state fail">GAGAL</div>
      <p id="fail-text" class="stage-sub"></p>
      <a class="btn btn-nesta" href="<?= e(url('/ceremony/' . $id)) ?>">Ulangi</a>
    </section>
  </main>
</div>
'@

$V_ResultsShow = @'
<?php // NESTA-FASE07
$id = (int) $e['id'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/results.css')) ?>">

<?php if ($backUrl !== ''): ?>
  <div class="mb-3"><a class="small" href="<?= e(url($backUrl)) ?>">&larr; Kembali</a></div>
<?php endif; ?>

<?php if ($locked): ?>
  <section class="glass res-head text-center">
    <div class="res-kicker">HASIL TERKUNCI</div>
    <h1 class="h4 mb-2"><?= e($e['election_name']) ?></h1>
    <p class="text-secondary mb-0">Hasil belum dibuka. Hasil hanya dibuka oleh Kepala Sekolah setelah pemilihan ditutup.</p>
  </section>
<?php else: ?>
<div id="results" data-animate="<?= $animate ? '1' : '0' ?>" data-effects="<?= (int) $settings['enable_effects'] ?>">
  <div id="confetti" class="confetti-layer" aria-hidden="true"></div>

  <section class="glass res-head">
    <div class="res-kicker">HASIL RESMI</div>
    <h1 class="h3 mb-1"><?= e($e['election_name']) ?></h1>
    <div class="text-secondary small">
      Dibuka <?= $opened ? e(date('d/m/Y H:i', strtotime($opened))) : '-' ?> &middot;
      <?= (int) $t['voted'] ?> dari <?= (int) $t['active'] ?> pemilih ikut memilih (<?= e((string) $t['pct']) ?>%)
    </div>
  </section>

  <?php foreach ($t['categories'] as $c): ?>
    <?php
    $chart = ['labels' => [], 'votes' => [], 'winners' => []];
    foreach ($c['options'] as $o) {
        $chart['labels'][]  = 'No. ' . $o['number'] . ' ' . $o['name'];
        $chart['votes'][]   = $o['votes'];
        $chart['winners'][] = $o['winner'];
    }
    ?>
    <section class="glass res-cat">
      <div class="d-flex flex-wrap justify-content-between align-items-baseline gap-2 mb-3">
        <h2 class="h4 mb-0"><?= e($c['name']) ?></h2>
        <span class="small text-secondary"><?= (int) $c['total'] ?> suara sah</span>
      </div>

      <?php if ($c['total'] === 0): ?>
        <div class="winner-banner none">Belum ada suara masuk di kategori ini.</div>
      <?php elseif ($c['tie']): ?>
        <div class="winner-banner tie"><div class="wb-label">SERI</div><div class="wb-name"><?= e(implode(' / ', $c['winner_names'])) ?></div></div>
      <?php else: ?>
        <div class="winner-banner"><div class="wb-label">PEMENANG</div><div class="wb-name"><?= e($c['winner_names'][0]) ?></div></div>
      <?php endif; ?>

      <div class="chart-box"><canvas class="result-chart" data-chart="<?= e((string) json_encode($chart, JSON_UNESCAPED_UNICODE)) ?>" aria-label="Grafik perolehan suara <?= e($c['name']) ?>"></canvas></div>

      <div class="table-responsive">
        <table class="table table-nesta align-middle mb-0">
          <thead><tr><th>No.</th><th>Calon</th><th class="text-end">Suara</th><th class="res-col-bar">Persentase</th></tr></thead>
          <tbody>
          <?php foreach ($c['options'] as $o): ?>
            <tr class="<?= $o['winner'] ? 'res-win' : '' ?>">
              <td><span class="ballot-no ballot-no-sm"><?= (int) $o['number'] ?></span></td>
              <td>
                <div class="d-flex align-items-center gap-2">
                  <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
                    <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
                    <?php if (!empty($m['photo'])): ?>
                      <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="" width="40" height="40">
                    <?php endif; ?>
                  <?php endforeach; ?>
                  <span><?= e($o['name']) ?></span>
                </div>
              </td>
              <td class="text-end fw-semibold"><span data-count="<?= (int) $o['votes'] ?>"><?= (int) $o['votes'] ?></span></td>
              <td class="res-col-bar">
                <progress class="res-bar" max="100" value="<?= e((string) $o['pct']) ?>" data-value="<?= e((string) $o['pct']) ?>"></progress>
                <span class="small text-secondary"><?= e((string) $o['pct']) ?>%</span>
              </td>
            </tr>
          <?php endforeach; ?>
          </tbody>
        </table>
      </div>
    </section>
  <?php endforeach; ?>

  <p class="small text-secondary mt-3 mb-0">Suara bersifat rahasia: sistem tidak menyimpan siapa memilih siapa.</p>
</div>

<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.3/dist/chart.umd.min.js"></script>
<script src="<?= e(url('/assets/js/results.js')) ?>"></script>
<?php endif; ?>
'@

# =====================================================================
#  CSS DAN JAVASCRIPT
# =====================================================================

$A_CeremonyCss = @'
/* NESTA-FASE07 - layar pembukaan hasil. Tanpa style="" di HTML karena diblokir CSP. */
[hidden] { display: none !important; }
.stage-body { margin: 0; min-height: 100vh; background: #050816; color: #e8ecf7; overflow: hidden; }
.stage { position: relative; min-height: 100vh; display: flex; flex-direction: column; overflow: hidden; }
.stage-bg {
  position: absolute; inset: 0;
  background: radial-gradient(circle at 50% 35%, rgba(37, 99, 235, .35), transparent 55%),
              radial-gradient(circle at 85% 95%, rgba(124, 58, 237, .30), transparent 45%);
}
.stage.fx .stage-bg { animation: bgpulse 6s ease-in-out infinite; }
@keyframes bgpulse { 0%, 100% { opacity: .65; } 50% { opacity: 1; } }

.stage-top { position: relative; z-index: 2; display: flex; justify-content: space-between; align-items: center; padding: 14px 20px; }
.stage-brand { display: flex; align-items: center; gap: .6rem; font-weight: 700; letter-spacing: .05em; }
.stage-tools { display: flex; gap: 8px; }
.stage-main {
  position: relative; z-index: 2; flex: 1; display: flex; flex-direction: column; align-items: center;
  justify-content: center; text-align: center; padding: 10px 20px 48px;
}
.stage-kicker { letter-spacing: .5em; font-size: .85rem; color: #7dd3fc; }
.stage-election { font-size: clamp(1.2rem, 3vw, 2rem); font-weight: 800; margin: 8px 0 26px; }
.panel { display: flex; flex-direction: column; align-items: center; gap: 16px; width: 100%; max-width: 560px; }

.lock-ring {
  width: 120px; height: 120px; border-radius: 50%; display: grid; place-items: center;
  border: 2px solid rgba(56, 189, 248, .6); background: rgba(56, 189, 248, .08);
}
.stage.fx .lock-ring { animation: ringpulse 2.4s ease-out infinite; }
@keyframes ringpulse {
  0% { box-shadow: 0 0 0 0 rgba(56, 189, 248, .5); }
  70% { box-shadow: 0 0 0 28px rgba(56, 189, 248, 0); }
  100% { box-shadow: 0 0 0 0 rgba(56, 189, 248, 0); }
}
.lock-svg { width: 64px; height: 64px; fill: rgba(56, 189, 248, .2); stroke: #38bdf8; stroke-width: 3; stroke-linecap: round; }

.stage-state { font-size: clamp(1.8rem, 5vw, 3.2rem); font-weight: 900; letter-spacing: .12em; }
.stage-state.scanning { color: #67e8f9; }
.stage-state.open { color: #34d399; text-shadow: 0 0 30px rgba(52, 211, 153, .6); animation: pop .7s ease-out; }
.stage-state.fail { color: #f87171; }
.stage-sub { color: #9aa7c7; margin: 0; }

.pin-form { display: flex; flex-direction: column; align-items: center; gap: 14px; width: 100%; }
.pin-input {
  width: 100%; max-width: 320px; text-align: center; letter-spacing: .6em; font-size: 1.6rem; padding: 10px 12px;
  border-radius: 14px; background: rgba(255, 255, 255, .07); border: 1px solid rgba(255, 255, 255, .22); color: #fff;
}
.pin-input:focus { outline: none; border-color: #38bdf8; box-shadow: 0 0 0 .2rem rgba(56, 189, 248, .25); }
.pin-error { color: #fca5a5; font-weight: 600; }
.pin-error.shake { animation: shake .45s ease; }
@keyframes shake { 0%, 100% { transform: translateX(0); } 20%, 60% { transform: translateX(-7px); } 40%, 80% { transform: translateX(7px); } }

.hand-wrap { position: relative; width: 220px; height: 286px; }
.hand-svg { width: 100%; height: 100%; }
.hand-svg .hp { fill: rgba(56, 189, 248, .12); stroke: #38bdf8; stroke-width: 3; }
.stage.fx .hand-svg { filter: drop-shadow(0 0 14px rgba(56, 189, 248, .7)); }
.scan-line {
  position: absolute; left: -12px; right: -12px; top: 0; height: 4px; border-radius: 4px;
  background: linear-gradient(90deg, transparent, #67e8f9, transparent);
  box-shadow: 0 0 18px 6px rgba(103, 232, 249, .7);
  animation: scan 1.7s ease-in-out infinite alternate;
}
@keyframes scan { from { top: 0; } to { top: calc(100% - 4px); } }

.count-label { letter-spacing: .3em; color: #7dd3fc; font-size: .95rem; }
.count-num {
  font-size: clamp(6rem, 22vw, 14rem); font-weight: 900; line-height: 1;
  background: linear-gradient(135deg, #38bdf8, #a78bfa); -webkit-background-clip: text; background-clip: text; color: transparent;
}
.count-num.tick { animation: tick .9s ease-out; }
@keyframes tick { 0% { transform: scale(1.35); opacity: .3; } 100% { transform: scale(1); opacity: 1; } }
@keyframes pop { 0% { transform: scale(.6); opacity: 0; } 100% { transform: scale(1); opacity: 1; } }

@media (prefers-reduced-motion: reduce) {
  .stage *, .stage *::before, .stage *::after { animation: none !important; }
}
'@

$A_ResultsCss = @'
/* NESTA-FASE07 - halaman hasil */
.res-head { padding: 22px 24px; margin-bottom: 20px; }
.res-kicker { letter-spacing: .35em; font-size: .8rem; color: #7dd3fc; margin-bottom: 6px; }
.res-cat { padding: 20px 22px; margin-bottom: 22px; }
.res-col-bar { min-width: 180px; }
.res-win td { background: rgba(52, 211, 153, .08); }
.ballot-no-sm { width: 34px; height: 34px; flex-basis: 34px; font-size: 1rem; border-radius: 10px; }

.winner-banner {
  text-align: center; padding: 16px; margin-bottom: 16px; border-radius: 16px;
  background: rgba(52, 211, 153, .12); border: 1px solid rgba(52, 211, 153, .5);
  animation: wbpop .8s ease-out both;
}
.winner-banner.tie { background: rgba(250, 204, 21, .12); border-color: rgba(250, 204, 21, .5); }
.winner-banner.none { background: rgba(255, 255, 255, .05); border-color: rgba(255, 255, 255, .15); color: #9aa7c7; }
.wb-label { letter-spacing: .35em; font-size: .8rem; color: #6ee7b7; }
.winner-banner.tie .wb-label { color: #fde68a; }
.wb-name { font-size: clamp(1.2rem, 3vw, 1.9rem); font-weight: 800; }
@keyframes wbpop { 0% { transform: scale(.85); opacity: 0; } 100% { transform: scale(1); opacity: 1; } }

.chart-box { position: relative; height: 260px; margin-bottom: 16px; }

progress.res-bar {
  width: 100%; max-width: 220px; height: 12px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .1); appearance: none; -webkit-appearance: none; vertical-align: middle;
}
progress.res-bar::-webkit-progress-bar { background: rgba(255, 255, 255, .1); }
progress.res-bar::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.res-bar::-moz-progress-bar { background: #34d399; border-radius: 99px; }

.confetti-layer { position: fixed; inset: 0; pointer-events: none; overflow: hidden; z-index: 50; }
.confetti { position: absolute; top: -16px; width: 10px; height: 16px; opacity: .9; animation: fall linear forwards; }
@keyframes fall { to { transform: translateY(110vh) rotate(720deg); } }
@media (prefers-reduced-motion: reduce) { .confetti, .winner-banner { animation: none !important; } }
'@

$A_CeremonyJs = @'
// NESTA-FASE07
document.addEventListener('DOMContentLoaded', function () {
  var stage = document.getElementById('stage');
  if (!stage) { return; }
  var d = stage.dataset;
  var sound = d.sound === '1', music = d.music === '1', effects = d.effects === '1';
  var seconds = parseInt(d.countdown, 10) || 10;
  if (effects) { stage.classList.add('fx'); }

  var panels = {};
  stage.querySelectorAll('[data-panel]').forEach(function (p) { panels[p.getAttribute('data-panel')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }

  var form = document.getElementById('pin-form');
  var input = document.getElementById('pin');
  var btn = document.getElementById('btn-auth');
  var errBox = document.getElementById('pin-error');
  var scanText = document.getElementById('scan-text');
  var num = document.getElementById('count-num');
  var label = document.getElementById('count-label');
  var failText = document.getElementById('fail-text');
  var token = form.elements['_token'].value;

  // ---- Suara (dibuat dengan WebAudio, tanpa berkas) ----
  var ctx = null;
  function audio() {
    if (!ctx) {
      var C = window.AudioContext || window.webkitAudioContext;
      if (C) { try { ctx = new C(); } catch (e) { ctx = null; } }
    }
    return ctx;
  }
  function beep(freq, dur, vol) {
    if (!sound) { return; }
    var c = audio();
    if (!c) { return; }
    try {
      var o = c.createOscillator(), g = c.createGain();
      o.type = 'sine';
      o.frequency.value = freq;
      g.gain.setValueAtTime(vol || 0.08, c.currentTime);
      g.gain.exponentialRampToValueAtTime(0.0001, c.currentTime + dur);
      o.connect(g);
      g.connect(c.destination);
      o.start();
      o.stop(c.currentTime + dur);
    } catch (e) { /* abaikan */ }
  }
  function startMusic() {
    if (!music) { return; }
    try {
      var a = new Audio(d.musicSrc);
      a.loop = true;
      a.volume = 0.5;
      var p = a.play();
      if (p && p.catch) { p.catch(function () {}); }
    } catch (e) { /* berkas musik opsional */ }
  }

  // ---- Layar penuh ----
  var fsBtn = document.getElementById('btn-full');
  if (d.fullscreen === '1') { fsBtn.classList.remove('btn-outline-light'); fsBtn.classList.add('btn-nesta'); }
  fsBtn.addEventListener('click', function () {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  });

  // ---- Kirim ke server ----
  function post(url, fd) {
    return fetch(url, { method: 'POST', body: fd, credentials: 'same-origin', headers: { 'Accept': 'application/json' } })
      .then(function (r) { return r.json().then(function (j) { return { status: r.status, data: j }; }); });
  }
  function showError(msg) {
    errBox.textContent = msg;
    errBox.hidden = false;
    errBox.classList.remove('shake');
    void errBox.offsetWidth;
    errBox.classList.add('shake');
  }
  function resetButton() { btn.disabled = false; btn.textContent = 'Otorisasi'; }
  function fail(msg) { failText.textContent = msg; show('fail'); }

  form.addEventListener('submit', function (ev) {
    ev.preventDefault();
    errBox.hidden = true;
    var pin = input.value.trim();
    if (!/^\d{6}$/.test(pin)) { showError('PIN harus 6 angka.'); return; }
    audio();
    btn.disabled = true;
    btn.textContent = 'Memeriksa...';
    post(d.authorizeUrl, new FormData(form)).then(function (res) {
      if (res.data && res.data.ok) {
        input.value = '';
        if (res.data.countdown) { seconds = parseInt(res.data.countdown, 10) || seconds; }
        startMusic();
        runScan();
      } else {
        resetButton();
        input.value = '';
        showError((res.data && res.data.message) || 'Otorisasi gagal.');
      }
    }).catch(function () {
      resetButton();
      showError('Sesi berakhir atau koneksi bermasalah. Muat ulang halaman.');
    });
  });

  // ---- Urutan upacara ----
  function runScan() {
    show('scan');
    scanText.textContent = 'Memindai identitas...';
    beep(440, 0.25); setTimeout(function () { beep(520, 0.25); }, 600); setTimeout(function () { beep(620, 0.25); }, 1200);
    setTimeout(function () {
      scanText.textContent = 'Identitas terverifikasi';
      beep(880, 0.5, 0.1);
    }, 3200);
    setTimeout(runCount, 4600);
  }

  function runCount() {
    show('count');
    var n = seconds;
    num.textContent = n;
    function bump() { num.classList.remove('tick'); void num.offsetWidth; num.classList.add('tick'); }
    bump();
    beep(660, 0.15);
    var timer = setInterval(function () {
      n--;
      num.textContent = n;
      bump();
      if (n > 0) { beep(660, 0.15); return; }
      clearInterval(timer);
      beep(990, 0.6, 0.12);
      label.textContent = 'MEMBUKA HASIL...';
      openResult();
    }, 1000);
  }

  function openResult() {
    var fd = new FormData();
    fd.append('_token', token);
    post(d.openUrl, fd).then(function (res) {
      if (res.data && res.data.ok) {
        show('open');
        beep(523, 0.4, 0.1); setTimeout(function () { beep(659, 0.4, 0.1); }, 250); setTimeout(function () { beep(784, 0.7, 0.1); }, 500);
        setTimeout(function () { window.location.href = res.data.url; }, 2400);
      } else {
        fail((res.data && res.data.message) || 'Hasil gagal dibuka.');
      }
    }).catch(function () { fail('Koneksi bermasalah saat membuka hasil. Ulangi dari awal.'); });
  }
});
'@

$A_ResultsJs = @'
// NESTA-FASE07
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('results');
  if (!root) { return; }
  var animate = root.getAttribute('data-animate') === '1';
  var fx = root.getAttribute('data-effects') === '1';

  function ease(k) { return 1 - Math.pow(1 - k, 3); }
  function tween(ms, fn) {
    var t0 = null;
    function step(ts) {
      if (t0 === null) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / ms);
      fn(ease(k));
      if (k < 1) { requestAnimationFrame(step); }
    }
    requestAnimationFrame(step);
  }

  if (animate) {
    root.querySelectorAll('progress[data-value]').forEach(function (p) {
      var target = parseFloat(p.getAttribute('data-value')) || 0;
      p.value = 0;
      tween(1600, function (k) { p.value = target * k; });
    });
    root.querySelectorAll('[data-count]').forEach(function (el) {
      var target = parseInt(el.getAttribute('data-count'), 10) || 0;
      tween(1600, function (k) { el.textContent = Math.round(target * k); });
    });
  }

  // Grafik batang (Chart.js dari CDN; jika gagal dimuat, tabel tetap tampil)
  if (window.Chart) {
    window.Chart.defaults.color = '#cbd5e1';
    root.querySelectorAll('canvas[data-chart]').forEach(function (cv) {
      var data;
      try { data = JSON.parse(cv.getAttribute('data-chart')); } catch (e) { return; }
      var colors = data.winners.map(function (w) { return w ? '#34d399' : '#38bdf8'; });
      new window.Chart(cv, {
        type: 'bar',
        data: { labels: data.labels, datasets: [{ data: data.votes, backgroundColor: colors, borderRadius: 8 }] },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          animation: animate ? { duration: 1800 } : false,
          plugins: { legend: { display: false } },
          scales: {
            y: { beginAtZero: true, ticks: { precision: 0 }, grid: { color: 'rgba(255,255,255,.08)' } },
            x: { grid: { display: false } }
          }
        }
      });
    });
  }

  // Konfeti (hanya saat pembukaan resmi dan efek aktif)
  if (animate && fx) {
    var layer = document.getElementById('confetti');
    var palette = ['#38bdf8', '#34d399', '#a78bfa', '#facc15', '#f472b6'];
    for (var i = 0; i < 70; i++) {
      var c = document.createElement('div');
      c.className = 'confetti';
      c.style.left = (Math.random() * 100) + '%';
      c.style.backgroundColor = palette[i % palette.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's';
      c.style.animationDelay = (Math.random() * 1.5) + 's';
      layer.appendChild(c);
    }
    setTimeout(function () { layer.textContent = ''; }, 8000);
  }
});
'@

# =====================================================================
#  UJI (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_CeremonyTest = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $t = App\Services\ResultService::tally(0);
    $l = App\Services\CeremonyService::isLocked(0);
    $p = App\Services\ResultService::photoIsPublic(str_repeat('0', 32) . '.jpg');
    echo 'RES_OK ' . count($t['categories']) . ' CER_OK ' . ($l ? 'y' : 'n') . ' PH_OK ' . ($p ? 'y' : 'n');
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# 1. routes/web.php: rute baru di paling bawah
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 07: pembukaan hasil (HANYA Kepala Sekolah) ----
    ['GET',  '/ceremony',                  'CeremonyController@index',     ['auth', 'role:kepala_sekolah']],
    ['GET',  '/ceremony/{id}',             'CeremonyController@stage',     ['auth', 'role:kepala_sekolah']],
    ['POST', '/ceremony/{id}/authorize',   'CeremonyController@authorize', ['auth', 'role:kepala_sekolah', 'csrf']],
    ['POST', '/ceremony/{id}/open',        'CeremonyController@open',      ['auth', 'role:kepala_sekolah', 'csrf']],

    // ---- Fase 07: halaman hasil (publik bila pemilihan sudah dibuka dan diatur publik) ----
    ['GET',  '/results/{id}',              'ResultController@show',        []],
];

'@

# 2. layouts/main.php: menu Kepala Sekolah
$P_NavRegex = "\['/pin',\s+'PIN Rahasia',\s+\['kepala_sekolah'\]\],"
$P_NavNew = @'
['/pin',             'PIN Rahasia',    ['kepala_sekolah']],
    ['/ceremony',        'Pembukaan Hasil', ['kepala_sekolah']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 3. dashboard/index.php: kartu Pembukaan Hasil aktif
$P_DashRegex = "\['Pembukaan Hasil',\s+'Otorisasi dengan PIN, animasi scan tangan',\s+'Fase 07', null\],"
$P_DashNew   = "['Pembukaan Hasil',  'Otorisasi dengan PIN, animasi scan tangan',    'Aktif',   '/ceremony'],"

# 4. elections/show.php: tombol Hasil
$P_ShowOld = 'Monitoring</a>'
$P_ShowNew = @'
Monitoring</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>">Hasil</a>
'@
$P_ShowNew = $P_ShowNew.TrimEnd("`r","`n")

# 5. AuditLog.php: lencana merah untuk percobaan PIN pembukaan hasil yang salah
$P_AuditOld = "'password_change_failed', 'pin_change_failed'];"
$P_AuditNew = "'password_change_failed', 'pin_change_failed', 'result_pin_failed', 'result_locked', 'result_blocked'];"

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 06'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 06...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Services\VotingService.php','app\Services\MonitorService.php','app\Services\QRService.php','app\Services\ResultService.php','app\Controllers\VotingController.php','app\Controllers\MonitorController.php','app\Controllers\MediaController.php','app\Controllers\ResultController.php','app\Models\Election.php','app\Models\Candidate.php','app\Models\Category.php','app\Models\User.php','app\Models\AuditLog.php','app\Views\layouts\main.php','app\Views\layouts\vote.php','app\Views\elections\show.php','app\Views\dashboard\index.php','app\Views\voting\ballot.php','public\assets\css\vote.css','public\assets\css\elections.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 06 belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -match 'Fase 06') { Say-Ok 'routes/web.php sudah berisi rute Fase 06' }
    else { Say-Warn 'routes/web.php tidak memuat rute Fase 06. Pastikan Fase 06 sudah berhasil dijalankan.' }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.result_openings) + (SELECT COUNT(*) FROM nesta_evoting.votes) + (SELECT COUNT(*) FROM nesta_evoting.elections);'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel result_openings, votes, elections bisa diakses'
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Memeriksa struktur database dan menyiapkan folder'
    # -------------------------------------------------------------
    $cols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='result_openings' AND column_name IN ('election_id','authorized_by','opened_at','ip_address','status','note');"
    if ($cols -eq '6') { Say-Ok 'Tabel result_openings sesuai. TIDAK ada perubahan database.' }
    else { throw ('Struktur result_openings tidak sesuai (kolom ditemukan: ' + $cols + ' dari 6).') }

    $enum = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='login_attempts' AND column_name='attempt_type' AND column_type LIKE '%pin%';"
    if ($enum -eq '1') { Say-Ok 'login_attempts mendukung jenis "pin" (pembatas PIN salah)' }
    else { throw 'login_attempts tidak punya jenis "pin". Pembatas PIN tidak bisa dipakai.' }

    foreach ($d in @('app/Views/ceremony','app/Views/results','app/Views/layouts','app/Services','app/Controllers','public/assets/css','public/assets/js','public/assets/sounds')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Pengaman dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Services/ResultService.php'          $F_ResultService      'Layanan hasil (kerangka kosong Fase 01 diisi): hitung suara per kategori, pemenang, seri'
    Write-Full 'app/Services/CeremonyService.php'        $F_CeremonyService    'Aturan pembukaan hasil: pembatas PIN, otorisasi sementara, ubah status ke published'
    Write-Full 'app/Controllers/CeremonyController.php'  $F_CeremonyController  'Halaman daftar, layar upacara, periksa PIN, buka hasil'
    Write-Full 'app/Controllers/ResultController.php'    $F_ResultController   'Halaman hasil (kerangka kosong Fase 01 diisi)'
    Write-Full 'app/Controllers/MediaController.php'     $F_MediaController    'Foto calon kini juga boleh dilihat publik setelah hasil dibuka dan diatur publik'
    Write-Full 'app/Views/layouts/stage.php'              $V_LayoutStage        'Kerangka layar upacara (tanpa menu, layar penuh)'
    Write-Full 'app/Views/ceremony/index.php'             $V_CeremonyIndex      'Daftar pemilihan untuk Kepala Sekolah'
    Write-Full 'app/Views/ceremony/stage.php'             $V_CeremonyStage      'Layar RESULT LOCKED, PIN, scan tangan, countdown'
    Write-Full 'app/Views/results/show.php'               $V_ResultsShow        'Halaman hasil: pemenang, grafik, tabel'
    Write-Full 'public/assets/css/ceremony.css'           $A_CeremonyCss        'Gaya layar upacara dan animasi'
    Write-Full 'public/assets/css/results.css'            $A_ResultsCss         'Gaya halaman hasil dan konfeti'
    Write-Full 'public/assets/js/ceremony.js'             $A_CeremonyJs         'Urutan upacara, suara, layar penuh'
    Write-Full 'public/assets/js/results.js'              $A_ResultsJs          'Grafik Chart.js, animasi bar, konfeti'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 5 rute di bagian paling bawah (/ceremony..., /results/{id})' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Pembukaan Hasil" di bar navigasi Kepala Sekolah' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashRegex $P_DashNew 'Kartu "Pembukaan Hasil" di dashboard Kepala Sekolah menjadi Aktif' -Regex
    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Hasil" di samping tombol "Monitoring"'
    Patch-File 'app/Models/AuditLog.php' $P_AuditOld $P_AuditNew 'Aktivitas PIN pembukaan hasil yang salah tampil dengan lencana merah di halaman Audit'

    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }
    Move-Bar $pct 60 'Penulisan file selesai'; $pct = 60

    # -------------------------------------------------------------
    Show-Step 4 'Memeriksa sintaks kode PHP'
    # -------------------------------------------------------------
    $lintFail = 0
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $phpFiles = @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)
        Show-Spin ('Memeriksa ' + $phpFiles.Count + ' file PHP...') 700
        foreach ($f in $phpFiles) {
            $r = Invoke-Native $php @('-l', $f)
            $short = $f.Substring($ProjectRoot.Length + 1)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $short) -ForegroundColor Green; Pause-Ms 10 }
            else { $lintFail++; Say-Fail ($short); Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($lintFail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' }
        else { Say-Warn ("$lintFail file PHP memiliki kesalahan sintaks. Kirim pesan di atas ke saya.") }
    }
    Move-Bar $pct 80 'Pemeriksaan sintaks selesai'; $pct = 80

    # -------------------------------------------------------------
    Show-Step 5 'Uji layanan hasil dan uji cepat lewat Apache'
    # -------------------------------------------------------------
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_ceremonytest.php'
        [System.IO.File]::WriteAllText($tmp, $T_CeremonyTest, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'RES_OK 0 CER_OK n PH_OK n') { Say-Ok 'Uji layanan berhasil: penghitungan, pembatas PIN, dan izin foto publik berjalan' }
        else { Say-Warn ('Uji layanan gagal. Pesan: ' + $r.Output.Trim()) }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')

        foreach ($pth in @('/ceremony','/ceremony/1')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $code = Get-HttpStatus ($baseUrl + '/ceremony/1/authorize')
        if ($code -eq 405) { Say-Ok '/ceremony/1/authorize hanya menerima POST (GET ditolak 405)' }
        else { Say-Warn ('/ceremony/1/authorize lewat GET memberi kode ' + $code + ' (harapannya 405).') }

        $code = Get-HttpStatus ($baseUrl + '/results/999999')
        if ($code -eq 404) { Say-Ok '/results/ untuk pemilihan yang tidak ada ditolak (404)' }
        else { Say-Warn ('/results/999999 memberi kode ' + $code + ' (harapannya 404).') }

        $code = Get-HttpStatus ($baseUrl + '/media/0123456789abcdef0123456789abcdef.jpg')
        if ($code -eq 403) { Say-Ok 'Foto calon tanpa izin tetap ditolak (403)' }
        else { Say-Warn ('/media tanpa izin memberi kode ' + $code + ' (harapannya 403).') }

        foreach ($asset in @('/assets/css/ceremony.css','/assets/css/results.css','/assets/js/ceremony.js','/assets/js/results.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') } else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji upacara sungguhan (PIN, scan, countdown, hasil) dilakukan manual, lihat daftar uji di chat.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }
    Move-Bar $pct 90 'Uji cepat selesai'; $pct = 90

    # -------------------------------------------------------------
    Show-Step 6 'Ringkasan perubahan'
    # -------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 500
    Move-Bar $pct 100 'Fase 07 selesai'; $pct = 100
    Write-Host ''

    foreach ($grp in @(@('DITAMBAL','POTONGAN FILE LAMA YANG DITAMBAL:','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('DIISI','KERANGKA KOSONG DARI FASE 01 YANG KINI DIISI:','Cyan','*'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 07 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Kepala Sekolah: menu "Pembukaan Hasil" > Buka Hasil > PIN',
        'Syarat: pemilihan berstatus DITUTUP (ditutup panitia), PIN sudah dibuat.',
        'Hasil publik: /results/{id} (setelah dibuka, sesuai pengaturan hasil publik).',
        '',
        'Musik latar opsional: taruh berkas public\assets\sounds\ceremony.mp3',
        'JANGAN jalankan ulang skrip fase sebelumnya.'
    ) 'Green'

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    Write-Host ''
    $ans = Read-Host '  Buka halaman login di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process ($baseUrl + '/login') }
    Write-Host ''
    Write-Typing '  Berikutnya: Fase 08 - PDF, Excel, Backup, dan Deployment.' 'Cyan' 14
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
