<#
.SYNOPSIS
    NESTA E-VOTING - Fase 05: Pemilih dan QR Code

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 04C:
      - Data Pemilih (master): tambah, ubah, aktif/nonaktif, hapus, cari, impor CSV, unduh template CSV
      - Daftar pemilih per pemilihan: tambah semua / per kelas / pilih satu per satu, hapus dari pemilihan
      - QR Code unik per pemilih (token acak 256-bit, di database hanya disimpan HASH-nya)
      - Cetak kartu login memakai desain Fase 04C (halaman cetak hanya tampil SEKALI)
      - Terbitkan ulang QR (kartu hilang), QR lama otomatis tidak berlaku
      - Halaman cek QR publik /v/{token} (pembatas percobaan gagal per IP)
      - Daftar periksa pemilihan: wajib punya pemilih dan semua pemilih punya QR

    TIDAK ADA perubahan struktur database (semua tabel sudah dibuat di Fase 01).
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase05-...
    Aman dijalankan berulang kali.
    PENTING: setelah ini JANGAN jalankan ulang skrip fase sebelumnya (setup-fase04*.ps1).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase05-pemilih.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 05' } catch {}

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
    Write-Typing 'FASE 05  |  Pemilih dan QR Code' 'White' 14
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase05-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
}

# Menulis file utuh: file baru, kerangka kosong Fase 01 (diisi), atau file buatan skrip kita (diganti).
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        $isStub = ($old -match 'Dibuat otomatis oleh installer')
        $isMine = ($old -match 'NESTA-FASE0[2-5]')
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

