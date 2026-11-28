<#
.SYNOPSIS
    NESTA E-VOTING - Fase 06: Halaman Voting dan Monitoring

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 05:
      - Pemilih scan QR -> /v/{token} -> otomatis masuk ke halaman memilih (/vote)
      - Surat suara per kategori (Pratama, Pratami, dst), pilih satu calon per kategori
      - Jendela konfirmasi sebelum suara dikirim
      - Penyimpanan suara dalam SATU transaksi database:
          hak pilih (voter_participation) + suara (votes, TANPA identitas pemilih)
      - Pemilih yang sudah memilih tidak bisa memilih lagi (dijaga di server + indeks unik database)
      - Foto calon bisa dilihat pemilih yang sedang memilih
      - Monitoring partisipasi untuk panitia (jumlah, persen, per kelas, pemeriksaan konsistensi)
        TANPA menampilkan perolehan suara calon

    TIDAK ADA perubahan struktur database.
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase06-...
    Aman dijalankan berulang kali.
    PENTING: setelah ini JANGAN jalankan ulang skrip fase sebelumnya (setup-fase04*.ps1, setup-fase05-pemilih.ps1).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase06-voting.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 06' } catch {}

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
    Write-Typing 'FASE 06  |  Halaman Voting dan Monitoring' 'White' 14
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase06-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isMine = ($old -match 'NESTA-FASE0[2-6]')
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
    if (($raw -notmatch 'NESTA-FASE0[2-6]') -and -not $Force) {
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

$F_VotingService = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Services;

/**
 * Proses memilih.
 *  - Identitas pemilih hanya ada di session (ev_id + hash token), tidak pernah masuk tabel votes.
 *  - Hak pilih (voter_participation) dan suara (votes) disimpan dalam SATU transaksi.
 *  - Satu hak pilih per orang dijaga indeks unik database (uq_participation_ev), bukan hanya kode PHP.
 */
final class VotingService
{
    private const IDLE_SECONDS = 1800;   // 30 menit tanpa aktivitas: sesi memilih berakhir

    /** @return array{row:array,state:string,th:string}|null null jika tidak ada sesi memilih yang sah */
    public static function current(): ?array
    {
        $v = $_SESSION['voter'] ?? null;
        if (!is_array($v) || empty($v['ev_id']) || empty($v['th'])) {
            return null;
        }
        if (time() - (int) ($v['at'] ?? 0) > self::IDLE_SECONDS) {
            unset($_SESSION['voter']);
            return null;
        }
        $row = self::fetch((int) $v['ev_id'], (string) $v['th'], false);
        if ($row === null) {
            unset($_SESSION['voter']);
            return null;
        }
        $_SESSION['voter']['at'] = time();
        return ['row' => $row, 'state' => QRService::state($row), 'th' => (string) $v['th']];
    }

    private static function fetch(int $evId, string $tokenHash, bool $lock): ?array
    {
        $sql = 'SELECT ev.id AS ev_id, t.expires_at, t.revoked_at,
                       v.full_name, v.class_name, v.is_active AS voter_active,
                       e.id AS election_id, e.election_code, e.election_name, e.status AS election_status, e.start_at, e.end_at,
                       EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id) AS has_voted
                FROM qr_tokens t
                JOIN election_voters ev ON ev.id = t.election_voter_id
                JOIN voters v ON v.id = ev.voter_id
                JOIN elections e ON e.id = ev.election_id
                WHERE t.token_hash = :h AND ev.id = :ev LIMIT 1'
            . ($lock ? ' FOR UPDATE OF ev' : '');
        $st = db()->prepare($sql);
        $st->execute(['h' => $tokenHash, 'ev' => $evId]);
        $row = $st->fetch();
        return $row ?: null;
    }

    /**
     * @param array<int,int> $choices kategori => pilihan
     * @return string|null null jika berhasil; selain itu kode kegagalan
     *         (nosession | voted | notstarted | closed | revoked | expired | inactive | incomplete | error)
     */
    public static function cast(int $evId, string $tokenHash, array $choices): ?string
    {
        $pdo = db();
        $pdo->exec('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');
        $pdo->beginTransaction();
        try {
            $row = self::fetch($evId, $tokenHash, true);
            if ($row === null) {
                $pdo->rollBack();
                return 'nosession';
            }
            $state = QRService::state($row);
            if ($state !== 'ok') {
                $pdo->rollBack();
                return $state;
            }

            $eid = (int) $row['election_id'];
            $st = $pdo->prepare('SELECT id, category_id FROM ballot_options WHERE election_id = :e AND is_active = 1');
            $st->execute(['e' => $eid]);
            $catOf  = [];
            $needed = [];
            foreach ($st->fetchAll() as $o) {
                $catOf[(int) $o['id']] = (int) $o['category_id'];
                $needed[(int) $o['category_id']] = true;
            }
            if (!$needed) {
                $pdo->rollBack();
                return 'incomplete';
            }

            $picked = [];
            foreach (array_keys($needed) as $cid) {
                $oid = (int) ($choices[$cid] ?? 0);
                if (!isset($catOf[$oid]) || $catOf[$oid] !== $cid) {
                    $pdo->rollBack();
                    return 'incomplete';
                }
                $picked[] = $oid;
            }

            $pdo->prepare("INSERT INTO voter_participation (election_voter_id, used_at, status) VALUES (:ev, NOW(), 'used')")
                ->execute(['ev' => $evId]);

            // Suara tidak membawa identitas: id acak, dan waktu hanya dibulatkan ke jam.
            $ins  = $pdo->prepare('INSERT INTO votes (id, election_id, ballot_option_id, cast_hour) VALUES (:id, :e, :o, :h)');
            $hour = date('Y-m-d H:00:00');
            shuffle($picked);
            foreach ($picked as $oid) {
                $ins->execute(['id' => bin2hex(random_bytes(16)), 'e' => $eid, 'o' => $oid, 'h' => $hour]);
            }

            $pdo->commit();
            return null;
        } catch (\PDOException $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            if ((string) $e->getCode() === '23000') {
                return 'voted';   // indeks unik: hak pilih sudah dipakai
            }
            error_log('[vote] ' . $e->getMessage());
            return 'error';
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[vote] ' . $e->getMessage());
            return 'error';
        }
    }
}
'@

$F_MonitorService = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Services;

use App\Models\Election;
use App\Models\Voter;

/** Angka partisipasi untuk panitia. Sengaja TIDAK memuat perolehan suara per calon. */
final class MonitorService
{
    public static function overview(int $electionId): array
    {
        $pdo   = db();
        $stats = Voter::electionStats($electionId);
        $voted  = (int) $stats['voted'];
        $active = (int) $stats['active_total'];
        $pct    = $active > 0 ? min(100.0, round($voted / $active * 100, 1)) : 0.0;

        $st = $pdo->prepare(
            "SELECT COALESCE(NULLIF(v.class_name, ''), '(tanpa kelas)') AS name,
                    COUNT(*) AS total,
                    COALESCE(SUM(EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)), 0) AS voted
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1
             GROUP BY name ORDER BY name"
        );
        $st->execute(['e' => $electionId]);
        $classes = [];
        foreach ($st->fetchAll() as $r) {
            $t = (int) $r['total'];
            $x = (int) $r['voted'];
            $classes[] = ['name' => (string) $r['name'], 'total' => $t, 'voted' => $x, 'pct' => $t > 0 ? round($x / $t * 100, 1) : 0.0];
        }

        $st = $pdo->prepare(
            'SELECT c.category_name AS name, COUNT(v.id) AS cnt
             FROM election_categories c
             LEFT JOIN ballot_options b ON b.category_id = c.id
             LEFT JOIN votes v ON v.ballot_option_id = b.id
             WHERE c.election_id = :e GROUP BY c.id, c.category_name ORDER BY c.sort_order, c.id'
        );
        $st->execute(['e' => $electionId]);
        $cats = [];
        $consistent = true;
        foreach ($st->fetchAll() as $r) {
            $n = (int) $r['cnt'];
            $cats[] = ['name' => (string) $r['name'], 'count' => $n, 'ok' => $n === $voted];
            if ($n !== $voted) {
                $consistent = false;
            }
        }

        $status = '';
        $e = Election::find($electionId);
        if ($e) {
            $status = (string) $e['status'];
        }

        return [
            'status'       => $status,
            'status_label' => $status !== '' ? Election::statusLabel($status) : '-',
            'total'        => (int) $stats['total'],
            'active'       => $active,
            'voted'        => $voted,
            'not_voted'    => max(0, $active - $voted),
            'pct'          => $pct,
            'classes'      => $classes,
            'categories'   => $cats,
            'consistent'   => $consistent,
            'updated'      => date('H:i:s'),
        ];
    }
}
'@

# =====================================================================
#  CONTROLLER
# =====================================================================

$F_VotingController = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Category;
use App\Services\AuditService;
use App\Services\VotingService;