# Menambal sebagian isi file lama. Syarat: bagian lama ditemukan tepat 1 kali.
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch 'NESTA-FASE0[2-5]') -and -not $Force) {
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
#  FILE: MODEL VOTER (mengisi kerangka kosong Fase 01)
# =====================================================================

$F_VoterModel = @'
<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Models;

/** Data pemilih (voters) dan keikutsertaannya di pemilihan (election_voters). */
final class Voter
{
    public const PER_PAGE = 25;

    private const HAS_QR    = 'EXISTS (SELECT 1 FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL)';
    private const HAS_VOTED = 'EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id)';

    private static function like(string $q): string
    {
        return '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
    }

    // ------------------------------------------------------------------
    //  Data pemilih (master)
    // ------------------------------------------------------------------

    /** @return array{0:string,1:array<string,string>} */
    private static function filters(string $q, string $class, string $status): array
    {
        $w = [];
        $p = [];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $p['q1'] = self::like($q);
            $p['q2'] = self::like($q);
        }
        if ($class !== '') {
            $w[] = 'v.class_name = :cls';
            $p['cls'] = $class;
        }
        if ($status === 'active') {
            $w[] = 'v.is_active = 1';
        } elseif ($status === 'inactive') {
            $w[] = 'v.is_active = 0';
        }
        return [$w ? ' WHERE ' . implode(' AND ', $w) : '', $p];
    }

    public static function count(string $q, string $class, string $status): int
    {
        [$where, $params] = self::filters($q, $class, $status);
        $st = db()->prepare('SELECT COUNT(*) FROM voters v' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function search(string $q, string $class, string $status, int $limit, int $offset): array
    {
        [$where, $params] = self::filters($q, $class, $status);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $st = db()->prepare(
            'SELECT v.*, (SELECT COUNT(*) FROM election_voters ev WHERE ev.voter_id = v.id) AS election_count
             FROM voters v' . $where . " ORDER BY v.class_name, v.full_name LIMIT {$limit} OFFSET {$offset}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function summary(): array
    {
        $r = db()->query('SELECT COUNT(*) AS total, COALESCE(SUM(is_active = 1), 0) AS active_total FROM voters')->fetch();
        return ['total' => (int) ($r['total'] ?? 0), 'active_total' => (int) ($r['active_total'] ?? 0)];
    }

    /** @return string[] */
    public static function classes(): array
    {
        $q = db()->query("SELECT DISTINCT class_name FROM voters WHERE class_name IS NOT NULL AND class_name <> '' ORDER BY class_name");
        return array_map('strval', $q->fetchAll(\PDO::FETCH_COLUMN));
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT v.*, (SELECT COUNT(*) FROM election_voters ev WHERE ev.voter_id = v.id) AS election_count
             FROM voters v WHERE v.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function numberExists(string $nis, ?int $exceptId): bool
    {
        $st = db()->prepare('SELECT id FROM voters WHERE student_number = :n LIMIT 1');
        $st->execute(['n' => $nis]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptId;
    }

    public static function create(string $nis, string $name, ?string $class): int
    {
        $st = db()->prepare('INSERT INTO voters (student_number, full_name, class_name, is_active) VALUES (:n, :f, :c, 1)');
        $st->execute(['n' => $nis, 'f' => $name, 'c' => $class]);
        return (int) db()->lastInsertId();
    }

    public static function update(int $id, string $nis, string $name, ?string $class): void
    {
        $st = db()->prepare('UPDATE voters SET student_number = :n, full_name = :f, class_name = :c WHERE id = :id');
        $st->execute(['n' => $nis, 'f' => $name, 'c' => $class, 'id' => $id]);
    }

    public static function setActive(int $id, bool $active): void
    {
        $st = db()->prepare('UPDATE voters SET is_active = :a WHERE id = :id');
        $st->execute(['a' => $active ? 1 : 0, 'id' => $id]);
    }

    /** Hanya pemilih yang belum pernah didaftarkan ke pemilihan mana pun yang boleh dihapus. */
    public static function delete(int $id): bool
    {
        $st = db()->prepare(
            'DELETE FROM voters WHERE id = :id AND NOT EXISTS (SELECT 1 FROM election_voters ev WHERE ev.voter_id = :id2)'
        );
        $st->execute(['id' => $id, 'id2' => $id]);
        return $st->rowCount() === 1;
    }

    /** @return string 'added' | 'updated' | 'same' */
    public static function upsert(string $nis, string $name, ?string $class): string
    {
        $st = db()->prepare('SELECT id, full_name, class_name FROM voters WHERE student_number = :n LIMIT 1');
        $st->execute(['n' => $nis]);
        $row = $st->fetch();
        if (!$row) {
            self::create($nis, $name, $class);
            return 'added';
        }
        if ((string) $row['full_name'] === $name && (string) ($row['class_name'] ?? '') === (string) ($class ?? '')) {
            return 'same';
        }
        $u = db()->prepare('UPDATE voters SET full_name = :f, class_name = :c WHERE id = :id');
        $u->execute(['f' => $name, 'c' => $class, 'id' => (int) $row['id']]);
        return 'updated';
    }

    // ------------------------------------------------------------------
    //  Pemilih di dalam satu pemilihan
    // ------------------------------------------------------------------

    /** @return array{0:string,1:array<string,mixed>} */
    private static function evWhere(int $electionId, string $q, string $filter): array
    {
        $w = ['ev.election_id = :e'];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2 OR v.class_name LIKE :q3)';
            $like = self::like($q);
            $p['q1'] = $like;
            $p['q2'] = $like;
            $p['q3'] = $like;
        }
        if ($filter === 'noqr') {
            $w[] = 'v.is_active = 1 AND NOT ' . self::HAS_QR;
        } elseif ($filter === 'hasqr') {
            $w[] = self::HAS_QR;
        } elseif ($filter === 'voted') {
            $w[] = self::HAS_VOTED;
        } elseif ($filter === 'notvoted') {
            $w[] = 'NOT ' . self::HAS_VOTED;
        }
        return [' WHERE ' . implode(' AND ', $w), $p];
    }

    public static function countInElection(int $electionId, string $q, string $filter): int
    {
        [$where, $params] = self::evWhere($electionId, $q, $filter);
        $st = db()->prepare('SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function inElection(int $electionId, string $q, string $filter, int $limit, int $offset): array
    {
        [$where, $params] = self::evWhere($electionId, $q, $filter);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $sql = 'SELECT ev.id AS ev_id, v.id AS voter_id, v.student_number, v.full_name, v.class_name, v.is_active,
                  (SELECT MAX(t.created_at) FROM qr_tokens t WHERE t.election_voter_id = ev.id AND t.revoked_at IS NULL) AS qr_at,
                  ' . self::HAS_VOTED . ' AS has_voted
                FROM election_voters ev JOIN voters v ON v.id = ev.voter_id' . $where
             . " ORDER BY v.class_name, v.full_name LIMIT {$limit} OFFSET {$offset}";
        $st = db()->prepare($sql);
        $st->execute($params);
        return $st->fetchAll();
    }

    /** @return array{total:int,active_total:int,with_qr:int,voted:int} */
    public static function electionStats(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT COUNT(*) AS total,
                    COALESCE(SUM(v.is_active = 1), 0) AS active_total,
                    COALESCE(SUM(v.is_active = 1 AND ' . self::HAS_QR . '), 0) AS with_qr,
                    COALESCE(SUM(' . self::HAS_VOTED . '), 0) AS voted
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id WHERE ev.election_id = :e'
        );
        $st->execute(['e' => $electionId]);
        $r = $st->fetch() ?: [];
        return [
            'total'        => (int) ($r['total'] ?? 0),
            'active_total' => (int) ($r['active_total'] ?? 0),
            'with_qr'      => (int) ($r['with_qr'] ?? 0),
            'voted'        => (int) ($r['voted'] ?? 0),
        ];
    }

    public static function countActiveInElection(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1'
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** Pemilih aktif di pemilihan ini yang belum punya QR aktif. */
    public static function countWithoutQr(int $electionId): int
    {
        $st = db()->prepare(
            'SELECT COUNT(*) FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 AND NOT ' . self::HAS_QR
        );
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    /** @return array{0:string,1:array<string,mixed>} */
    private static function availWhere(int $electionId, string $q, string $class): array
    {
        $w = [
            'v.is_active = 1',
            'NOT EXISTS (SELECT 1 FROM election_voters ev WHERE ev.election_id = :e AND ev.voter_id = v.id)',
        ];
        $p = ['e' => $electionId];
        if ($q !== '') {
            $w[] = '(v.full_name LIKE :q1 OR v.student_number LIKE :q2)';
            $like = self::like($q);
            $p['q1'] = $like;
            $p['q2'] = $like;
        }
        if ($class !== '') {
            $w[] = 'v.class_name = :cls';
            $p['cls'] = $class;
        }
        return [' WHERE ' . implode(' AND ', $w), $p];
    }

    public static function countAvailable(int $electionId, string $q, string $class): int
    {
        [$where, $params] = self::availWhere($electionId, $q, $class);
        $st = db()->prepare('SELECT COUNT(*) FROM voters v' . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function available(int $electionId, string $q, string $class, int $limit): array
    {
        [$where, $params] = self::availWhere($electionId, $q, $class);
        $limit = max(1, $limit);
        $st = db()->prepare(
            'SELECT v.id, v.student_number, v.full_name, v.class_name FROM voters v' . $where
            . " ORDER BY v.class_name, v.full_name LIMIT {$limit}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function addAll(int $electionId): int
    {
        $e = (int) $electionId;
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v WHERE v.is_active = 1"
        );
        $st->execute();
        return $st->rowCount();
    }

    public static function addByClass(int $electionId, string $class): int
    {
        $e = (int) $electionId;
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v
             WHERE v.is_active = 1 AND v.class_name = :c"
        );
        $st->execute(['c' => $class]);
        return $st->rowCount();
    }

    /** @param int[] $ids */
    public static function addSelected(int $electionId, array $ids): int
    {
        $ids = array_values(array_map('intval', $ids));
        if (!$ids) {
            return 0;
        }
        $e  = (int) $electionId;
        $in = implode(',', array_fill(0, count($ids), '?'));
        $st = db()->prepare(
            "INSERT IGNORE INTO election_voters (election_id, voter_id) SELECT {$e}, v.id FROM voters v
             WHERE v.is_active = 1 AND v.id IN ({$in})"
        );
        $st->execute($ids);
        return $st->rowCount();
    }

    /** Gagal (false) jika pemilih sudah memberikan suara. */
    public static function removeFromElection(int $evId, int $electionId): bool
    {
        $st = db()->prepare(
            'DELETE FROM election_voters WHERE id = :id AND election_id = :e
             AND NOT EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = :id2)'
        );
        $st->execute(['id' => $evId, 'e' => $electionId, 'id2' => $evId]);
        return $st->rowCount() === 1;
    }

    /**
     * Siapa yang perlu dibuatkan QR. Pemilih nonaktif dan yang sudah memilih tidak pernah ikut.
     * @param string $scope 'missing' (belum punya QR) | 'one' (satu pemilih) | 'all' (semua, terbitkan ulang)
     * @return array<int,array{ev_id:int,name:string,class_name:?string,nis:string}>
     */
    public static function qrTargets(int $electionId, string $scope, ?int $evId): array
    {
        $sql = 'SELECT ev.id AS ev_id, v.full_name AS name, v.class_name AS class_name, v.student_number AS nis
                FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
                WHERE ev.election_id = :e AND v.is_active = 1 AND NOT ' . self::HAS_VOTED;
        $params = ['e' => $electionId];
        if ($scope === 'missing') {
            $sql .= ' AND NOT ' . self::HAS_QR;
        } elseif ($scope === 'one') {
            $sql .= ' AND ev.id = :ev';
            $params['ev'] = (int) $evId;
        }
        $sql .= ' ORDER BY v.class_name, v.full_name';
        $st = db()->prepare($sql);
        $st->execute($params);
        return $st->fetchAll();
    }
}
'@

# =====================================================================
#  FILE: QRService (mengisi kerangka kosong Fase 01)
# =====================================================================

$F_QRService = @'
<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Services;

use Endroid\QrCode\Builder\Builder;
use Endroid\QrCode\Encoding\Encoding;
use Endroid\QrCode\ErrorCorrectionLevel;
use Endroid\QrCode\RoundBlockSizeMode;
use Endroid\QrCode\Writer\SvgWriter;

/**
 * QR Code pemilih.
 *  - Token acak (random_bytes) hanya ada di memori saat QR dibuat dan dicetak.
 *  - Di database hanya disimpan HMAC-SHA256 dari token (dikunci dengan TOKEN_PEPPER di .env).
 *  - QR berisi alamat: {alamat website}/v/{token}
 */
final class QRService
{
    private const QUIET = 3;   // lebar "pinggiran putih" di sekeliling QR (satuan kotak kecil)

    public static function newToken(): string
    {
        return bin2hex(random_bytes(max(16, (int) config('security.token_bytes', 32))));
    }

    public static function isWellFormed(string $token): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32,128}$/', $token);
    }

    public static function hash(string $token): string
    {
        $pepper = (string) config('security.token_pepper', '');
        if ($pepper === '') {
            throw new \RuntimeException('TOKEN_PEPPER di file .env masih kosong.');
        }
        return hash_hmac('sha256', $token, $pepper);
    }

    /** Alamat dasar yang disarankan, diambil dari alamat yang sedang dipakai admin. */
    public static function defaultBaseUrl(): string
    {
        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (string) ($_SERVER['SERVER_PORT'] ?? '') === '443';
        $host  = (string) ($_SERVER['HTTP_HOST'] ?? 'localhost');
        return ($https ? 'https' : 'http') . '://' . $host . base_url();
    }

    /** Memeriksa alamat dasar isian admin. Mengembalikan alamat bersih atau null jika tidak valid. */
    public static function sanitizeBase(string $value): ?string
    {
        $value = rtrim(trim($value), '/');
        if ($value === '' || strlen($value) > 200) {
            return null;
        }
        if (!preg_match('#^https?://[A-Za-z0-9.\-]+(:\d{1,5})?(/[A-Za-z0-9._~\-/]*)?$#', $value)) {
            return null;
        }
        return $value;
    }

    public static function urlFor(string $base, string $token): string
    {
        return rtrim($base, '/') . '/v/' . $token;
    }

    // ------------------------------------------------------------------
    //  Gambar QR
    // ------------------------------------------------------------------

    /** QR sebagai SVG ringkas (siap ditempel langsung di HTML). */
    public static function svg(string $data): string
    {
        $result = self::build($data);
        try {
            $matrix = $result->getMatrix();
            $n = (int) $matrix->getBlockCount();
            $path = '';
            for ($y = 0; $y < $n; $y++) {
                $x = 0;
                while ($x < $n) {
                    if ((int) $matrix->getBlockValue($y, $x) === 1) {
                        $start = $x;
                        while ($x < $n && (int) $matrix->getBlockValue($y, $x) === 1) {
                            $x++;
                        }
                        $len = $x - $start;
                        $path .= 'M' . $start . ' ' . $y . 'h' . $len . 'v1h-' . $len . 'z';
                    } else {
                        $x++;
                    }
                }
            }
            $m  = self::QUIET;
            $vb = $n + 2 * $m;
            return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' . $vb . ' ' . $vb . '" shape-rendering="crispEdges" role="img" aria-label="QR Code pemilih">'
                . '<rect width="' . $vb . '" height="' . $vb . '" fill="#fff"/>'
                . '<path transform="translate(' . $m . ' ' . $m . ')" d="' . $path . '" fill="#000"/></svg>';
        } catch (\Throwable $e) {
            return self::cleanSvg($result->getString());
        }
    }

    private static function build(string $data)
    {
        if (!class_exists(Builder::class)) {
            throw new \RuntimeException('Library QR Code belum terpasang. Jalankan: composer install');
        }
        $ctor = (new \ReflectionClass(Builder::class))->getConstructor();
        if ($ctor !== null && $ctor->isPublic() && $ctor->getNumberOfParameters() > 0) {
            // endroid/qr-code 5.1 ke atas
            $builder = new Builder(
                writer: new SvgWriter(),
                data: $data,
                encoding: new Encoding('UTF-8'),
                errorCorrectionLevel: ErrorCorrectionLevel::Medium,
                size: 300,
                margin: 0,
                roundBlockSizeMode: RoundBlockSizeMode::None,
            );
            return $builder->build();
        }
        // endroid/qr-code 5.0
        return Builder::create()
            ->writer(new SvgWriter())
            ->data($data)
            ->encoding(new Encoding('UTF-8'))
            ->errorCorrectionLevel(ErrorCorrectionLevel::Medium)
            ->size(300)
            ->margin(0)
            ->roundBlockSizeMode(RoundBlockSizeMode::None)
            ->build();
    }

    private static function cleanSvg(string $svg): string
    {
        $svg = (string) preg_replace('/^\s*<\?xml[^>]*\?>\s*/', '', $svg);
        if (preg_match('/<svg\b[^>]*>/', $svg, $m) && !str_contains($m[0], 'viewBox')
            && preg_match('/width="(\d+)/', $m[0], $w) && preg_match('/height="(\d+)/', $m[0], $h)) {
            $svg = str_replace($m[0], substr($m[0], 0, -1) . ' viewBox="0 0 ' . $w[1] . ' ' . $h[1] . '">', $svg);
        }
        return $svg;
    }

    // ------------------------------------------------------------------
    //  Penerbitan token
    // ------------------------------------------------------------------

    /**
     * Menerbitkan token baru untuk tiap target (token lama yang masih aktif dicabut) dan langsung
     * membuat gambar QR-nya. Semuanya dalam satu transaksi: jika ada yang gagal, semuanya dibatalkan.
     * Token asli TIDAK dikembalikan dan TIDAK disimpan; hanya hash-nya yang masuk database.
     *
     * @param array<int,array{ev_id:int,name:string,class_name:?string,nis:string}> $targets
     * @return array<int,array<string,mixed>> target + kunci 'qr_html'
     */
    public static function issue(array $targets, string $expiresAt, string $base): array
    {
        $pdo = db();
        $out = [];
        $pdo->beginTransaction();
        try {
            $rev = $pdo->prepare('UPDATE qr_tokens SET revoked_at = NOW() WHERE election_voter_id = :ev AND revoked_at IS NULL');
            $ins = $pdo->prepare('INSERT INTO qr_tokens (election_voter_id, token_hash, expires_at) VALUES (:ev, :h, :x)');
            foreach ($targets as $t) {
                $token = self::newToken();
                $rev->execute(['ev' => (int) $t['ev_id']]);
                $ins->execute(['ev' => (int) $t['ev_id'], 'h' => self::hash($token), 'x' => $expiresAt]);
                $t['qr_html'] = self::svg(self::urlFor($base, $token));
                $out[] = $t;
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        return $out;
    }

    // ------------------------------------------------------------------
    //  Pemeriksaan token (dipakai halaman /v/{token})
    // ------------------------------------------------------------------

    public static function lookup(string $token): ?array
    {
        $st = db()->prepare(
            'SELECT t.expires_at, t.revoked_at, ev.id AS ev_id,
                    v.full_name, v.class_name, v.is_active AS voter_active,
                    e.id AS election_id, e.election_name, e.status AS election_status, e.start_at, e.end_at,
                    EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id) AS has_voted
             FROM qr_tokens t
             JOIN election_voters ev ON ev.id = t.election_voter_id
             JOIN voters v ON v.id = ev.voter_id
             JOIN elections e ON e.id = ev.election_id
             WHERE t.token_hash = :h LIMIT 1'
        );
        $st->execute(['h' => self::hash($token)]);
        $row = $st->fetch();
        return $row ?: null;
    }

    /** @return string ok | revoked | expired | inactive | voted | closed | notstarted */
    public static function state(array $r): string
    {
        if ($r['revoked_at'] !== null) {
            return 'revoked';
        }
        if (strtotime((string) $r['expires_at']) < time()) {
            return 'expired';
        }
        if ((int) $r['voter_active'] !== 1) {
            return 'inactive';
        }
        if ((int) $r['has_voted'] === 1) {
            return 'voted';
        }
        $s = (string) $r['election_status'];
        if (in_array($s, ['closed', 'published'], true)) {
            return 'closed';
        }
        if ($s !== 'active') {
            return 'notstarted';
        }
        if (time() > strtotime((string) $r['end_at'])) {
            return 'closed';
        }
        return 'ok';
    }

    // ------------------------------------------------------------------
    //  Pembatas percobaan gagal (per IP)
    // ------------------------------------------------------------------

    public static function isThrottled(string $ip): bool
    {
        $max = max(5, (int) config('security.qr_max_failures_ip', 60));
        $st = db()->prepare(
            "SELECT COUNT(*) FROM login_attempts
             WHERE attempt_type = 'qr' AND success = 0 AND ip_address = :ip AND created_at > (NOW() - INTERVAL 10 MINUTE)"
        );
        $st->execute(['ip' => $ip]);
        return (int) $st->fetchColumn() >= $max;
    }

    public static function recordFailure(string $ip): void
    {
        $st = db()->prepare("INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES ('qr', 'qr', :ip, 0)");
        $st->execute(['ip' => $ip]);
    }
}
'@

# =====================================================================
#  FILE: CONTROLLER
# =====================================================================

$F_VoterController = @'
<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Voter;
use App\Services\AuditService;

final class VoterController
{
    private const MAX_IMPORT_ROWS  = 2000;
    private const MAX_IMPORT_BYTES = 1048576;   // 1 MB

    public function index(): void
    {
        $q      = self::get('q', 100);
        $class  = self::get('class', 30);
        $status = self::get('status', 10);
        if (!in_array($status, ['active', 'inactive'], true)) {
            $status = '';
        }

        $total = Voter::count($q, $class, $status);
        $pages = max(1, (int) ceil($total / Voter::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        View::render('voters/index', [
            'title'   => 'Data Pemilih',
            'rows'    => Voter::search($q, $class, $status, Voter::PER_PAGE, ($page - 1) * Voter::PER_PAGE),
            'classes' => Voter::classes(),
            'summary' => Voter::summary(),
            'q'       => $q,
            'class'   => $class,
            'status'  => $status,
            'total'   => $total,
            'page'    => $page,
            'pages'   => $pages,
        ], 'main');
    }

    public function create(): void
    {
        View::render('voters/form', [
            'title'   => 'Tambah Pemilih',
            'row'     => null,
            'classes' => Voter::classes(),
            'action'  => '/voters',
        ], 'main');
    }

    public function store(): void
    {
        $errors = [];
        [$nis, $name, $class] = self::readForm($errors);
        if (!$errors && Voter::numberExists($nis, null)) {
            $errors[] = 'NIS ' . $nis . ' sudah terdaftar.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/voters/create');
        }

        try {
            $id = Voter::create($nis, $name, $class);
        } catch (\Throwable $e) {
            error_log('[voter] ' . $e->getMessage());
            flash('error', 'Data pemilih gagal disimpan. NIS mungkin sudah dipakai.');
            redirect('/voters/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('voter_created', 'voter', (string) $id, 'Menambah pemilih NIS ' . $nis);
        flash('success', 'Pemilih ' . $name . ' ditambahkan.');
        redirect('/voters');
    }

    public function edit(string $id): void
    {
        $row = $this->find($id);
        View::render('voters/form', [
            'title'   => 'Ubah Pemilih',
            'row'     => $row,
            'classes' => Voter::classes(),
            'action'  => '/voters/' . (int) $row['id'] . '/update',
        ], 'main');
    }

    public function update(string $id): void
    {
        $row    = $this->find($id);
        $errors = [];
        [$nis, $name, $class] = self::readForm($errors);
        if (!$errors && Voter::numberExists($nis, (int) $row['id'])) {
            $errors[] = 'NIS ' . $nis . ' sudah dipakai pemilih lain.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/voters/' . (int) $row['id'] . '/edit');
        }

        try {
            Voter::update((int) $row['id'], $nis, $name, $class);
        } catch (\Throwable $e) {
            error_log('[voter] ' . $e->getMessage());
            flash('error', 'Perubahan gagal disimpan.');
            redirect('/voters/' . (int) $row['id'] . '/edit');
        }

        unset($_SESSION['_old']);
        AuditService::log('voter_updated', 'voter', (string) $row['id'], 'Mengubah pemilih NIS ' . $nis);
        flash('success', 'Data pemilih disimpan.');
        redirect('/voters');
    }

    public function toggle(string $id): void
    {
        $row    = $this->find($id);
        $enable = (int) $row['is_active'] !== 1;
        Voter::setActive((int) $row['id'], $enable);
        AuditService::log(
            $enable ? 'voter_activated' : 'voter_deactivated',
            'voter',
            (string) $row['id'],
            ($enable ? 'Mengaktifkan' : 'Menonaktifkan') . ' pemilih NIS ' . $row['student_number']
        );
        flash('success', $row['full_name'] . ($enable ? ' diaktifkan.' : ' dinonaktifkan. Pemilih ini tidak dapat memilih.'));
        redirect('/voters');
    }

    public function destroy(string $id): void
    {
        $row = $this->find($id);
        if (!Voter::delete((int) $row['id'])) {
            flash('error', 'Pemilih sudah terdaftar di sebuah pemilihan sehingga tidak boleh dihapus. Nonaktifkan saja.');
            redirect('/voters');
        }
        AuditService::log('voter_deleted', 'voter', (string) $row['id'], 'Menghapus pemilih NIS ' . $row['student_number']);
        flash('success', 'Pemilih ' . $row['full_name'] . ' dihapus.');
        redirect('/voters');
    }

    // ------------------------------------------------------------------
    //  Impor dan template CSV
    // ------------------------------------------------------------------

    public function importForm(): void
    {
        View::render('voters/import', ['title' => 'Impor Pemilih'], 'main');
    }

    public function template(): void
    {
        session_write_close();
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="template-pemilih.csv"');
        echo "\xEF\xBB\xBF" . "nis;nama;kelas\r\n2025-0001;Contoh Siswa Satu;X IPA 1\r\n2025-0002;Contoh Siswa Dua;X IPS 2\r\n";
        exit;
    }

    public function import(): void
    {
        $back = '/voters/import';
        $f = $_FILES['csv'] ?? null;
        if (!is_array($f) || !isset($f['error']) || is_array($f['error']) || (int) $f['error'] === UPLOAD_ERR_NO_FILE) {
            flash('error', 'Pilih berkas CSV terlebih dahulu.');
            redirect($back);
        }
        if ((int) $f['error'] !== UPLOAD_ERR_OK) {
            flash('error', 'Berkas gagal diunggah (kode ' . (int) $f['error'] . '). Periksa batas upload_max_filesize di php.ini.');
            redirect($back);
        }
        $size = (int) ($f['size'] ?? 0);
        if ($size < 1 || $size > self::MAX_IMPORT_BYTES) {
            flash('error', 'Ukuran berkas harus antara 1 byte dan 1 MB.');
            redirect($back);
        }
        $ext = strtolower(pathinfo((string) ($f['name'] ?? ''), PATHINFO_EXTENSION));
        if (!in_array($ext, ['csv', 'txt'], true)) {
            flash('error', 'Berkas harus berekstensi .csv. Di Excel pilih "Save As" lalu jenis "CSV (Comma delimited)".');
            redirect($back);
        }
        if (!is_uploaded_file((string) $f['tmp_name'])) {
            flash('error', 'Berkas unggahan tidak valid.');
            redirect($back);
        }

        $parsed = self::parseCsv((string) $f['tmp_name']);
        if ($parsed['error'] !== null) {
            flash('error', $parsed['error']);
            redirect($back);
        }

        $added = 0;
        $updated = 0;
        $same = 0;
        $bad = [];
        $seen = [];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            foreach ($parsed['rows'] as $r) {
                $nis = (string) $r['nis'];
                $name = (string) $r['name'];
                $class = (string) $r['class'];
                $problem = null;
                if (!self::validNis($nis)) {
                    $problem = 'NIS tidak valid (3-30 karakter: huruf, angka, titik, strip, garis miring)';
                } elseif (mb_strlen($name) < 3 || mb_strlen($name) > 120) {
                    $problem = 'nama harus 3-120 karakter';
                } elseif (mb_strlen($class) > 30) {
                    $problem = 'kelas maksimal 30 karakter';
                } elseif (isset($seen[strtolower($nis)])) {
                    $problem = 'NIS ' . $nis . ' muncul dua kali di berkas';
                }
                if ($problem !== null) {
                    $bad[] = 'Baris ' . (int) $r['line'] . ': ' . $problem . '.';
                    continue;
                }
                $seen[strtolower($nis)] = true;
                $res = Voter::upsert($nis, $name, $class !== '' ? $class : null);
                if ($res === 'added') {
                    $added++;
                } elseif ($res === 'updated') {
                    $updated++;
                } else {
                    $same++;
                }
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            error_log('[voter-import] ' . $e->getMessage());
            flash('error', 'Impor gagal dan dibatalkan seluruhnya. Tidak ada data yang berubah.');
            redirect($back);
        }

        AuditService::log('voters_imported', 'voter', null, "Impor CSV: {$added} baru, {$updated} diperbarui, {$same} tidak berubah, " . count($bad) . ' dilewati');
        flash('success', "Impor selesai: {$added} pemilih baru, {$updated} diperbarui, {$same} tidak berubah, " . count($bad) . ' baris dilewati.');
        if ($bad) {
            $shown = array_slice($bad, 0, 10);
            if (count($bad) > 10) {
                $shown[] = '... dan ' . (count($bad) - 10) . ' baris lainnya.';
            }
            flash('error', implode("\n", $shown));
        }
        redirect('/voters');
    }

    // ------------------------------------------------------------------

    private function find(string $id): array
    {
        $row = ctype_digit($id) ? Voter::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilih tidak ditemukan.');
        }
        return $row;
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    private static function validNis(string $nis): bool
    {
        return (bool) preg_match('#^[A-Za-z0-9._/-]{3,30}$#', $nis);
    }

    /** @return array{0:string,1:string,2:?string} */
    private static function readForm(array &$errors): array
    {
        $nis   = Input::str('student_number');
        $name  = (string) preg_replace('/\s+/u', ' ', Input::str('full_name'));
        $class = (string) preg_replace('/\s+/u', ' ', Input::str('class_name'));
        $_SESSION['_old'] = ['student_number' => $nis, 'full_name' => $name, 'class_name' => $class];

        if (!self::validNis($nis)) {
            $errors[] = 'NIS 3-30 karakter: huruf, angka, titik, strip, atau garis miring.';
        }
        $len = mb_strlen($name);
        if ($len < 3 || $len > 120) {
            $errors[] = 'Nama lengkap 3-120 karakter.';
        }
        if (mb_strlen($class) > 30) {
            $errors[] = 'Kelas maksimal 30 karakter.';
        }
        return [$nis, $name, $class !== '' ? $class : null];
    }

    /** @return array{rows:array<int,array<string,mixed>>,error:?string} */
    private static function parseCsv(string $path): array
    {
        $raw = @file_get_contents($path);
        if ($raw === false || trim($raw) === '') {
            return ['rows' => [], 'error' => 'Berkas kosong atau tidak bisa dibaca.'];
        }
        if (str_starts_with($raw, "\xEF\xBB\xBF")) {
            $raw = substr($raw, 3);
        }
        if (!mb_check_encoding($raw, 'UTF-8')) {
            $raw = mb_convert_encoding($raw, 'UTF-8', 'Windows-1252');
        }

        $lines = preg_split('/\r\n|\r|\n/', $raw) ?: [];
        $delim = null;
        $first = true;
        $rows  = [];
        foreach ($lines as $i => $line) {
            if (trim($line) === '') {
                continue;
            }
            if ($delim === null) {
                $delim = substr_count($line, ';') > substr_count($line, ',') ? ';' : ',';
                if (substr_count($line, "\t") > substr_count($line, $delim)) {
                    $delim = "\t";
                }
            }
            $cols = array_map(static fn($c) => trim((string) $c), str_getcsv($line, $delim, '"', ''));
            if ($first) {
                $first = false;
                if (preg_match('/nama|name/i', $cols[1] ?? '')) {
                    continue;   // baris judul kolom dilewati
                }
            }
            $rows[] = [
                'line'  => $i + 1,
                'nis'   => $cols[0] ?? '',
                'name'  => (string) preg_replace('/\s+/u', ' ', $cols[1] ?? ''),
                'class' => (string) preg_replace('/\s+/u', ' ', $cols[2] ?? ''),
            ];
            if (count($rows) > self::MAX_IMPORT_ROWS) {
                return ['rows' => [], 'error' => 'Maksimal ' . self::MAX_IMPORT_ROWS . ' baris per impor. Pecah berkas menjadi beberapa bagian.'];
            }
        }
        if (!$rows) {
            return ['rows' => [], 'error' => 'Tidak ada baris data di berkas.'];
        }
        return ['rows' => $rows, 'error' => null];
    }
}
'@

$F_ElectionVoterController = @'
<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\CardDesign;
use App\Models\Election;
use App\Models\Voter;
use App\Services\AuditService;
use App\Services\QRService;

/** Pemilih di dalam satu pemilihan: daftar, tambah, hapus, dan penerbitan QR Code. */
final class ElectionVoterController
{
    private const PER_PAGE = 50;

    public function index(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q      = self::get('q', 100);
        $filter = self::get('filter', 10);
        if (!in_array($filter, ['noqr', 'hasqr', 'voted', 'notvoted'], true)) {
            $filter = '';
        }

        $total = Voter::countInElection($eid, $q, $filter);
        $pages = max(1, (int) ceil($total / self::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        // Kunci sekali pakai: mencegah QR diterbitkan dua kali karena halaman di-refresh.
        $batch = bin2hex(random_bytes(16));
        $_SESSION['_qr_batch'] = $batch;

        View::render('evoters/index', [
            'title'   => 'Pemilih dan QR',
            'e'       => $e,
            'open'    => self::isOpen($e),
            'stats'   => Voter::electionStats($eid),
            'rows'    => Voter::inElection($eid, $q, $filter, self::PER_PAGE, ($page - 1) * self::PER_PAGE),
            'q'       => $q,
            'filter'  => $filter,
            'total'   => $total,
            'page'    => $page,
            'pages'   => $pages,
            'batch'   => $batch,
            'baseUrl' => QRService::defaultBaseUrl(),
            'design'  => CardDesign::forElection($eid),
        ], 'main');
    }

    public function addForm(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        $q     = self::get('q', 100);
        $class = self::get('class', 30);

        View::render('evoters/add', [
            'title'          => 'Tambah Pemilih ke Pemilihan',
            'e'              => $e,
            'q'              => $q,
            'class'          => $class,
            'classes'        => Voter::classes(),
            'available'      => Voter::available($eid, $q, $class, 300),
            'availableTotal' => Voter::countAvailable($eid, $q, $class),
            'allAvailable'   => Voter::countAvailable($eid, '', ''),
        ], 'main');
    }

    public function add(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        $back = '/elections/' . $eid . '/voters/add';
        $mode = Input::str('mode');

        if ($mode === 'all') {
            $n = Voter::addAll($eid);
        } elseif ($mode === 'class') {
            $class = Input::str('class_name');
            if ($class === '' || !in_array($class, Voter::classes(), true)) {
                flash('error', 'Pilih kelas yang tersedia.');
                redirect($back);
            }
            $n = Voter::addByClass($eid, $class);
        } elseif ($mode === 'selected') {
            $ids = self::ids('ids');
            if (!$ids) {
                flash('error', 'Centang minimal satu pemilih.');
                redirect($back);
            }
            $n = Voter::addSelected($eid, $ids);
        } else {
            flash('error', 'Pilih cara menambahkan pemilih.');
            redirect($back);
        }

        AuditService::log('election_voters_added', 'election', (string) $eid, $n . ' pemilih ditambahkan (' . $mode . ') ke ' . $e['election_code']);
        flash('success', $n . ' pemilih ditambahkan ke pemilihan ini.' . ($n > 0 ? ' Jangan lupa membuat QR Code untuk mereka.' : ''));
        redirect('/elections/' . $eid . '/voters');
    }

    public function remove(string $id, string $evid): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        if (!ctype_digit($evid) || !Voter::removeFromElection((int) $evid, $eid)) {
            flash('error', 'Pemilih tidak dapat dihapus dari pemilihan (sudah memberikan suara atau tidak ditemukan).');
            redirect('/elections/' . $eid . '/voters');
        }
        AuditService::log('election_voter_removed', 'election', (string) $eid, 'Mengeluarkan satu pemilih dari ' . $e['election_code']);
        flash('success', 'Pemilih dikeluarkan dari pemilihan ini.');
        redirect('/elections/' . $eid . '/voters');
    }

    /** Menerbitkan QR lalu LANGSUNG menampilkan halaman cetak (token asli tidak pernah disimpan). */
    public function generate(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/voters';
        $this->mustBeOpen($e);

        $real = (string) ($_SESSION['_qr_batch'] ?? '');
        unset($_SESSION['_qr_batch']);
        if ($real === '' || !hash_equals($real, Input::str('batch'))) {
            flash('error', 'Permintaan ini sudah diproses atau kedaluwarsa (mungkin halaman di-refresh). Periksa daftar di bawah lalu coba lagi.');
            redirect($back);
        }

        $scope = Input::str('scope');
        if (!in_array($scope, ['missing', 'one', 'all'], true)) {
            flash('error', 'Pilihan penerbitan QR tidak valid.');
            redirect($back);
        }
        $evId = null;
        if ($scope === 'one') {
            $x = Input::str('ev_id');
            if (!ctype_digit($x)) {
                flash('error', 'Pemilih tidak valid.');
                redirect($back);
            }
            $evId = (int) $x;
        }
        $base = QRService::sanitizeBase(Input::str('base_url'));
        if ($base === null) {
            flash('error', 'Alamat website untuk QR tidak valid. Contoh: https://evoting.sekolah.sch.id');
            redirect($back);
        }

        $targets = Voter::qrTargets($eid, $scope, $evId);
        if (!$targets) {
            flash('error', 'Tidak ada pemilih yang perlu dibuatkan QR Code.');
            redirect($back);
        }

        @set_time_limit(180);
        $expires = date('Y-m-d H:i:s', strtotime((string) $e['end_at'] . ' +1 day'));
        try {
            $cards = QRService::issue($targets, $expires, $base);
        } catch (\Throwable $ex) {
            error_log('[qr] ' . $ex->getMessage());
            flash('error', 'QR Code gagal dibuat dan dibatalkan seluruhnya. Pesan: ' . $ex->getMessage());
            redirect($back);
        }

        AuditService::log('qr_issued', 'election', (string) $eid, count($cards) . ' QR Code diterbitkan (' . $scope . ') untuk ' . $e['election_code']);

        $design = CardDesign::forElection($eid);
        $sheet  = [];
        foreach ($cards as $c) {
            $sheet[] = [
                'name'     => (string) $c['name'],
                'class'    => (string) ($c['class_name'] ?? ''),
                'nis'      => (string) $c['nis'],
                'election' => (string) $e['election_name'],
                'qr_html'  => (string) $c['qr_html'],
            ];
        }

        View::render('qr/print', [
            'title'     => 'Cetak Kartu Login',
            'e'         => $e,
            'design'    => $design,
            'cards'     => $sheet,
            'back'      => url($back),
            'designCss' => url('/elections/' . $eid . '/card.css') . '?v=' . rawurlencode((string) $design['updated_at']),
        ], 'print');
    }

    // ------------------------------------------------------------------

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function isOpen(array $e): bool
    {
        return in_array((string) $e['status'], ['draft', 'scheduled', 'active'], true);
    }

    private function mustBeOpen(array $e): void
    {
        if (!self::isOpen($e)) {
            flash('error', 'Pemilihan sudah ditutup. Daftar pemilih dan QR Code tidak dapat diubah lagi.');
            redirect('/elections/' . (int) $e['id'] . '/voters');
        }
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    /** @return int[] */
    private static function ids(string $key): array
    {
        $a = $_POST[$key] ?? null;
        if (!is_array($a)) {
            return [];
        }
        $out = [];
        foreach ($a as $v) {
            if (is_string($v) && ctype_digit($v) && strlen($v) <= 10) {
                $out[(int) $v] = true;
            }
            if (count($out) >= 2000) {
                break;
            }
        }
        return array_keys($out);
    }
}
'@

$F_QrController = @'
<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\QRService;

/**
 * Halaman publik yang dibuka saat QR Code di-scan: /v/{token}.
 * Fase 05: hanya MEMERIKSA QR (tidak mengubah apa pun). Fase 06 mengganti ini dengan halaman memilih.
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

        $this->show(QRService::state($row), $row, 200);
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

# =====================================================================
#  FILE: TAMPILAN (VIEW)
# =====================================================================

$V_VotersIndex = @'
<?php // NESTA-FASE05
$pageUrl = static function (int $n) use ($q, $class, $status): string {
    $params = ['page' => $n];
    if ($q !== '')      { $params['q'] = $q; }
    if ($class !== '')  { $params['class'] = $class; }
    if ($status !== '') { $params['status'] = $status; }
    return url('/voters') . '?' . http_build_query($params);
};
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Data Pemilih</h2>
    <p class="text-secondary mb-0">
      Daftar siswa yang dapat menjadi pemilih. Satu data pemilih bisa dipakai di banyak pemilihan.
      Total <?= (int) $summary['total'] ?> siswa, <?= (int) $summary['active_total'] ?> aktif.
    </p>
  </div>
  <div class="d-flex flex-wrap gap-2">
    <a class="btn btn-outline-light" href="<?= e(url('/voters/import')) ?>">Impor CSV</a>
    <a class="btn btn-nesta" href="<?= e(url('/voters/create')) ?>">+ Tambah Pemilih</a>
  </div>
</div>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/voters')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NIS">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="class">
        <option value="">Semua kelas</option>
        <?php foreach ($classes as $c): ?>
          <option value="<?= e($c) ?>"<?= $class === $c ? ' selected' : '' ?>><?= e($c) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-2">
      <select class="form-select" name="status">
        <option value="">Semua status</option>
        <option value="active"<?= $status === 'active' ? ' selected' : '' ?>>Aktif</option>
        <option value="inactive"<?= $status === 'inactive' ? ' selected' : '' ?>>Nonaktif</option>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $class !== '' || $status !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/voters')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> pemilih ditemukan. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>NIS</th><th>Nama</th><th>Kelas</th><th>Status</th><th class="text-center">Pemilihan</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Belum ada data pemilih. Klik "Tambah Pemilih" atau "Impor CSV".</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $vid = (int) $r['id']; ?>
        <tr>
          <td><code><?= e($r['student_number']) ?></code></td>
          <td><?= e($r['full_name']) ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ((int) $r['is_active'] === 1): ?><span class="badge text-bg-success">Aktif</span>
            <?php else: ?><span class="badge text-bg-secondary">Nonaktif</span><?php endif; ?>
          </td>
          <td class="text-center"><?= (int) $r['election_count'] ?></td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/voters/' . $vid . '/edit')) ?>">Ubah</a>
            <form method="post" action="<?= e(url('/voters/' . $vid . '/toggle')) ?>" class="d-inline"
                  data-confirm="<?= (int) $r['is_active'] === 1 ? 'Nonaktifkan pemilih ini? Ia tidak akan bisa memilih.' : 'Aktifkan pemilih ini?' ?>">
              <?= csrf_field() ?>
              <button type="submit" class="btn btn-sm <?= (int) $r['is_active'] === 1 ? 'btn-outline-warning' : 'btn-outline-success' ?>">
                <?= (int) $r['is_active'] === 1 ? 'Nonaktifkan' : 'Aktifkan' ?>
              </button>
            </form>
            <?php if ((int) $r['election_count'] === 0): ?>
              <form method="post" action="<?= e(url('/voters/' . $vid . '/delete')) ?>" class="d-inline"
                    data-confirm="Hapus pemilih ini? Tindakan ini tidak dapat dibatalkan.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
              </form>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<?php if ($pages > 1): ?>
  <nav class="d-flex justify-content-between align-items-center mt-3" aria-label="Halaman">
    <?php if ($page > 1): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page - 1)) ?>">&larr; Sebelumnya</a><?php else: ?><span></span><?php endif; ?>
    <?php if ($page < $pages): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page + 1)) ?>">Berikutnya &rarr;</a><?php else: ?><span></span><?php endif; ?>
  </nav>
<?php endif; ?>
'@

$V_VotersForm = @'
<?php // NESTA-FASE05
$isEdit = $row !== null;
$hasOld = !empty($_SESSION['_old']);
$nisVal   = $hasOld ? old('student_number') : (string) ($row['student_number'] ?? '');
$nameVal  = $hasOld ? old('full_name')      : (string) ($row['full_name'] ?? '');
$classVal = $hasOld ? old('class_name')     : (string) ($row['class_name'] ?? '');
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/voters')) ?>">&larr; Kembali ke data pemilih</a></div>
    <div class="glass p-4">
      <h2 class="h4 mb-3"><?= $isEdit ? 'Ubah Pemilih' : 'Tambah Pemilih' ?></h2>
      <form method="post" action="<?= e(url($action)) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="student_number" class="form-label">NIS</label>
          <input type="text" class="form-control" id="student_number" name="student_number" maxlength="30"
                 value="<?= e($nisVal) ?>" required autofocus autocomplete="off">
          <div class="form-text">3-30 karakter: huruf, angka, titik, strip, atau garis miring. Harus unik.</div>
        </div>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120" value="<?= e($nameVal) ?>" required>
        </div>
        <div class="mb-4">
          <label for="class_name" class="form-label">Kelas <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control w-input-md" id="class_name" name="class_name" maxlength="30"
                 value="<?= e($classVal) ?>" list="class-list" autocomplete="off">
          <datalist id="class-list">
            <?php foreach ($classes as $c): ?><option value="<?= e($c) ?>"><?php endforeach; ?>
          </datalist>
          <div class="form-text">Tulis kelas dengan format yang sama untuk semua siswa (contoh: X IPA 1) agar fitur "tambah per kelas" bekerja.</div>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan</button>
          <a class="btn btn-outline-light" href="<?= e(url('/voters')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>
'@

$V_VotersImport = @'
<?php // NESTA-FASE05 ?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/voters')) ?>">&larr; Kembali ke data pemilih</a></div>
    <div class="glass p-4 mb-3">
      <h2 class="h4 mb-2">Impor Pemilih dari CSV</h2>
      <p class="text-secondary">Cara termudah memasukkan ratusan siswa sekaligus.</p>
      <ol class="mb-3">
        <li>Unduh <a href="<?= e(url('/voters/template.csv')) ?>">template CSV</a> lalu buka di Excel.</li>
        <li>Isi 3 kolom: <code>nis</code>, <code>nama</code>, <code>kelas</code>. Satu siswa per baris. Baris judul boleh dibiarkan.</li>
        <li>Simpan dengan <strong>Save As</strong>, jenis <strong>CSV (Comma delimited)</strong> atau <strong>CSV UTF-8</strong>.</li>
        <li>Unggah berkas di bawah ini.</li>
      </ol>
      <ul class="small text-secondary">
        <li>Maksimal 2000 baris dan 1 MB per berkas.</li>
        <li>NIS yang sudah ada tidak dobel: nama dan kelasnya diperbarui.</li>
        <li>Baris yang salah dilewati dan ditampilkan alasannya; baris yang benar tetap masuk.</li>
        <li>Pemisah kolom koma (,) atau titik koma (;) dikenali otomatis.</li>
      </ul>

      <form method="post" action="<?= e(url('/voters/import')) ?>" enctype="multipart/form-data" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="csv" class="form-label">Berkas CSV</label>
          <input type="file" class="form-control" id="csv" name="csv" accept=".csv,text/csv,text/plain" required>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Mengimpor...">Impor Sekarang</button>
          <a class="btn btn-outline-light" href="<?= e(url('/voters')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>
'@

$V_EVotersIndex = @'
<?php // NESTA-FASE05
$id   = (int) $e['id'];
$noQr = max(0, (int) $stats['active_total'] - (int) $stats['with_qr']);
$pageUrl = static function (int $n) use ($id, $q, $filter): string {
    $params = ['page' => $n];
    if ($q !== '')      { $params['q'] = $q; }
    if ($filter !== '') { $params['filter'] = $filter; }
    return url('/elections/' . $id . '/voters') . '?' . http_build_query($params);
};
$isLocal = (bool) preg_match('#^https?://(localhost|127\.|10\.|192\.168\.|[^/]*\.test)#i', $baseUrl);
$filters = ['' => 'Semua', 'noqr' => 'Belum punya QR', 'hasqr' => 'Sudah punya QR', 'voted' => 'Sudah memilih', 'notvoted' => 'Belum memilih'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilih dan QR Code</h2>
    <p class="text-secondary mb-0">
      <?= e($e['election_name']) ?> &middot;
      <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>
    </p>
  </div>
  <?php if ($open): ?>
    <a class="btn btn-nesta" href="<?= e(url('/elections/' . $id . '/voters/add')) ?>">+ Tambah Pemilih</a>
  <?php endif; ?>
</div>

<?php if (!$open): ?>
  <div class="alert alert-secondary" role="alert">Pemilihan sudah ditutup. Daftar pemilih dan QR Code terkunci.</div>
<?php endif; ?>

<div class="row g-3 mb-3">
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['total'] ?></div><div class="stat-label">Terdaftar di pemilihan ini</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['active_total'] ?></div><div class="stat-label">Pemilih aktif</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['with_qr'] ?></div><div class="stat-label">Sudah punya QR (belum: <?= $noQr ?>)</div></div></div>
  <div class="col-6 col-lg-3"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $stats['voted'] ?></div><div class="stat-label">Sudah memilih</div></div></div>
</div>

<?php if ($open): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Buat dan cetak QR Code</h3>
  <p class="text-secondary small">
    Setelah klik tombol, halaman cetak kartu tampil <strong>satu kali saja</strong>. QR tidak bisa ditampilkan lagi
    (demi keamanan, server hanya menyimpan kode acak yang sudah diacak). Jika kartu hilang, gunakan "Terbitkan ulang" pada pemilih itu.
    <?php if (!$design['exists']): ?>
      Desain kartu belum pernah disimpan, jadi kartu memakai desain awal.
      <a href="<?= e(url('/elections/' . $id . '/card')) ?>">Atur desain kartu</a> terlebih dahulu bila perlu.
    <?php else: ?>
      <a href="<?= e(url('/elections/' . $id . '/card')) ?>">Lihat / ubah desain kartu</a>.
    <?php endif; ?>
  </p>
  <form id="gen-form" method="post" action="<?= e(url('/elections/' . $id . '/qr/generate')) ?>"
        data-confirm="Terbitkan QR Code sekarang? Halaman cetak hanya tampil sekali. QR lama dari pemilih yang dipilih tidak berlaku lagi.">
    <?= csrf_field() ?>
    <input type="hidden" name="batch" value="<?= e($batch) ?>">
    <div class="row g-3 align-items-end">
      <div class="col-lg-6">
        <label for="base_url" class="form-label">Alamat website yang ditulis di QR</label>
        <input type="text" class="form-control base-url-input" id="base_url" name="base_url" maxlength="200" value="<?= e($baseUrl) ?>" required>
        <div class="form-text<?= $isLocal ? ' text-warning' : '' ?>">
          <?php if ($isLocal): ?>
            Alamat ini hanya bisa dibuka dari komputer/jaringan lokal. Untuk pemilihan sungguhan, isi dengan alamat website resmi sekolah (contoh: https://evoting.sekolah.sch.id).
          <?php else: ?>
            QR akan membuka: <?= e($baseUrl) ?>/v/(kode rahasia)
          <?php endif; ?>
        </div>
      </div>
      <div class="col-lg-4">
        <label for="scope" class="form-label">Yang dibuatkan QR</label>
        <select class="form-select" id="scope" name="scope">
          <option value="missing">Hanya yang belum punya QR (<?= $noQr ?> orang)</option>
          <option value="all">Semua yang belum memilih (terbitkan ulang)</option>
        </select>
      </div>
      <div class="col-lg-2">
        <button type="submit" class="btn btn-nesta w-100">Buat QR</button>
      </div>
    </div>
  </form>
</div>
<?php endif; ?>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/elections/' . $id . '/voters')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama, NIS, atau kelas">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="filter">
        <?php foreach ($filters as $k => $label): ?>
          <option value="<?= e($k) ?>"<?= $filter === $k ? ' selected' : '' ?>><?= e($label) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== '' || $filter !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> pemilih. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>NIS</th><th>Nama</th><th>Kelas</th><th>QR Code</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">
          Belum ada pemilih di pemilihan ini.<?= $open ? ' Klik "Tambah Pemilih".' : '' ?>
        </td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $evid = (int) $r['ev_id']; $voted = (int) $r['has_voted'] === 1; $hasQr = $r['qr_at'] !== null; ?>
        <tr>
          <td><code><?= e($r['student_number']) ?></code></td>
          <td><?= e($r['full_name']) ?><?= (int) $r['is_active'] === 1 ? '' : ' <span class="badge text-bg-secondary">Nonaktif</span>' ?></td>
          <td><?= e($r['class_name'] ?? '-') ?></td>
          <td>
            <?php if ($voted): ?><span class="badge text-bg-primary">Sudah memilih</span>
            <?php elseif ($hasQr): ?><span class="badge text-bg-success">QR aktif</span> <span class="small text-secondary"><?= e(date('d/m H:i', strtotime((string) $r['qr_at']))) ?></span>
            <?php else: ?><span class="badge text-bg-warning">Belum ada QR</span><?php endif; ?>
          </td>
          <td class="text-end text-nowrap">
            <?php if ($open && !$voted): ?>
              <?php if ((int) $r['is_active'] === 1): ?>
                <form method="post" action="<?= e(url('/elections/' . $id . '/qr/generate')) ?>" class="d-inline" data-copy-base
                      data-confirm="<?= $hasQr ? 'Terbitkan ulang QR untuk ' . e($r['full_name']) . '? QR lama tidak berlaku lagi.' : 'Buat QR untuk ' . e($r['full_name']) . '?' ?>">
                  <?= csrf_field() ?>
                  <input type="hidden" name="batch" value="<?= e($batch) ?>">
                  <input type="hidden" name="scope" value="one">
                  <input type="hidden" name="ev_id" value="<?= $evid ?>">
                  <input type="hidden" name="base_url" value="<?= e($baseUrl) ?>">
                  <button type="submit" class="btn btn-sm btn-outline-warning"><?= $hasQr ? 'Terbitkan ulang' : 'Buat QR' ?></button>
                </form>
              <?php endif; ?>
              <form method="post" action="<?= e(url('/elections/' . $id . '/voters/' . $evid . '/remove')) ?>" class="d-inline"
                    data-confirm="Keluarkan <?= e($r['full_name']) ?> dari pemilihan ini? QR miliknya ikut terhapus.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-danger">Keluarkan</button>
              </form>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<?php if ($pages > 1): ?>
  <nav class="d-flex justify-content-between align-items-center mt-3" aria-label="Halaman">
    <?php if ($page > 1): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page - 1)) ?>">&larr; Sebelumnya</a><?php else: ?><span></span><?php endif; ?>
    <?php if ($page < $pages): ?><a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page + 1)) ?>">Berikutnya &rarr;</a><?php else: ?><span></span><?php endif; ?>
  </nav>
<?php endif; ?>

<script src="<?= e(url('/assets/js/voters.js')) ?>"></script>
'@

$V_EVotersAdd = @'
<?php // NESTA-FASE05
$id = (int) $e['id'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id . '/voters')) ?>">&larr; Kembali ke daftar pemilih</a></div>
<h2 class="h3 mb-1">Tambah Pemilih ke Pemilihan</h2>
<p class="text-secondary"><?= e($e['election_name']) ?>. Hanya pemilih aktif yang belum terdaftar yang tampil di sini (<?= (int) $allAvailable ?> orang).</p>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/elections/' . $id . '/voters/add')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NIS (hanya untuk daftar centang di bawah)">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="class">
        <option value="">Semua kelas</option>
        <?php foreach ($classes as $c): ?>
          <option value="<?= e($c) ?>"<?= $class === $c ? ' selected' : '' ?>><?= e($c) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Saring</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters/add')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<form method="post" action="<?= e(url('/elections/' . $id . '/voters/add')) ?>" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-4 mb-3">
    <h3 class="h5 mb-3">Cara menambahkan</h3>
    <div class="form-check mb-2">
      <input class="form-check-input" type="radio" name="mode" id="mode_all" value="all">
      <label class="form-check-label" for="mode_all">Semua pemilih aktif yang belum terdaftar (<?= (int) $allAvailable ?> orang)</label>
    </div>
    <div class="form-check mb-2">
      <input class="form-check-input" type="radio" name="mode" id="mode_class" value="class">
      <label class="form-check-label" for="mode_class">Satu kelas penuh:</label>
      <select class="form-select form-select-sm d-inline-block w-auto ms-2" name="class_name" aria-label="Pilih kelas">
        <option value="">Pilih kelas...</option>
        <?php foreach ($classes as $c): ?><option value="<?= e($c) ?>"><?= e($c) ?></option><?php endforeach; ?>
      </select>
    </div>
    <div class="form-check mb-3">
      <input class="form-check-input" type="radio" name="mode" id="mode_selected" value="selected" checked>
      <label class="form-check-label" for="mode_selected">Hanya yang saya centang di daftar bawah (<span data-selected-count>0</span> dipilih)</label>
    </div>
    <button type="submit" class="btn btn-nesta" data-loading-text="Menambahkan...">Tambahkan ke Pemilihan</button>
  </form-end-placeholder>
'@
# (placeholder di atas diganti di bawah agar tag penutup form tidak salah)
$V_EVotersAdd = $V_EVotersAdd.Replace('  </form-end-placeholder>', '  </div>')
$V_EVotersAdd += @'

  <div class="glass p-2 p-md-3 mb-4">
    <div class="small text-secondary mb-2 px-1">
      Menampilkan <?= count($available) ?> dari <?= (int) $availableTotal ?> pemilih<?= (int) $availableTotal > count($available) ? ' (gunakan penyaring untuk mempersempit)' : '' ?>.
    </div>
    <div class="table-responsive">
      <table class="table table-nesta table-sm align-middle mb-0">
        <thead>
          <tr>
            <th class="col-check"><input class="form-check-input" type="checkbox" data-check-all="ids[]" aria-label="Pilih semua"></th>
            <th>NIS</th><th>Nama</th><th>Kelas</th>
          </tr>
        </thead>
        <tbody>
        <?php if (!$available): ?>
          <tr><td colspan="4" class="text-center text-secondary py-4">Tidak ada pemilih yang bisa ditambahkan. Tambahkan data pemilih di menu "Pemilih" terlebih dahulu.</td></tr>
        <?php endif; ?>
        <?php foreach ($available as $v): ?>
          <tr>
            <td class="col-check"><input class="form-check-input" type="checkbox" name="ids[]" value="<?= (int) $v['id'] ?>" aria-label="Pilih <?= e($v['full_name']) ?>"></td>
            <td><code><?= e($v['student_number']) ?></code></td>
            <td><?= e($v['full_name']) ?></td>
            <td><?= e($v['class_name'] ?? '-') ?></td>
          </tr>
        <?php endforeach; ?>
        </tbody>
      </table>
    </div>
  </div>
</form>

<script src="<?= e(url('/assets/js/voters.js')) ?>"></script>
'@

$V_QrPrint = @'
<?php // NESTA-FASE05
$eid     = (int) $e['id'];
$o       = $design['orientation'] === 'portrait' ? 'portrait' : 'landscape';
$preview = false;
?>
<div class="no-print p-3 border-bottom bg-light">
  <div class="d-flex flex-wrap gap-2 align-items-center mb-2">
    <button type="button" class="btn btn-primary btn-sm" data-print>Cetak <?= count($cards) ?> kartu</button>
    <a class="btn btn-outline-secondary btn-sm" href="<?= e($back) ?>">Selesai, kembali ke daftar pemilih</a>
  </div>
  <div class="alert alert-warning py-2 mb-2" role="alert">
    <strong>Halaman ini hanya tampil SEKALI.</strong> QR Code tidak disimpan di server dan tidak bisa ditampilkan lagi.
    Cetak sekarang (atau simpan sebagai PDF lewat dialog cetak) sebelum menutup halaman. Jika terlanjur tertutup, gunakan "Terbitkan ulang".
  </div>
  <span class="small text-secondary">
    Kertas A4, skala 100% ("Actual size"). Kartu ini bersifat rahasia: serahkan kepada pemilik masing-masing dan jangan difoto atau disebarkan.
  </span>
</div>
<div class="vsheet vsheet-<?= $o ?>">
  <?php foreach ($cards as $card): ?>
    <div class="vcard-cell">
      <?php require base_path('app/Views/cards/_card.php'); ?>
    </div>
  <?php endforeach; ?>
</div>
'@

$V_QrStatus = @'
<?php // NESTA-FASE05
$name = $row['full_name'] ?? '';
$elec = $row['election_name'] ?? '';
$map = [
    'ok'         => ['ok',   '&#10003;', 'QR Code valid',          'Halo, ' . $name . '. QR Code Anda valid untuk pemilihan "' . $elec . '". Halaman pemungutan suara akan tersedia segera. Simpan kartu Anda dan ikuti arahan panitia.'],
    'voted'      => ['ok',   '&#10003;', 'Suara sudah tercatat',   'Hak pilih pada QR Code ini sudah digunakan. Terima kasih sudah berpartisipasi.'],
    'notstarted' => ['wait', '!',        'Pemilihan belum dibuka', 'QR Code valid, tetapi pemilihan "' . $elec . '" belum dimulai. Coba lagi saat pemilihan dibuka.'],
    'closed'     => ['wait', '!',        'Pemilihan sudah ditutup','Pemilihan "' . $elec . '" sudah ditutup. Suara tidak dapat diberikan lagi.'],
    'revoked'    => ['bad',  '&#10007;', 'QR Code tidak berlaku',  'QR Code ini sudah diganti dengan yang baru. Gunakan kartu terbaru atau hubungi panitia.'],
    'expired'    => ['bad',  '&#10007;', 'QR Code kedaluwarsa',    'Masa berlaku QR Code ini sudah habis. Hubungi panitia.'],
    'inactive'   => ['bad',  '&#10007;', 'Akun pemilih nonaktif',  'Anda tidak terdaftar sebagai pemilih aktif. Hubungi panitia.'],
    'invalid'    => ['bad',  '&#10007;', 'QR Code tidak dikenali', 'QR Code ini tidak valid. Pastikan Anda memindai kartu yang benar atau hubungi panitia.'],
    'throttled'  => ['bad',  '!',        'Terlalu banyak percobaan','Terlalu banyak percobaan gagal dari jaringan ini. Tunggu beberapa menit lalu coba lagi.'],
];
$m = $map[$state] ?? $map['invalid'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">
<section class="login-card glass qr-state">
  <div class="qr-icon <?= e($m[0]) ?>"><?= $m[1] ?></div>
  <h1 class="h4 mb-2"><?= e($m[2]) ?></h1>
  <p class="text-secondary mb-0"><?= e($m[3]) ?></p>
  <p class="foot-note mt-4 mb-0">NESTA E-VOTING</p>
</section>
'@

$A_VotersCss = @'
/* NESTA-FASE05 - gaya halaman pemilih, QR, dan pemeriksaan QR */
.col-check { width: 42px; }
.base-url-input { font-family: ui-monospace, Consolas, monospace; font-size: .9rem; }

.qr-state { text-align: center; }
.qr-icon {
  width: 76px; height: 76px; margin: 0 auto 16px; border-radius: 50%;
  display: grid; place-items: center; font-size: 2.2rem; font-weight: 800;
}
.qr-icon.ok   { background: #34d39922; color: #34d399; border: 2px solid #34d399; }
.qr-icon.bad  { background: #f8717122; color: #f87171; border: 2px solid #f87171; }
.qr-icon.wait { background: #facc1522; color: #facc15; border: 2px solid #facc15; }
'@

$A_VotersJs = @'
// NESTA-FASE05
document.addEventListener('DOMContentLoaded', function () {
  // Kotak "pilih semua": <input type="checkbox" data-check-all="ids[]">
  document.querySelectorAll('[data-check-all]').forEach(function (master) {
    var name = master.getAttribute('data-check-all');
    var boxes = function () { return document.querySelectorAll('input[type="checkbox"][name="' + name + '"]'); };
    var counter = document.querySelector('[data-selected-count]');
    var radio = document.getElementById('mode_selected');

    function refresh() {
      var n = 0;
      boxes().forEach(function (b) { if (b.checked) { n++; } });
      if (counter) { counter.textContent = n; }
      if (n > 0 && radio) { radio.checked = true; }
    }
    master.addEventListener('change', function () {
      boxes().forEach(function (b) { b.checked = master.checked; });
      refresh();
    });
    boxes().forEach(function (b) { b.addEventListener('change', refresh); });
    refresh();
  });

  // Formulir "terbitkan ulang" per baris memakai alamat dari kolom alamat utama
  var mainBase = document.getElementById('base_url');
  document.querySelectorAll('form[data-copy-base]').forEach(function (form) {
    form.addEventListener('submit', function () {
      if (mainBase && form.elements['base_url']) { form.elements['base_url'].value = mainBase.value; }
    });
  });
});
'@

# =====================================================================
#  UJI QR (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_QrTest = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $url = 'http://nesta-evoting.test/v/' . App\Services\QRService::newToken();
    $svg = App\Services\QRService::svg($url);
    if (strpos($svg, '<path') === false && strpos($svg, '<rect') === false) {
        throw new RuntimeException('SVG kosong');
    }
    $h = App\Services\QRService::hash('uji');
    echo 'QR_OK ' . strlen($svg) . ' HASH_OK ' . strlen($h);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN (potongan kecil pada file lama)
# =====================================================================

# 1. routes/web.php: tambah rute di paling bawah
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 05: data pemilih (Super Admin dan Admin/Panitia) ----
    ['GET',  '/voters',                 'VoterController@index',      ['auth', 'role:super_admin,admin']],
    ['GET',  '/voters/create',          'VoterController@create',     ['auth', 'role:super_admin,admin']],
    ['POST', '/voters',                 'VoterController@store',      ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/voters/import',          'VoterController@importForm', ['auth', 'role:super_admin,admin']],
    ['POST', '/voters/import',          'VoterController@import',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/voters/template.csv',    'VoterController@template',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/voters/{id}/edit',       'VoterController@edit',       ['auth', 'role:super_admin,admin']],
    ['POST', '/voters/{id}/update',     'VoterController@update',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/voters/{id}/toggle',     'VoterController@toggle',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/voters/{id}/delete',     'VoterController@destroy',    ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 05: pemilih per pemilihan dan QR Code ----
    ['GET',  '/elections/{id}/voters',               'ElectionVoterController@index',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/voters/add',           'ElectionVoterController@addForm', ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/voters/add',           'ElectionVoterController@add',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/voters/{evid}/remove', 'ElectionVoterController@remove',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/qr/generate',          'ElectionVoterController@generate', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 05: pemeriksaan QR (PUBLIK, tanpa login). Fase 06 mengubahnya menjadi halaman memilih ----
    ['GET',  '/v/{token}',              'QrController@landing',       []],
];

'@

# 2. layouts/main.php: menu "Pemilih"
$P_NavRegex = "\['/elections',\s+'Pemilihan',\s+\['super_admin', 'admin'\]\],"
$P_NavNew   = @'
['/elections',       'Pemilihan',      ['super_admin', 'admin']],
    ['/voters',          'Pemilih',        ['super_admin', 'admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 3. elections/show.php: tombol "Pemilih dan QR"
$P_ShowOld = 'Kartu Login</a>'
$P_ShowNew = @'
Kartu Login</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
'@
$P_ShowNew = $P_ShowNew.TrimEnd("`r","`n")

# 4. dashboard/index.php: kartu "Pemilih dan QR" menjadi aktif
$P_DashRegex = "\['Pemilih dan QR',\s+'Data pemilih dan cetak QR Code',\s+'Fase 05', null\],"
$P_DashNew   = "['Pemilih dan QR',      'Data pemilih dan cetak QR Code',                   'Aktif', '/voters'],"

# 5. Election.php: daftar periksa kesiapan
$P_ReadyOld = '$start   = strtotime((string) $e[''start_at'']);'
$P_ReadyNew = @'
$vcount  = \App\Models\Voter::countActiveInElection((int) $e['id']);
        $noQr    = \App\Models\Voter::countWithoutQr((int) $e['id']);
        $items[] = ['Minimal 1 pemilih aktif terdaftar', $vcount >= 1, $vcount . ' pemilih'];
        $items[] = ['Semua pemilih aktif sudah punya QR Code', $vcount >= 1 && $noQr === 0, $noQr . ' belum punya QR'];

        $start   = strtotime((string) $e['start_at']);
'@
$P_ReadyNew = $P_ReadyNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 04C'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 04C...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Models\Election.php','app\Models\Category.php','app\Models\CardDesign.php','app\Models\Voter.php','app\Services\QRService.php','app\Helpers\Input.php','app\Controllers\CardController.php','app\Views\cards\_card.php','app\Views\layouts\print.php','app\Views\layouts\main.php','app\Views\elections\show.php','app\Views\dashboard\index.php','public\assets\css\card.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 04/04B/04C belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $envText = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot '.env'))
    if ($envText -match '(?m)^TOKEN_PEPPER=\S+') { Say-Ok 'TOKEN_PEPPER di .env sudah terisi (jangan diubah setelah QR dicetak)' }
    else { Say-Fail 'TOKEN_PEPPER di .env kosong. QR tidak bisa dibuat aman.'; throw 'Isi TOKEN_PEPPER di file .env (jalankan ulang skrip Fase 01 atau isi dengan 64 karakter acak).' }

    if (Test-Path (Join-Path $ProjectRoot 'vendor\endroid\qr-code')) { Say-Ok 'Library Endroid QR Code terpasang' }
    else { Say-Warn 'Library Endroid QR Code belum ada di folder vendor. Buka terminal Laragon, cd ke folder project, jalankan: composer install' }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji QR dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.voters) + (SELECT COUNT(*) FROM nesta_evoting.election_voters) + (SELECT COUNT(*) FROM nesta_evoting.qr_tokens) + (SELECT COUNT(*) FROM nesta_evoting.voter_participation) + (SELECT COUNT(*) FROM nesta_evoting.login_attempts);'))
    if ($t.Code -ne 0) { Say-Fail 'Tabel pemilih/QR tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel voters, election_voters, qr_tokens, voter_participation, login_attempts bisa diakses'
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Memeriksa struktur database dan menyiapkan folder'
    # -------------------------------------------------------------
    $cols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND ((table_name='voters' AND column_name IN ('student_number','full_name','class_name','is_active')) OR (table_name='qr_tokens' AND column_name IN ('election_voter_id','token_hash','expires_at','revoked_at')) OR (table_name='election_voters' AND column_name IN ('election_id','voter_id')) OR (table_name='voter_participation' AND column_name='election_voter_id'));"
    if ($cols -eq '11') { Say-Ok 'Semua kolom yang dibutuhkan Fase 05 sudah ada. TIDAK ada perubahan database.' }
    else { throw ('Struktur tabel tidak sesuai (kolom ditemukan: ' + $cols + ' dari 11). Pastikan skrip Fase 01 sudah dijalankan dengan benar.') }

    $uq = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema='nesta_evoting' AND ((table_name='qr_tokens' AND index_name='uq_qr_hash') OR (table_name='voter_participation' AND index_name='uq_participation_ev') OR (table_name='election_voters' AND index_name='uq_election_voter') OR (table_name='voters' AND index_name='uq_voters_number'));"
    if ([int]$uq -ge 4) { Say-Ok 'Indeks unik pengaman (satu hak pilih per orang, token unik, NIS unik) lengkap' }
    else { Say-Warn 'Sebagian indeks unik tidak ditemukan. Aplikasi tetap jalan, tetapi periksa schema.sql Fase 01.' }

    foreach ($d in @('app/Views/voters','app/Views/evoters','app/Views/qr','app/Models','app/Services','app/Controllers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Database dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Models/Voter.php'                         $F_VoterModel              'Model pemilih (kerangka kosong Fase 01 diisi): data pemilih, pemilih per pemilihan, target QR'
    Write-Full 'app/Services/QRService.php'                   $F_QRService               'Layanan QR (kerangka kosong Fase 01 diisi): token, hash, gambar QR, penerbitan, pemeriksaan'
    Write-Full 'app/Controllers/VoterController.php'          $F_VoterController         'Halaman data pemilih: daftar, tambah, ubah, hapus, impor CSV'
    Write-Full 'app/Controllers/ElectionVoterController.php'  $F_ElectionVoterController 'Halaman pemilih per pemilihan dan penerbitan + cetak QR'
    Write-Full 'app/Controllers/QrController.php'             $F_QrController            'Halaman publik pemeriksaan QR (/v/{token})'
    Write-Full 'app/Views/voters/index.php'                   $V_VotersIndex             'Tampilan daftar pemilih'
    Write-Full 'app/Views/voters/form.php'                    $V_VotersForm              'Formulir tambah/ubah pemilih'
    Write-Full 'app/Views/voters/import.php'                  $V_VotersImport            'Halaman impor CSV'
    Write-Full 'app/Views/evoters/index.php'                  $V_EVotersIndex            'Daftar pemilih per pemilihan, status QR, tombol buat QR'
    Write-Full 'app/Views/evoters/add.php'                    $V_EVotersAdd              'Halaman menambah pemilih ke pemilihan'
    Write-Full 'app/Views/qr/print.php'                       $V_QrPrint                 'Halaman cetak kartu login berisi QR asli (tampil sekali)'
    Write-Full 'app/Views/qr/status.php'                      $V_QrStatus                'Halaman hasil pemeriksaan QR untuk publik'
    Write-Full 'public/assets/css/voters.css'                 $A_VotersCss               'Gaya halaman pemilih dan halaman pemeriksaan QR'
    Write-Full 'public/assets/js/voters.js'                   $A_VotersJs                'Centang semua, penghitung pilihan, salin alamat QR'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 16 rute di bagian paling bawah (voters, elections/{id}/voters, qr/generate, /v/{token})' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Pemilih" ditambahkan di bar navigasi (Super Admin dan Admin)' -Regex
    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Pemilih dan QR" di samping tombol "Kartu Login"'
    Patch-File 'app/Views/dashboard/index.php' $P_DashRegex $P_DashNew 'Kartu "Pemilih dan QR" di dashboard Admin menjadi Aktif dan bisa diklik' -Regex
    Patch-File 'app/Models/Election.php' $P_ReadyOld $P_ReadyNew 'Daftar periksa kesiapan: wajib ada pemilih aktif dan semuanya punya QR (method readiness)'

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
    Show-Step 5 'Uji pembuatan QR dan uji cepat lewat Apache'
    # -------------------------------------------------------------
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_qrtest.php'
        [System.IO.File]::WriteAllText($tmp, $T_QrTest, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'QR_OK (\d+) HASH_OK 64') { Say-Ok ('Pembuatan QR Code berhasil (ukuran gambar ' + $Matches[1] + ' karakter) dan hash token 64 karakter benar') }
        else { Say-Warn ('Uji pembuatan QR gagal. Pesan: ' + $r.Output.Trim() + ' | Coba: composer install, lalu jalankan ulang skrip ini.') }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/voters','/voters/create','/voters/import','/voters/template.csv','/voters/1/edit','/elections/1/voters','/elections/1/voters/add')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $fake = '/v/' + ('0' * 64)
        $code = Get-HttpStatus ($baseUrl + $fake)
        if ($code -eq 404) { Say-Ok 'Halaman publik /v/{token} menolak QR palsu dengan benar (404)' }
        else { Say-Warn ('/v/{token} palsu memberi kode ' + $code + ' (harapannya 404).') }
        foreach ($asset in @('/assets/css/voters.css','/assets/js/voters.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') } else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji di balik login (tambah pemilih, impor, buat QR, cetak, scan) dilakukan manual, lihat daftar uji di chat.'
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
    Move-Bar $pct 100 'Fase 05 selesai'; $pct = 100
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
        'FASE 05 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Menu baru: Pemilih (data siswa, impor CSV)',
        'Di halaman sebuah pemilihan: tombol "Pemilih dan QR"',
        'Alur: Data Pemilih > Tambah ke pemilihan > Buat QR > Cetak kartu',
        '      > Jadwalkan > Mulai > Tutup',
        '',
        'Halaman cetak QR hanya tampil SEKALI. Cetak atau simpan PDF dulu.',
        'JANGAN ubah TOKEN_PEPPER di .env setelah QR dicetak.',
        'JANGAN jalankan ulang skrip fase sebelumnya (setup-fase04*.ps1).'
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
    Write-Typing '  Berikutnya: Fase 06 - Halaman Voting dan Monitoring.' 'Cyan' 14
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