/** Halaman memilih untuk pemilih (tanpa login admin). Sesi pemilih dibuat oleh QrController setelah QR valid. */
final class VotingController
{
    /** kode => [nada, ikon, judul, teks] */
    private const MSG = [
        'nosession'  => ['bad',  '&#10007;', 'Sesi memilih tidak ditemukan', 'Scan ulang QR Code pada kartu Anda untuk masuk.'],
        'voted'      => ['ok',   '&#10003;', 'Suara sudah tercatat',        'Hak pilih pada kartu ini sudah digunakan. Terima kasih sudah berpartisipasi.'],
        'done'       => ['ok',   '&#10003;', 'Suara Anda tercatat',         'Terima kasih sudah memilih. Suara Anda bersifat rahasia dan tidak dapat diubah. Anda boleh menutup halaman ini.'],
        'notstarted' => ['wait', '!',        'Pemilihan belum dibuka',      'Pemilihan belum dimulai. Coba scan lagi saat pemilihan dibuka.'],
        'closed'     => ['wait', '!',        'Pemilihan sudah ditutup',     'Pemilihan sudah ditutup. Suara tidak dapat diberikan lagi.'],
        'revoked'    => ['bad',  '&#10007;', 'QR Code tidak berlaku',       'QR Code ini sudah diganti dengan yang baru. Gunakan kartu terbaru atau hubungi panitia.'],
        'expired'    => ['bad',  '&#10007;', 'QR Code kedaluwarsa',         'Masa berlaku QR Code ini sudah habis. Hubungi panitia.'],
        'inactive'   => ['bad',  '&#10007;', 'Akun pemilih nonaktif',       'Anda tidak terdaftar sebagai pemilih aktif. Hubungi panitia.'],
        'incomplete' => ['bad',  '!',        'Pilihan belum lengkap',       'Pilih satu calon di setiap kategori, lalu kirim lagi.'],
        'error'      => ['bad',  '!',        'Terjadi kesalahan',           'Suara belum tercatat. Coba lagi, atau hubungi panitia bila terus gagal.'],
    ];

    public function ballot(): void
    {
        $c = VotingService::current();
        if ($c === null) {
            $this->message('nosession', 401);
            return;
        }
        if ($c['state'] !== 'ok') {
            $this->message($c['state']);
            return;
        }

        $row  = $c['row'];
        $eid  = (int) $row['election_id'];
        $opts = array_values(array_filter(
            Candidate::options($eid),
            static fn($o) => (int) $o['is_active'] === 1
        ));
        $cats = [];
        foreach (Category::forElection($eid) as $cat) {
            $cat['options'] = array_values(array_filter(
                $opts,
                static fn($o) => (int) $o['category_id'] === (int) $cat['id']
            ));
            if ($cat['options']) {
                $cats[] = $cat;
            }
        }
        if (!$cats) {
            $this->message('notstarted');
            return;
        }

        View::render('voting/ballot', [
            'title'      => 'Surat Suara',
            'row'        => $row,
            'categories' => $cats,
        ], 'vote');
    }

    public function store(): void
    {
        $c = VotingService::current();
        if ($c === null) {
            $this->message('nosession', 401);
            return;
        }
        if ($c['state'] !== 'ok') {
            $this->message($c['state']);
            return;
        }

        $choices = [];
        $raw = $_POST['choice'] ?? null;
        if (is_array($raw)) {
            foreach ($raw as $k => $v) {
                if (ctype_digit((string) $k) && is_string($v) && ctype_digit($v) && strlen($v) <= 10) {
                    $choices[(int) $k] = (int) $v;
                }
            }
        }

        $err = VotingService::cast((int) $c['row']['ev_id'], $c['th'], $choices);
        if ($err !== null) {
            if ($err === 'incomplete') {
                flash('error', 'Pilih satu calon di setiap kategori sebelum mengirim.');
                redirect('/vote');
            }
            $this->message($err);
            return;
        }

        // Catatan audit hanya menyebut pemilihan, TIDAK menyebut siapa pemilihnya.
        AuditService::log('vote_cast', 'election', (string) $c['row']['election_id'], 'Satu suara tercatat di ' . $c['row']['election_code']);

        unset($_SESSION['voter']);
        session_regenerate_id(true);
        redirect('/vote/done');
    }

    public function done(): void
    {
        $this->message('done');
    }

    private function message(string $key, int $code = 200): void
    {
        $m = self::MSG[$key] ?? self::MSG['error'];
        View::render('voting/message', [
            'title'   => 'Pemungutan Suara',
            'tone'    => $m[0],
            'icon'    => $m[1],
            'heading' => $m[2],
            'text'    => $m[3],
        ], 'auth', $code);
    }
}
'@

$F_MonitorController = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\MonitorService;

final class MonitorController
{
    public function show(string $id): void
    {
        $e = $this->election($id);
        View::render('monitor/show', [
            'title' => 'Monitoring',
            'e'     => $e,
            'd'     => MonitorService::overview((int) $e['id']),
        ], 'main');
    }

    public function data(string $id): void
    {
        $e = $this->election($id);
        $d = MonitorService::overview((int) $e['id']);

        session_write_close();
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        echo json_encode($d, JSON_UNESCAPED_UNICODE);
        exit;
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }
}
'@

$F_QrController = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\QRService;

/**
 * Halaman publik yang dibuka saat QR Code di-scan: /v/{token}.
 * Fase 06: jika QR valid, pemilih dibuatkan sesi memilih lalu diarahkan ke /vote
 * (alamat berisi token langsung ditinggalkan agar token tidak tertinggal di riwayat browser).
 */
final class QrController
{
    public function landing(string $token): void
    {
        header('X-Robots-Tag: noindex, nofollow');
        $ip = client_ip();

        if (QRService::isThrottled($ip)) {
            $this->show('throttled', null, 429);
            return;
        }

        $token = strtolower($token);
        if (!QRService::isWellFormed($token)) {
            QRService::recordFailure($ip);
            $this->show('invalid', null, 404);
            return;
        }

        $row = QRService::lookup($token);
        if ($row === null) {
            QRService::recordFailure($ip);
            $this->show('invalid', null, 404);
            return;
        }

        $state = QRService::state($row);
        if ($state === 'ok') {
            session_regenerate_id(true);
            $_SESSION['voter'] = [
                'ev_id' => (int) $row['ev_id'],
                'th'    => QRService::hash($token),
                'at'    => time(),
            ];
            redirect('/vote');
        }

        $this->show($state, $row, 200);
    }

    private function show(string $state, ?array $row, int $code): void
    {
        View::render('qr/status', [
            'title' => 'Pemeriksaan QR Code',
            'state' => $state,
            'row'   => $row,
        ], 'auth', $code);
    }
}
'@

$F_MediaController = @'
<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Services\UploadService;

/**
 * Menampilkan foto calon. Berkas disimpan di storage/uploads (tidak bisa dibuka langsung).
 * Boleh dibuka oleh: admin yang login, atau pemilih yang sedang punya sesi memilih (Fase 06).
 */
final class MediaController
{
    public function show(string $name): void
    {
        $isAdmin = auth_user() !== null;
        $isVoter = is_array($_SESSION['voter'] ?? null) && !empty($_SESSION['voter']['ev_id']);
        if (!$isAdmin && !$isVoter) {
            abort(403, 'Akses ditolak.');
        }
        if (!UploadService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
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

$V_LayoutVote = @'
<?php // NESTA-FASE06
$flashError = flash('error');
?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Memilih') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/elections.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/vote.css')) ?>" rel="stylesheet">
</head>
<body class="vote-body">
<header class="vote-top"><span class="brand-dot">N</span> NESTA E-VOTING</header>
<main class="vote-wrap">
  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert"><?= e($flashError) ?></div>
  <?php endif; ?>
  <?= $content ?>
</main>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/vote.js')) ?>"></script>
</body>
</html>
'@

$V_Ballot = @'
<?php // NESTA-FASE06
$cls = (string) ($row['class_name'] ?? '');
?>
<section class="glass vote-head">
  <div class="small text-secondary">Pemilihan</div>
  <h1 class="h4 mb-1"><?= e($row['election_name']) ?></h1>
  <div class="text-secondary">Pemilih: <strong><?= e($row['full_name']) ?></strong><?= $cls !== '' ? ' &middot; ' . e($cls) : '' ?></div>
  <p class="small mb-0 mt-2">Pilih <strong>satu calon di setiap kategori</strong>, lalu tekan "Kirim Suara". Suara tidak dapat diubah setelah dikirim.</p>
</section>

<form id="vote-form" method="post" action="<?= e(url('/vote')) ?>" novalidate>
  <?= csrf_field() ?>

  <?php foreach ($categories as $c): ?>
    <?php $cid = (int) $c['id']; ?>
    <fieldset class="vote-cat" data-cat-name="<?= e($c['category_name']) ?>">
      <legend><?= e($c['category_name']) ?></legend>
      <div class="row g-3">
        <?php foreach ($c['options'] as $o): ?>
          <?php $oid = (int) $o['id']; ?>
          <div class="col-md-6">
            <input class="vote-radio" type="radio" name="choice[<?= $cid ?>]" id="opt<?= $oid ?>" value="<?= $oid ?>"
                   data-label="No. <?= (int) $o['ballot_number'] ?> - <?= e($o['option_name']) ?>">
            <label class="vote-card" for="opt<?= $oid ?>">
              <div class="d-flex align-items-center justify-content-between mb-3">
                <div class="ballot-no"><?= (int) $o['ballot_number'] ?></div>
                <span class="tick" aria-hidden="true">&#10003;</span>
              </div>
              <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
                <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
                <div class="d-flex align-items-center gap-3 mb-2">
                  <?php if (!empty($m['photo'])): ?>
                    <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" width="56" height="56">
                  <?php else: ?>
                    <div class="avatar avatar-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                  <?php endif; ?>
                  <div>
                    <div class="fw-semibold"><?= e($m['full_name']) ?></div>
                    <div class="small text-secondary">
                      <?= e(\App\Models\Candidate::positionLabel($pos)) ?><?= !empty($m['class_name']) ? ' &middot; ' . e($m['class_name']) : '' ?>
                    </div>
                  </div>
                </div>
              <?php endforeach; ?>
              <?php if (!empty($o['vision'])): ?>
                <div class="small mt-3"><span class="text-secondary">Visi:</span> <?= nl2br(e($o['vision'])) ?></div>
              <?php endif; ?>
              <?php if (!empty($o['mission'])): ?>
                <div class="small mt-2"><span class="text-secondary">Misi:</span> <?= nl2br(e($o['mission'])) ?></div>
              <?php endif; ?>
            </label>
          </div>
        <?php endforeach; ?>
      </div>
    </fieldset>
  <?php endforeach; ?>

  <div class="vote-actions glass">
    <div id="vote-error" class="text-danger small mb-2" role="alert" hidden></div>
    <button type="button" id="vote-submit" class="btn btn-nesta btn-lg w-100">Kirim Suara</button>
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
<?php // NESTA-FASE06 ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">
<section class="login-card glass qr-state">
  <div class="qr-icon <?= e($tone) ?>"><?= $icon ?></div>
  <h1 class="h4 mb-2"><?= e($heading) ?></h1>
  <p class="text-secondary mb-0"><?= e($text) ?></p>
  <p class="foot-note mt-4 mb-0">NESTA E-VOTING</p>
</section>
'@

$V_MonitorShow = @'
<?php // NESTA-FASE06
$id = (int) $e['id'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/vote.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Monitoring Partisipasi</h2>
    <p class="text-secondary mb-0">
      <?= e($e['election_name']) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>" data-bind="status_label"><?= e($d['status_label']) ?></span>
      &middot; <span class="small">Diperbarui <span data-bind="updated"><?= e($d['updated']) ?></span> (otomatis tiap 10 detik)</span>
    </p>
  </div>
</div>

<div id="monitor" data-url="<?= e(url('/elections/' . $id . '/monitor.json')) ?>">
  <div class="row g-3 mb-3">
    <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value" data-bind="active"><?= (int) $d['active'] ?></div><div class="stat-label">Pemilih aktif</div></div></div>
    <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value" data-bind="voted"><?= (int) $d['voted'] ?></div><div class="stat-label">Sudah memilih</div></div></div>
    <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value" data-bind="not_voted"><?= (int) $d['not_voted'] ?></div><div class="stat-label">Belum memilih</div></div></div>
    <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><span data-bind="pct"><?= e((string) $d['pct']) ?></span>%</div><div class="stat-label">Partisipasi</div></div></div>
  </div>

  <div class="glass p-3 mb-3">
    <progress id="mon-bar" class="monitor-progress" max="100" value="<?= e((string) $d['pct']) ?>"></progress>
  </div>

  <div class="row g-3">
    <div class="col-lg-7">
      <div class="glass p-3 h-100">
        <h3 class="h5 mb-3">Per kelas</h3>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-0">
            <thead><tr><th>Kelas</th><th class="text-end">Memilih</th><th class="text-end">Total</th><th class="text-end">%</th></tr></thead>
            <tbody id="mon-classes">
            <?php if (!$d['classes']): ?>
              <tr><td colspan="4" class="text-center text-secondary py-3">Belum ada pemilih.</td></tr>
            <?php endif; ?>
            <?php foreach ($d['classes'] as $c): ?>
              <tr><td><?= e($c['name']) ?></td><td class="text-end"><?= (int) $c['voted'] ?></td><td class="text-end"><?= (int) $c['total'] ?></td><td class="text-end"><?= e((string) $c['pct']) ?></td></tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    <div class="col-lg-5">
      <div class="glass p-3 h-100">
        <h3 class="h5 mb-1">Pemeriksaan konsistensi</h3>
        <p class="small text-secondary">Jumlah surat suara yang masuk di tiap kategori harus sama dengan jumlah pemilih yang sudah memilih.</p>
        <div class="table-responsive">
          <table class="table table-nesta table-sm align-middle mb-2">
            <thead><tr><th>Kategori</th><th class="text-end">Suara masuk</th><th class="text-end">Cocok</th></tr></thead>
            <tbody id="mon-cats">
            <?php foreach ($d['categories'] as $c): ?>
              <tr><td><?= e($c['name']) ?></td><td class="text-end"><?= (int) $c['count'] ?></td><td class="text-end"><?= $c['ok'] ? '&#10003;' : '&#10007;' ?></td></tr>
            <?php endforeach; ?>
            </tbody>
          </table>
        </div>
        <div id="mon-integrity" class="alert <?= $d['consistent'] ? 'alert-success' : 'alert-danger' ?> py-2 mb-0" role="status">
          <?= $d['consistent'] ? 'Konsisten: jumlah suara sesuai jumlah pemilih.' : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.' ?>
        </div>
      </div>
    </div>
  </div>

  <p class="small text-secondary mt-3 mb-0">Halaman ini tidak menampilkan pilihan siapa pun dan tidak menampilkan perolehan suara calon. Hasil hanya dibuka oleh Kepala Sekolah (Fase 07).</p>
</div>

<script src="<?= e(url('/assets/js/monitor.js')) ?>"></script>
'@

# =====================================================================
#  CSS DAN JAVASCRIPT
# =====================================================================

$A_VoteCss = @'
/* NESTA-FASE06 - halaman memilih dan monitoring. Tidak memakai style="" karena diblokir CSP. */
.vote-top {
  display: flex; align-items: center; justify-content: center; gap: .6rem; padding: 14px;
  font-weight: 700; letter-spacing: .05em; border-bottom: 1px solid rgba(255, 255, 255, .1);
}
.vote-wrap { max-width: 960px; margin: 0 auto; padding: 20px 14px 40px; }
.vote-head { padding: 20px 22px; margin-bottom: 22px; }

.vote-cat { border: 0; padding: 0; margin: 0 0 28px; min-width: 0; }
.vote-cat legend { float: none; width: auto; padding: 0; margin-bottom: 12px; font-size: 1.2rem; font-weight: 700; }

.vote-radio { position: absolute; opacity: 0; width: 1px; height: 1px; }
.vote-card {
  display: block; height: 100%; padding: 18px; border-radius: 18px; cursor: pointer;
  background: rgba(255, 255, 255, .06); border: 2px solid rgba(255, 255, 255, .14);
  transition: border-color .15s ease, background-color .15s ease, box-shadow .15s ease;
}
.vote-card:hover { border-color: rgba(56, 189, 248, .6); }
.vote-radio:checked + .vote-card {
  border-color: #34d399; background: rgba(52, 211, 153, .12); box-shadow: 0 0 0 3px rgba(52, 211, 153, .25);
}
.vote-radio:focus-visible + .vote-card { outline: 3px solid #38bdf8; outline-offset: 2px; }
.vote-card .tick {
  display: none; width: 30px; height: 30px; border-radius: 50%; place-items: center;
  font-weight: 800; color: #052e1b; background: #34d399;
}
.vote-radio:checked + .vote-card .tick { display: inline-grid; }

.vote-actions { position: sticky; bottom: 10px; padding: 14px; margin-top: 8px; }

progress.monitor-progress {
  display: block; width: 100%; height: 16px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .1); appearance: none; -webkit-appearance: none;
}
progress.monitor-progress::-webkit-progress-bar { background: rgba(255, 255, 255, .1); }
progress.monitor-progress::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.monitor-progress::-moz-progress-bar { background: #34d399; border-radius: 99px; }
'@

$A_VoteJs = @'
// NESTA-FASE06
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('vote-form');
  if (!form) { return; }

  var btn     = document.getElementById('vote-submit');
  var err     = document.getElementById('vote-error');
  var list    = document.getElementById('confirm-list');
  var send    = document.getElementById('confirm-send');
  var modalEl = document.getElementById('confirmModal');
  var modal   = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;

  // Enter tidak boleh mengirim formulir; pengiriman hanya lewat tombol konfirmasi.
  form.addEventListener('submit', function (ev) { ev.preventDefault(); });

  btn.addEventListener('click', function () {
    var missing = [];
    list.textContent = '';

    form.querySelectorAll('fieldset.vote-cat').forEach(function (fs) {
      var name = fs.getAttribute('data-cat-name') || 'Kategori';
      var pick = fs.querySelector('input[type="radio"]:checked');
      if (!pick) { missing.push(name); return; }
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

$A_MonitorJs = @'
// NESTA-FASE06
document.addEventListener('DOMContentLoaded', function () {
  var box = document.getElementById('monitor');
  if (!box) { return; }
  var url = box.getAttribute('data-url');
  var bar = document.getElementById('mon-bar');
  var integ = document.getElementById('mon-integrity');

  function cell(text, right) {
    var td = document.createElement('td');
    if (right) { td.className = 'text-end'; }
    td.textContent = text;
    return td;
  }
  function fill(id, rows, build, emptyText, cols) {
    var body = document.getElementById(id);
    if (!body) { return; }
    body.textContent = '';
    if (!rows.length) {
      var tr = document.createElement('tr');
      var td = cell(emptyText, false);
      td.colSpan = cols;
      td.className = 'text-center text-secondary py-3';
      tr.appendChild(td);
      body.appendChild(tr);
      return;
    }
    rows.forEach(function (r) { body.appendChild(build(r)); });
  }

  function render(d) {
    box.parentNode.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (bar) { bar.value = d.pct; }

    fill('mon-classes', d.classes, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(cell(c.name, false));
      tr.appendChild(cell(c.voted, true));
      tr.appendChild(cell(c.total, true));
      tr.appendChild(cell(c.pct, true));
      return tr;
    }, 'Belum ada pemilih.', 4);

    fill('mon-cats', d.categories, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(cell(c.name, false));
      tr.appendChild(cell(c.count, true));
      tr.appendChild(cell(c.ok ? '\u2713' : '\u2717', true));
      return tr;
    }, 'Belum ada kategori.', 3);

    if (integ) {
      integ.className = 'alert py-2 mb-0 ' + (d.consistent ? 'alert-success' : 'alert-danger');
      integ.textContent = d.consistent
        ? 'Konsisten: jumlah suara sesuai jumlah pemilih.'
        : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.';
    }
  }

  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = box.parentNode.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat, mencoba lagi...'; }
      });
  }
  setInterval(load, 10000);
});
'@

# =====================================================================
#  UJI (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_VoteTest = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    // Pemilih palsu: harus ditolak tanpa mengubah data apa pun
    $r = App\Services\VotingService::cast(0, str_repeat('0', 64), [1 => 1]);
    $o = App\Services\MonitorService::overview(0);
    echo 'VOTE_OK ' . ($r ?? 'null') . ' MON_OK ' . (isset($o['voted']) ? 'y' : 'n');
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


    // ---- Fase 06: halaman memilih (PUBLIK, dijaga sesi pemilih dari QR yang valid) ----
    ['GET',  '/vote',        'VotingController@ballot', []],
    ['POST', '/vote',        'VotingController@store',  ['csrf']],
    ['GET',  '/vote/done',   'VotingController@done',   []],

    // ---- Fase 06: monitoring partisipasi (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections/{id}/monitor',       'MonitorController@show', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/monitor.json',  'MonitorController@data', ['auth', 'role:super_admin,admin']],
];

'@

# 2. routes/web.php: foto calon boleh dibuka pemilih (pemeriksaan pindah ke MediaController)
$P_MediaRegex = "\['GET',\s+'/media/\{name\}',\s+'MediaController@show',\s+\['auth'\]\],"
$P_MediaNew   = "['GET',  '/media/{name}',     'MediaController@show',              []],"

# 3. elections/show.php: tombol Monitoring
$P_ShowOld = 'Pemilih dan QR</a>'
$P_ShowNew = @'
Pemilih dan QR</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
'@
$P_ShowNew = $P_ShowNew.TrimEnd("`r","`n")

# 4. dashboard/index.php: kartu Monitoring aktif
$P_DashRegex = "\['Monitoring',\s+'Pantau partisipasi pemilih',\s+'Fase 06', null\],"
$P_DashNew   = "['Monitoring',          'Pantau partisipasi (dibuka dari halaman pemilihan)', 'Aktif', '/elections'],"

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 05'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 05...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Models\Voter.php','app\Models\Category.php','app\Models\Candidate.php','app\Models\Election.php','app\Services\QRService.php','app\Controllers\QrController.php','app\Controllers\MediaController.php','app\Controllers\ElectionVoterController.php','app\Views\layouts\auth.php','app\Views\layouts\main.php','app\Views\qr\status.php','app\Views\elections\show.php','app\Views\dashboard\index.php','public\assets\css\voters.css','public\assets\css\elections.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 05 belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -match 'Fase 05') { Say-Ok 'routes/web.php sudah berisi rute Fase 05' }
    else { Say-Warn 'routes/web.php tidak memuat rute Fase 05. Pastikan Fase 05 sudah berhasil dijalankan.' }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji voting dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.votes) + (SELECT COUNT(*) FROM nesta_evoting.voter_participation) + (SELECT COUNT(*) FROM nesta_evoting.election_categories) + (SELECT COUNT(*) FROM nesta_evoting.ballot_options);'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel votes, voter_participation, election_categories, ballot_options bisa diakses'
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Memeriksa pengaman database dan menyiapkan folder'
    # -------------------------------------------------------------
    $cols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND ((table_name='votes' AND column_name IN ('id','election_id','ballot_option_id','cast_hour')) OR (table_name='voter_participation' AND column_name IN ('election_voter_id','used_at','status')));"
    if ($cols -eq '7') { Say-Ok 'Kolom tabel votes dan voter_participation sesuai. TIDAK ada perubahan database.' }
    else { throw ('Struktur tabel votes/voter_participation tidak sesuai (kolom ditemukan: ' + $cols + ' dari 7).') }

    $idCols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='votes' AND column_name IN ('election_voter_id','voter_id','student_number','token_hash','ip_address','session_id');"
    if ($idCols -eq '0') { Say-Ok 'Tabel votes bersih dari kolom identitas pemilih (anonimitas terjaga)' }
    else { Say-Warn 'Tabel votes memiliki kolom yang berpotensi menyimpan identitas pemilih. Periksa struktur tabel!' }

    $uq = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema='nesta_evoting' AND table_name='voter_participation' AND index_name='uq_participation_ev' AND non_unique=0;"
    if ([int]$uq -ge 1) { Say-Ok 'Indeks unik uq_participation_ev ada: satu hak pilih hanya bisa dipakai sekali' }
    else { throw 'Indeks unik uq_participation_ev tidak ditemukan. Voting tidak aman, berhenti.' }

    foreach ($d in @('app/Views/voting','app/Views/monitor','app/Views/layouts','app/Services','app/Controllers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Pengaman dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Services/VotingService.php'         $F_VotingService     'Layanan memilih (kerangka kosong Fase 01 diisi): sesi pemilih, simpan suara dalam satu transaksi'
    Write-Full 'app/Services/MonitorService.php'        $F_MonitorService    'Angka partisipasi, per kelas, pemeriksaan konsistensi'
    Write-Full 'app/Controllers/VotingController.php'   $F_VotingController   'Halaman surat suara, kirim suara, halaman selesai (kerangka kosong Fase 01 diisi)'
    Write-Full 'app/Controllers/MonitorController.php'  $F_MonitorController  'Halaman monitoring dan data JSON-nya'
    Write-Full 'app/Controllers/QrController.php'       $F_QrController      'Jika QR valid: buat sesi memilih lalu arahkan ke /vote'
    Write-Full 'app/Controllers/MediaController.php'    $F_MediaController   'Foto calon boleh dibuka admin ATAU pemilih yang punya sesi memilih'
    Write-Full 'app/Views/layouts/vote.php'             $V_LayoutVote        'Kerangka halaman memilih (lebar, ramah HP)'
    Write-Full 'app/Views/voting/ballot.php'            $V_Ballot            'Surat suara per kategori + jendela konfirmasi'
    Write-Full 'app/Views/voting/message.php'           $V_VoteMessage       'Halaman pesan: sudah memilih, ditutup, selesai, dll'
    Write-Full 'app/Views/monitor/show.php'             $V_MonitorShow       'Halaman monitoring partisipasi'
    Write-Full 'public/assets/css/vote.css'             $A_VoteCss           'Gaya surat suara dan monitoring'
    Write-Full 'public/assets/js/vote.js'               $A_VoteJs            'Validasi pilihan dan jendela konfirmasi'
    Write-Full 'public/assets/js/monitor.js'            $A_MonitorJs         'Pembaruan otomatis halaman monitoring'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 5 rute di bagian paling bawah (/vote, /vote/done, monitor, monitor.json)' -Regex
    Patch-File 'routes/web.php' $P_MediaRegex $P_MediaNew 'Rute /media/{name}: middleware "auth" dilepas, pemeriksaan akses pindah ke MediaController' -Regex
    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Monitoring" di samping tombol "Pemilih dan QR"'
    Patch-File 'app/Views/dashboard/index.php' $P_DashRegex $P_DashNew 'Kartu "Monitoring" di dashboard Admin menjadi Aktif' -Regex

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
    Show-Step 5 'Uji transaksi voting dan uji cepat lewat Apache'
    # -------------------------------------------------------------
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_votetest.php'
        [System.IO.File]::WriteAllText($tmp, $T_VoteTest, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'VOTE_OK nosession MON_OK y') { Say-Ok 'Uji voting berhasil: pemilih palsu ditolak, transaksi dan monitoring berjalan' }
        else { Say-Warn ('Uji voting gagal. Pesan: ' + $r.Output.Trim()) }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')

        $code = Get-HttpStatus ($baseUrl + '/vote')
        if ($code -eq 401) { Say-Ok '/vote tanpa sesi pemilih ditolak dengan benar (401)' }
        else { Say-Warn ('/vote tanpa sesi memberi kode ' + $code + ' (harapannya 401).') }

        $code = Get-HttpStatus ($baseUrl + '/vote/done')
        if ($code -eq 200) { Say-Ok '/vote/done dapat dibuka (200)' } else { Say-Warn ('/vote/done memberi kode ' + $code) }

        foreach ($pth in @('/elections/1/monitor','/elections/1/monitor.json')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }

        $code = Get-HttpStatus ($baseUrl + '/media/0123456789abcdef0123456789abcdef.jpg')
        if ($code -eq 403) { Say-Ok 'Foto calon tanpa login/sesi pemilih ditolak (403)' }
        else { Say-Warn ('/media tanpa login memberi kode ' + $code + ' (harapannya 403).') }

        foreach ($asset in @('/assets/css/vote.css','/assets/js/vote.js','/assets/js/monitor.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') } else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji memilih sungguhan (scan QR, pilih, kirim) dilakukan manual, lihat daftar uji di chat.'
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
    Move-Bar $pct 100 'Fase 06 selesai'; $pct = 100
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
        'FASE 06 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Pemilih: scan QR > otomatis ke surat suara > pilih > konfirmasi > kirim',
        'Panitia: buka pemilihan > tombol "Monitoring"',
        '',
        'Pemilihan harus berstatus BERLANGSUNG agar pemilih bisa memilih.',
        'Suara tidak punya identitas pemilih dan tidak bisa diubah.',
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
    Write-Typing '  Berikutnya: Fase 07 - Penguncian dan Result Ceremony.' 'Cyan' 14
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
