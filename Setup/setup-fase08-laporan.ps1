<#
.SYNOPSIS
    NESTA E-VOTING - Fase 08: Laporan PDF/Excel, Backup, dan Kesiapan Online

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 07:
      - Menu "Laporan": unduh PDF dan Excel
          * Laporan Partisipasi (siapa sudah/belum memilih, per kelas) - Super Admin dan Admin
          * Laporan Hasil Resmi (per kategori, pemenang, seri, tanda tangan) - hanya setelah hasil DIBUKA
        Laporan TIDAK memuat pilihan individu dan tidak memuat jam memilih.
      - Menu "Backup" (Super Admin): buat, unduh, hapus cadangan database (.sql.gz),
        ditulis dengan PHP murni sehingga jalan juga di hosting tanpa mysqldump
      - bin/backup.php: cadangan otomatis lewat Task Scheduler (Windows) atau cron (Linux)
      - Menu "Sistem" (Super Admin): daftar periksa kesiapan sebelum website dibuka untuk umum,
        dan nama sekolah untuk kop laporan
      - DEPLOY.md dan .env.production.example: panduan pemindahan ke hosting

    TIDAK ADA perubahan struktur database (backup_logs dan system_settings sudah ada sejak Fase 01).
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase08-...
    Aman dijalankan berulang kali.
    PENTING: JANGAN jalankan ulang skrip fase sebelumnya setelah ini.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase08-laporan.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 08' } catch {}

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
    Write-Typing 'FASE 08  |  Laporan, Backup, dan Kesiapan Online' 'White' 14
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase08-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isMine = ($old -match 'NESTA-FASE0[2-8]')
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
    if (($raw -notmatch 'NESTA-FASE0[2-8]') -and -not $Force) {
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

$F_SettingService = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/** Pengaturan umum aplikasi (tabel system_settings). */
final class SettingService
{
    public static function get(string $key, string $default = ''): string
    {
        try {
            $st = db()->prepare('SELECT setting_value FROM system_settings WHERE setting_key = :k LIMIT 1');
            $st->execute(['k' => $key]);
            $v = $st->fetchColumn();
            return ($v === false || $v === null) ? $default : (string) $v;
        } catch (\Throwable $e) {
            return $default;
        }
    }

    public static function set(string $key, string $value): void
    {
        $st = db()->prepare(
            'INSERT INTO system_settings (setting_key, setting_value) VALUES (:k, :v)
             ON DUPLICATE KEY UPDATE setting_value = :v2'
        );
        $st->execute(['k' => $key, 'v' => $value, 'v2' => $value]);
    }
}
'@

$F_ReportService = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

use PhpOffice\PhpSpreadsheet\Cell\Coordinate;
use PhpOffice\PhpSpreadsheet\Cell\DataType;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Style\Fill;
use PhpOffice\PhpSpreadsheet\Worksheet\Worksheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

/**
 * Laporan PDF (Dompdf) dan Excel (PhpSpreadsheet).
 * Laporan partisipasi: siapa sudah / belum memilih (TANPA jam dan TANPA pilihan).
 * Laporan hasil: hanya perolehan per calon; hanya boleh dibuat setelah status "published".
 */
final class ReportService
{
    private const CSS = 'body{font-family:"DejaVu Sans",sans-serif;font-size:9.5px;color:#111;}
h2{font-size:12px;margin:16px 0 6px;}
.muted{color:#555;}
.kop{border-bottom:2px solid #1f4e94;padding-bottom:8px;margin-bottom:12px;}
.school{font-size:11px;font-weight:bold;letter-spacing:1px;color:#1f4e94;}
.title{font-size:15px;font-weight:bold;margin-top:2px;}
table.t{width:100%;border-collapse:collapse;margin-bottom:8px;}
table.t th{background:#1f4e94;color:#fff;text-align:left;padding:4px 5px;font-size:9px;}
table.t td{border-bottom:1px solid #ccc;padding:3px 5px;}
thead{display:table-header-group;}
tr{page-break-inside:avoid;}
.r{text-align:right;} .c{text-align:center;}
.box{border:1px solid #1f4e94;padding:6px 8px;margin:6px 0 8px;}
.win td{background:#e7f8ef;font-weight:bold;}
.barbg{background:#e5e7eb;width:100%;height:7px;}
.bar{background:#2563eb;height:7px;}
.sign td{width:50%;text-align:center;padding-top:6px;}
.note{font-size:8.5px;color:#555;margin-top:10px;}';

    // ------------------------------------------------------------------
    //  Data
    // ------------------------------------------------------------------

    public static function electionList(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.status, e.start_at, e.end_at,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted
                FROM elections e ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
    }

    /** Daftar pemilih + status memilih. Sengaja tanpa jam memilih. */
    private static function voterRows(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name, v.is_active,
                    EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id) AS has_voted
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e ORDER BY v.class_name, v.full_name'
        );
        $st->execute(['e' => $electionId]);
        return $st->fetchAll();
    }

    private static function voterStatus(array $r): string
    {
        if ((int) $r['has_voted'] === 1) {
            return 'Sudah memilih';
        }
        return (int) $r['is_active'] === 1 ? 'Belum memilih' : 'Nonaktif';
    }

    public static function filename(string $kind, array $e, string $ext): string
    {
        $code = preg_replace('/[^A-Za-z0-9_-]/', '', (string) $e['election_code']);
        return $kind . '-' . $code . '-' . date('Ymd') . '.' . $ext;
    }

    private static function dt(?string $v): string
    {
        return $v ? date('d/m/Y H:i', (int) strtotime($v)) : '-';
    }

    // ------------------------------------------------------------------
    //  PDF
    // ------------------------------------------------------------------

    private static function kop(string $title, array $e): string
    {
        $school = SettingService::get('school_name', '');
        $h = '<div class="kop">';
        if ($school !== '') {
            $h .= '<div class="school">' . e(mb_strtoupper($school)) . '</div>';
        }
        $h .= '<div class="title">' . e($title) . '</div>';
        $h .= '<div>' . e((string) $e['election_name']) . ' <span class="muted">(' . e((string) $e['election_code']) . ')</span></div>';
        $h .= '<div class="muted">Jadwal: ' . e(self::dt((string) $e['start_at'])) . ' s/d ' . e(self::dt((string) $e['end_at']))
            . ' &middot; Dicetak: ' . e(date('d/m/Y H:i')) . '</div>';
        return $h . '</div>';
    }

    private static function wrap(string $body): string
    {
        return '<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . self::CSS . '</style></head><body>' . $body . '</body></html>';
    }

    private static function pdf(string $html): string
    {
        if (!class_exists(\Dompdf\Dompdf::class)) {
            throw new \RuntimeException('Library Dompdf belum terpasang. Jalankan: composer install');
        }
        @ini_set('memory_limit', '256M');
        @set_time_limit(120);

        $o = new \Dompdf\Options();
        $o->setIsRemoteEnabled(false);
        $o->setIsPhpEnabled(false);
        $o->setDefaultFont('DejaVu Sans');
        $o->setTempDir(base_path('storage/cache'));

        $d = new \Dompdf\Dompdf($o);
        $d->setPaper('A4', 'portrait');
        $d->loadHtml($html, 'UTF-8');
        $d->render();

        try {
            $font = $d->getFontMetrics()->getFont('DejaVu Sans');
            if ($font !== null) {
                $d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
            }
        } catch (\Throwable $e) {
            // nomor halaman bersifat tambahan; abaikan jika gagal
        }
        return (string) $d->output();
    }

    public static function participationPdf(array $e): string
    {
        $eid = (int) $e['id'];
        $ov  = MonitorService::overview($eid);

        $h  = self::kop('LAPORAN PARTISIPASI PEMILIH', $e);
        $h .= '<div class="box"><table width="100%"><tr>'
            . '<td>Status pemilihan: <b>' . e((string) $ov['status_label']) . '</b></td>'
            . '<td>Pemilih aktif: <b>' . (int) $ov['active'] . '</b></td>'
            . '<td>Sudah memilih: <b>' . (int) $ov['voted'] . '</b></td>'
            . '<td>Belum memilih: <b>' . (int) $ov['not_voted'] . '</b></td>'
            . '<td>Partisipasi: <b>' . e((string) $ov['pct']) . '%</b></td>'
            . '</tr></table></div>';

        $h .= '<h2>Partisipasi per kelas</h2><table class="t"><thead><tr><th>Kelas</th><th class="r">Memilih</th><th class="r">Total</th><th class="r">%</th></tr></thead><tbody>';
        foreach ($ov['classes'] as $c) {
            $h .= '<tr><td>' . e((string) $c['name']) . '</td><td class="r">' . (int) $c['voted'] . '</td><td class="r">' . (int) $c['total']
                . '</td><td class="r">' . e((string) $c['pct']) . '</td></tr>';
        }
        $h .= '</tbody></table>';

        $h .= '<h2>Daftar pemilih</h2><table class="t"><thead><tr><th class="c" width="6%">No.</th><th width="18%">NIS</th><th>Nama</th><th width="16%">Kelas</th><th width="18%">Status</th></tr></thead><tbody>';
        $n = 0;
        foreach (self::voterRows($eid) as $r) {
            $n++;
            $h .= '<tr><td class="c">' . $n . '</td><td>' . e((string) $r['student_number']) . '</td><td>' . e((string) $r['full_name'])
                . '</td><td>' . e((string) ($r['class_name'] ?? '')) . '</td><td>' . e(self::voterStatus($r)) . '</td></tr>';
        }
        $h .= '</tbody></table>';
        $h .= '<div class="note">Laporan ini hanya mencatat apakah seseorang sudah menggunakan hak pilihnya. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.</div>';

        return self::pdf(self::wrap($h));
    }

    public static function resultsPdf(array $e): string
    {
        $eid    = (int) $e['id'];
        $t      = ResultService::tally($eid);
        $ov     = MonitorService::overview($eid);
        $opened = ResultService::openedAt($eid);

        $h  = self::kop('LAPORAN HASIL PEMILIHAN', $e);
        $h .= '<div class="box">Hasil dibuka: <b>' . e(self::dt($opened)) . '</b> &middot; Pemilih yang memilih: <b>' . (int) $t['voted']
            . '</b> dari <b>' . (int) $t['active'] . '</b> pemilih aktif (<b>' . e((string) $t['pct']) . '%</b>) &middot; Pemeriksaan konsistensi suara: <b>'
            . ($ov['consistent'] ? 'cocok' : 'TIDAK COCOK') . '</b></div>';

        foreach ($t['categories'] as $c) {
            $h .= '<h2>' . e((string) $c['name']) . ' <span class="muted">(' . (int) $c['total'] . ' suara sah)</span></h2>';
            if ((int) $c['total'] === 0) {
                $h .= '<div class="box">Belum ada suara masuk di kategori ini.</div>';
            } elseif ($c['tie']) {
                $h .= '<div class="box"><b>SERI:</b> ' . e(implode(' / ', $c['winner_names'])) . '</div>';
            } else {
                $h .= '<div class="box"><b>PEMENANG:</b> ' . e((string) $c['winner_names'][0]) . '</div>';
            }

            $h .= '<table class="t"><thead><tr><th class="c" width="9%">Peringkat</th><th class="c" width="7%">No.</th><th>Calon</th><th class="r" width="10%">Suara</th><th width="30%">Persentase</th></tr></thead><tbody>';
            foreach ($c['options'] as $o) {
                $rank = 1;
                foreach ($c['options'] as $x) {
                    if ($x['votes'] > $o['votes']) {
                        $rank++;
                    }
                }
                $w = max(0.5, (float) $o['pct']);
                $h .= '<tr class="' . ($o['winner'] ? 'win' : '') . '"><td class="c">' . $rank . '</td><td class="c">' . (int) $o['number']
                    . '</td><td>' . e((string) $o['name']) . '</td><td class="r">' . (int) $o['votes'] . '</td><td>'
                    . '<div class="barbg"><div class="bar" style="width:' . $w . '%"></div></div>' . e((string) $o['pct']) . '%</td></tr>';
            }
            $h .= '</tbody></table>';
        }

        $h .= '<table class="sign" width="100%"><tr>'
            . '<td>Panitia Pemilihan<br><br><br><br><br>(................................)</td>'
            . '<td>Mengetahui,<br>Kepala Sekolah<br><br><br><br>(................................)</td></tr></table>';
        $h .= '<div class="note">Suara bersifat rahasia. Sistem tidak menyimpan identitas pemilih pada data suara.</div>';

        return self::pdf(self::wrap($h));
    }

    // ------------------------------------------------------------------
    //  Excel
    // ------------------------------------------------------------------

    /** Semua teks ditulis sebagai TEKS (bukan rumus) agar isi seperti "=..." tidak dijalankan Excel. */
    private static function cell(Worksheet $ws, int $c, int $r, $v, bool $bold = false): void
    {
        $addr = Coordinate::stringFromColumnIndex($c) . $r;
        if (is_int($v) || is_float($v)) {
            $ws->setCellValue($addr, $v);
        } else {
            $ws->setCellValueExplicit($addr, (string) $v, DataType::TYPE_STRING);
        }
        if ($bold) {
            $ws->getStyle($addr)->getFont()->setBold(true);
        }
    }

    /** @return int nomor baris kosong berikutnya */
    private static function table(Worksheet $ws, int $row, array $head, array $rows): int
    {
        foreach ($head as $i => $h) {
            self::cell($ws, $i + 1, $row, $h, true);
        }
        $range = 'A' . $row . ':' . Coordinate::stringFromColumnIndex(count($head)) . $row;
        $st = $ws->getStyle($range);
        $st->getFont()->getColor()->setRGB('FFFFFF');
        $st->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setRGB('1F4E94');
        $row++;
        foreach ($rows as $r) {
            foreach (array_values($r) as $i => $v) {
                self::cell($ws, $i + 1, $row, $v);
            }
            $row++;
        }
        return $row;
    }

    private static function widths(Worksheet $ws, int $n): void
    {
        for ($i = 1; $i <= $n; $i++) {
            $ws->getColumnDimension(Coordinate::stringFromColumnIndex($i))->setAutoSize(true);
        }
    }

    private static function sheetTitle(string $t, array &$used): string
    {
        $t = trim((string) preg_replace('/[\[\]\:\*\?\/\\\\]/', ' ', $t));
        $t = mb_substr($t, 0, 28);
        if ($t === '') {
            $t = 'Sheet';
        }
        $base = $t;
        $i = 2;
        while (in_array(mb_strtolower($t), $used, true)) {
            $t = mb_substr($base, 0, 26) . ' ' . $i++;
        }
        $used[] = mb_strtolower($t);
        return $t;
    }

    private static function xlsx(Spreadsheet $ss): string
    {
        $tmp = tempnam(base_path('storage/cache'), 'xl');
        if ($tmp === false) {
            throw new \RuntimeException('Folder storage/cache tidak dapat ditulisi.');
        }
        try {
            (new Xlsx($ss))->save($tmp);
            $bin = file_get_contents($tmp);
        } finally {
            @unlink($tmp);
        }
        $ss->disconnectWorksheets();
        if ($bin === false) {
            throw new \RuntimeException('Berkas Excel gagal dibuat.');
        }
        return $bin;
    }

    private static function newBook(string $title): Spreadsheet
    {
        if (!class_exists(Spreadsheet::class)) {
            throw new \RuntimeException('Library PhpSpreadsheet belum terpasang. Jalankan: composer install');
        }
        @ini_set('memory_limit', '256M');
        @set_time_limit(120);
        $ss = new Spreadsheet();
        $ss->getProperties()->setCreator('NESTA E-VOTING')->setTitle($title);
        $ss->getActiveSheet()->setTitle('Ringkasan');
        return $ss;
    }

    private static function infoRows(Worksheet $ws, array $e, array $pairs): int
    {
        $r = 1;
        self::cell($ws, 1, $r, (string) $e['election_name'], true);
        $r++;
        $all = array_merge([
            ['Kode', (string) $e['election_code']],
            ['Jadwal', self::dt((string) $e['start_at']) . ' s/d ' . self::dt((string) $e['end_at'])],
            ['Dicetak', date('d/m/Y H:i')],
        ], $pairs);
        foreach ($all as $p) {
            self::cell($ws, 1, $r, $p[0], true);
            self::cell($ws, 2, $r, $p[1]);
            $r++;
        }
        return $r + 1;
    }

    public static function participationXlsx(array $e): string
    {
        $eid = (int) $e['id'];
        $ov  = MonitorService::overview($eid);
        $ss  = self::newBook('Laporan Partisipasi');
        $ws  = $ss->getActiveSheet();

        $next = self::infoRows($ws, $e, [
            ['Status pemilihan', (string) $ov['status_label']],
            ['Pemilih aktif', (int) $ov['active']],
            ['Sudah memilih', (int) $ov['voted']],
            ['Belum memilih', (int) $ov['not_voted']],
            ['Partisipasi (%)', (float) $ov['pct']],
        ]);
        self::cell($ws, 1, $next, 'Laporan ini tidak memuat pilihan siapa pun.');
        self::widths($ws, 2);

        $used = ['ringkasan'];
        $w2 = $ss->createSheet();
        $w2->setTitle(self::sheetTitle('Per Kelas', $used));
        $rows = [];
        foreach ($ov['classes'] as $c) {
            $rows[] = [(string) $c['name'], (int) $c['voted'], (int) $c['total'], (float) $c['pct']];
        }
        self::table($w2, 1, ['Kelas', 'Memilih', 'Total', 'Persen'], $rows);
        $w2->freezePane('A2');
        self::widths($w2, 4);

        $w3 = $ss->createSheet();
        $w3->setTitle(self::sheetTitle('Daftar Pemilih', $used));
        $rows = [];
        $n = 0;
        foreach (self::voterRows($eid) as $r) {
            $n++;
            $rows[] = [$n, (string) $r['student_number'], (string) $r['full_name'], (string) ($r['class_name'] ?? ''), self::voterStatus($r)];
        }
        self::table($w3, 1, ['No.', 'NIS', 'Nama', 'Kelas', 'Status'], $rows);
        $w3->freezePane('A2');
        self::widths($w3, 5);

        $ss->setActiveSheetIndex(0);
        return self::xlsx($ss);
    }

    public static function resultsXlsx(array $e): string
    {
        $eid    = (int) $e['id'];
        $t      = ResultService::tally($eid);
        $ov     = MonitorService::overview($eid);
        $opened = ResultService::openedAt($eid);
        $ss     = self::newBook('Laporan Hasil');
        $ws     = $ss->getActiveSheet();

        $next = self::infoRows($ws, $e, [
            ['Hasil dibuka', self::dt($opened)],
            ['Pemilih aktif', (int) $t['active']],
            ['Sudah memilih', (int) $t['voted']],
            ['Partisipasi (%)', (float) $t['pct']],
            ['Konsistensi suara', $ov['consistent'] ? 'Cocok' : 'TIDAK COCOK'],
        ]);
        $rows = [];
        foreach ($t['categories'] as $c) {
            if ((int) $c['total'] === 0) {
                $win = '-';
            } elseif ($c['tie']) {
                $win = 'SERI: ' . implode(' / ', $c['winner_names']);
            } else {
                $win = (string) $c['winner_names'][0];
            }
            $rows[] = [(string) $c['name'], (int) $c['total'], $win];
        }
        self::table($ws, $next, ['Kategori', 'Suara sah', 'Pemenang'], $rows);
        self::widths($ws, 3);

        $used = ['ringkasan'];
        foreach ($t['categories'] as $c) {
            $sh = $ss->createSheet();
            $sh->setTitle(self::sheetTitle((string) $c['name'], $used));
            $rows = [];
            foreach ($c['options'] as $o) {
                $rank = 1;
                foreach ($c['options'] as $x) {
                    if ($x['votes'] > $o['votes']) {
                        $rank++;
                    }
                }
                $rows[] = [$rank, (int) $o['number'], (string) $o['name'], (int) $o['votes'], (float) $o['pct']];
            }
            self::table($sh, 1, ['Peringkat', 'No.', 'Calon', 'Suara', 'Persentase (%)'], $rows);
            $sh->freezePane('A2');
            self::widths($sh, 5);
        }

        $ss->setActiveSheetIndex(0);
        return self::xlsx($ss);
    }

    /** Uji cepat dua library (dipakai installer). */
    public static function selfTest(): array
    {
        try {
            $pdf = self::pdf(self::wrap('<p>uji laporan</p>'));
            $ss  = self::newBook('uji');
            self::cell($ss->getActiveSheet(), 1, 1, '=1+1');
            $bin = self::xlsx($ss);
            return ['pdf' => str_starts_with($pdf, '%PDF'), 'xlsx' => str_starts_with($bin, 'PK'), 'error' => null];
        } catch (\Throwable $ex) {
            return ['pdf' => false, 'xlsx' => false, 'error' => $ex->getMessage()];
        }
    }
}
'@

$F_BackupService = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/**
 * Cadangan database dengan PHP murni (tanpa mysqldump), sehingga jalan juga di hosting bersama.
 * Berkas disimpan di storage/backups (folder yang tidak bisa dibuka langsung dari web).
 * Berkas cadangan berisi SELURUH data (termasuk hash password dan suara): perlakukan sebagai rahasia.
 */
final class BackupService
{
    public static function dir(): string
    {
        return base_path('storage/backups');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,120}\.sql(\.gz)?$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    public static function humanSize(int $b): string
    {
        if ($b < 1024) {
            return $b . ' B';
        }
        if ($b < 1048576) {
            return round($b / 1024, 1) . ' KB';
        }
        return round($b / 1048576, 1) . ' MB';
    }

    /** @return array{ok:bool,file:string,size:int,error:string} */
    public static function create(?int $userId): array
    {
        @set_time_limit(300);
        $dir = self::dir();
        if (!is_dir($dir) && !@mkdir($dir, 0775, true)) {
            return ['ok' => false, 'file' => '', 'size' => 0, 'error' => 'Folder storage/backups tidak dapat dibuat.'];
        }
        if (!is_writable($dir)) {
            return ['ok' => false, 'file' => '', 'size' => 0, 'error' => 'Folder storage/backups tidak dapat ditulisi.'];
        }

        $gz    = function_exists('gzopen');
        $name  = 'nesta-backup-' . date('Ymd-His') . '-' . bin2hex(random_bytes(3)) . ($gz ? '.sql.gz' : '.sql');
        $final = self::path($name);
        $part  = $final . '.part';

        try {
            $h = $gz ? @gzopen($part, 'wb6') : @fopen($part, 'wb');
            if (!$h) {
                throw new \RuntimeException('Berkas cadangan tidak dapat dibuat.');
            }
            $write = static function (string $s) use ($h, $gz): void {
                if ($gz) {
                    gzwrite($h, $s);
                } else {
                    fwrite($h, $s);
                }
            };

            $pdo = db();
            $write("-- NESTA E-VOTING backup\n-- Dibuat   : " . date('c') . "\n-- Database : " . (string) config('database.name') . "\n\n");
            $write("SET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS=0;\nSET UNIQUE_CHECKS=0;\nSET SQL_MODE='NO_AUTO_VALUE_ON_ZERO';\n\n");

            $tables = $pdo->query("SHOW FULL TABLES WHERE Table_type = 'BASE TABLE'")->fetchAll(\PDO::FETCH_COLUMN, 0);
            foreach ($tables as $t) {
                $q      = '`' . str_replace('`', '``', (string) $t) . '`';
                $create = $pdo->query('SHOW CREATE TABLE ' . $q)->fetch(\PDO::FETCH_NUM);
                $write('DROP TABLE IF EXISTS ' . $q . ";\n" . $create[1] . ";\n\n");

                $rows  = $pdo->query('SELECT * FROM ' . $q);
                $batch = [];
                while ($r = $rows->fetch(\PDO::FETCH_NUM)) {
                    $vals = [];
                    foreach ($r as $v) {
                        $vals[] = $v === null ? 'NULL' : $pdo->quote((string) $v);
                    }
                    $batch[] = '(' . implode(',', $vals) . ')';
                    if (count($batch) >= 100) {
                        $write('INSERT INTO ' . $q . " VALUES\n" . implode(",\n", $batch) . ";\n");
                        $batch = [];
                    }
                }
                if ($batch) {
                    $write('INSERT INTO ' . $q . " VALUES\n" . implode(",\n", $batch) . ";\n");
                }
                $rows->closeCursor();
                $write("\n");
            }
            $write("SET FOREIGN_KEY_CHECKS=1;\n-- SELESAI\n");

            if ($gz) {
                gzclose($h);
            } else {
                fclose($h);
            }
            if (!is_file($part) || (int) filesize($part) < 100 || !@rename($part, $final)) {
                throw new \RuntimeException('Berkas cadangan tidak lengkap.');
            }
        } catch (\Throwable $e) {
            @unlink($part);
            error_log('[backup] ' . $e->getMessage());
            self::log($name, 0, 'failed', $userId);
            return ['ok' => false, 'file' => $name, 'size' => 0, 'error' => $e->getMessage()];
        }

        $size = (int) filesize($final);
        self::log($name, $size, 'success', $userId);
        return ['ok' => true, 'file' => $name, 'size' => $size, 'error' => ''];
    }

    private static function log(string $name, int $size, string $status, ?int $userId): void
    {
        try {
            $st = db()->prepare('INSERT INTO backup_logs (file_name, file_size, status, created_by) VALUES (:f, :s, :st, :u)');
            $st->execute(['f' => substr($name, 0, 200), 's' => $size, 'st' => $status, 'u' => $userId]);
        } catch (\Throwable $e) {
            error_log('[backup-log] ' . $e->getMessage());
        }
    }

    /** @return array<int,array{name:string,size:int,time:int}> terbaru di atas */
    public static function listFiles(): array
    {
        $out = [];
        foreach (glob(self::dir() . DIRECTORY_SEPARATOR . '*.sql*') ?: [] as $f) {
            $n = basename($f);
            if (!self::isValidName($n) || !is_file($f)) {
                continue;
            }
            $out[] = ['name' => $n, 'size' => (int) filesize($f), 'time' => (int) filemtime($f)];
        }
        usort($out, static fn($a, $b) => $b['time'] <=> $a['time']);
        return $out;
    }

    public static function delete(string $name): bool
    {
        if (!self::isValidName($name)) {
            return false;
        }
        $p = self::path($name);
        return is_file($p) && @unlink($p);
    }

    /** Menghapus cadangan otomatis (nesta-backup-*) yang lebih lama dari $keep terbaru. */
    public static function prune(int $keep): int
    {
        $files = array_values(array_filter(self::listFiles(), static fn($f) => str_starts_with($f['name'], 'nesta-backup-')));
        $n = 0;
        foreach (array_slice($files, max(1, $keep)) as $f) {
            if (@unlink(self::path($f['name']))) {
                $n++;
            }
        }
        return $n;
    }

    public static function recentLogs(int $limit = 10): array
    {
        $limit = max(1, $limit);
        return db()->query(
            "SELECT b.file_name, b.file_size, b.status, b.created_at, u.username
             FROM backup_logs b LEFT JOIN users u ON u.id = b.created_by
             ORDER BY b.id DESC LIMIT {$limit}"
        )->fetchAll();
    }
}
'@

$F_SystemCheckService = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/** Daftar periksa kesiapan sebelum website dibuka untuk umum. */
final class SystemCheckService
{
    /** @return array{items:array<int,array<string,string>>,ok:int,warn:int,bad:int} */
    public static function run(): array
    {
        $items = [];
        $add = static function (string $g, string $label, string $status, string $detail = '') use (&$items): void {
            $items[] = ['group' => $g, 'label' => $label, 'status' => $status, 'detail' => $detail];
        };

        // ---- Server ----
        $add('Server', 'PHP 8.2 atau lebih baru', version_compare(PHP_VERSION, '8.2.0', '>=') ? 'ok' : 'bad', 'PHP ' . PHP_VERSION);

        $need = ['pdo_mysql', 'mbstring', 'gd', 'zip', 'openssl', 'fileinfo', 'dom', 'curl', 'xml', 'xmlreader', 'xmlwriter', 'simplexml', 'libxml'];
        $missing = array_values(array_filter($need, static fn($x) => !extension_loaded($x)));
        $add('Server', 'Ekstensi PHP yang dibutuhkan aktif', $missing ? 'bad' : 'ok', $missing ? 'Belum aktif: ' . implode(', ', $missing) : 'lengkap');
        $add('Server', 'Ekstensi zlib (cadangan terkompresi)', extension_loaded('zlib') ? 'ok' : 'warn', extension_loaded('zlib') ? '' : 'Cadangan tetap jalan tetapi tidak terkompresi');

        $vendor = is_file(base_path('vendor/autoload.php'));
        $add('Server', 'Library Composer (vendor)', $vendor ? 'ok' : 'bad', $vendor ? '' : 'Jalankan composer install');
        foreach ([
            'Dompdf (PDF)'              => \Dompdf\Dompdf::class,
            'PhpSpreadsheet (Excel)'    => \PhpOffice\PhpSpreadsheet\Spreadsheet::class,
            'Endroid QR Code'           => \Endroid\QrCode\Builder\Builder::class,
        ] as $label => $cls) {
            $add('Server', 'Library ' . $label, class_exists($cls) ? 'ok' : 'bad', class_exists($cls) ? '' : 'Tidak ditemukan di vendor');
        }

        // ---- Konfigurasi ----
        $env = (string) config('app.env', 'production');
        $add('Konfigurasi', 'APP_ENV = production', $env === 'production' ? 'ok' : 'warn', 'Saat ini: ' . $env . ($env === 'production' ? '' : '. Wajar selama masih di Laragon; ubah saat online.'));

        $debug = (bool) config('app.debug');
        $add('Konfigurasi', 'APP_DEBUG = false', !$debug ? 'ok' : ($env === 'production' ? 'bad' : 'warn'), $debug ? 'Debug menampilkan detail kesalahan. Matikan saat online.' : '');

        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
            || (string) ($_SERVER['SERVER_PORT'] ?? '') === '443'
            || strtolower((string) ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https';
        $add('Konfigurasi', 'Halaman ini dibuka lewat HTTPS', $https ? 'ok' : 'warn', $https ? '' : 'Website online wajib HTTPS.');

        $secure = (bool) config('security.session_secure', false);
        if ($secure && !$https) {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', 'bad', 'SESSION_SECURE=true tetapi situs belum HTTPS: login akan gagal.');
        } elseif (!$secure && $https) {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', 'warn', 'Situs sudah HTTPS: ubah SESSION_SECURE=true di .env.');
        } else {
            $add('Konfigurasi', 'SESSION_SECURE sesuai HTTPS', $secure ? 'ok' : 'warn', $secure ? '' : 'Masih false (wajar di Laragon). Ubah ke true saat online.');
        }

        $pepper = (string) config('security.token_pepper', '');
        $add('Konfigurasi', 'TOKEN_PEPPER terisi (min. 32 karakter)', strlen($pepper) >= 32 ? 'ok' : 'bad', 'Jangan diubah setelah QR dicetak.');

        // ---- Folder dan berkas ----
        $dr  = realpath((string) ($_SERVER['DOCUMENT_ROOT'] ?? ''));
        $pub = realpath(base_path('public'));
        $rootOk = $dr !== false && $pub !== false && $dr === $pub;
        $add('Folder', 'Document root server = folder public', $rootOk ? 'ok' : 'warn', $rootOk ? '' : 'Belum. Di server online arahkan document root ke folder public.');

        $bad = [];
        foreach (['uploads', 'qr', 'reports', 'logs', 'backups', 'cache'] as $d) {
            $p = base_path('storage/' . $d);
            if (!is_dir($p) || !is_writable($p)) {
                $bad[] = $d;
            }
        }
        $add('Folder', 'Folder storage dapat ditulisi', $bad ? 'bad' : 'ok', $bad ? 'Bermasalah: ' . implode(', ', $bad) : '');

        $hasStatus = is_file(base_path('public/status.php'));
        $add('Folder', 'Halaman status instalasi dihapus', $hasStatus ? 'warn' : 'ok', $hasStatus ? 'Hapus public/status.php di server online.' : '');

        // ---- Data ----
        try {
            $r = db()->query("SELECT must_change_password FROM users WHERE username = 'superadmin' LIMIT 1")->fetchColumn();
            if ($r === false) {
                $add('Data', 'Password awal superadmin sudah diganti', 'ok', 'Akun "superadmin" tidak ada (sudah diganti nama atau dihapus).');
            } else {
                $add('Data', 'Password awal superadmin sudah diganti', (int) $r === 0 ? 'ok' : 'bad', (int) $r === 0 ? '' : 'Masih memakai password awal.');
            }

            $n = (int) db()->query(
                "SELECT COUNT(*) FROM users u JOIN roles r ON r.id = u.role_id
                 WHERE r.role_code = 'kepala_sekolah' AND u.is_active = 1 AND u.pin_hash IS NOT NULL"
            )->fetchColumn();
            $add('Data', 'Kepala Sekolah sudah membuat PIN', $n >= 1 ? 'ok' : 'warn', $n >= 1 ? '' : 'Belum ada Kepala Sekolah aktif dengan PIN.');

            $last = db()->query("SELECT MAX(created_at) FROM backup_logs WHERE status = 'success'")->fetchColumn();
            if (!$last) {
                $add('Data', 'Cadangan database tersedia', 'warn', 'Belum pernah membuat cadangan.');
            } else {
                $old = time() - (int) strtotime((string) $last) > 86400;
                $add('Data', 'Cadangan database tersedia', $old ? 'warn' : 'ok', 'Terakhir: ' . $last . ($old ? ' (lebih dari 24 jam lalu)' : ''));
            }
        } catch (\Throwable $e) {
            $add('Data', 'Pemeriksaan data', 'bad', 'Database tidak dapat dibaca.');
        }

        $count = ['ok' => 0, 'warn' => 0, 'bad' => 0];
        foreach ($items as $it) {
            $count[$it['status']]++;
        }
        return ['items' => $items, 'ok' => $count['ok'], 'warn' => $count['warn'], 'bad' => $count['bad']];
    }
}
'@

# =====================================================================
#  CONTROLLER
# =====================================================================

$F_ReportController = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\ReportService;

/** Laporan PDF dan Excel. Hak akses diatur di routes/web.php. */
final class ReportController
{
    public function index(): void
    {
        View::render('reports/index', [
            'title'     => 'Laporan',
            'elections' => ReportService::electionList(),
            'role'      => (string) (auth_user()['role'] ?? ''),
        ], 'main');
    }

    public function participationPdf(string $id): void
    {
        $e = $this->election($id);
        $this->deliver($e, 'partisipasi', 'pdf', static fn() => ReportService::participationPdf($e));
    }

    public function participationXlsx(string $id): void
    {
        $e = $this->election($id);
        $this->deliver($e, 'partisipasi', 'xlsx', static fn() => ReportService::participationXlsx($e));
    }

    public function resultsPdf(string $id): void
    {
        $e = $this->published($this->election($id));
        $this->deliver($e, 'hasil', 'pdf', static fn() => ReportService::resultsPdf($e));
    }

    public function resultsXlsx(string $id): void
    {
        $e = $this->published($this->election($id));
        $this->deliver($e, 'hasil', 'xlsx', static fn() => ReportService::resultsXlsx($e));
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

    /** Laporan hasil hanya boleh dibuat setelah Kepala Sekolah membuka hasil. */
    private function published(array $e): array
    {
        if ($e['status'] !== 'published') {
            flash('error', 'Laporan hasil baru tersedia setelah hasil dibuka oleh Kepala Sekolah.');
            redirect('/reports');
        }
        return $e;
    }

    private function deliver(array $e, string $kind, string $ext, callable $make): never
    {
        try {
            $body = (string) $make();
        } catch (\Throwable $ex) {
            error_log('[report] ' . $ex->getMessage());
            flash('error', 'Laporan gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }

        AuditService::log('report_exported', 'election', (string) $e['id'], 'Mengunduh laporan ' . $kind . ' (' . $ext . ') ' . $e['election_code']);

        $mime = $ext === 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
        session_write_close();
        header('Content-Type: ' . $mime);
        header('Content-Disposition: attachment; filename="' . ReportService::filename($kind, $e, $ext) . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }
}
'@

$F_BackupController = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\AuditService;
use App\Services\BackupService;

/** Cadangan database (hanya Super Admin; diatur di routes/web.php). */
final class BackupController
{
    public function index(): void
    {
        View::render('backup/index', [
            'title' => 'Backup',
            'files' => BackupService::listFiles(),
            'logs'  => BackupService::recentLogs(10),
        ], 'main');
    }

    public function create(): void
    {
        $r = BackupService::create((int) auth_user()['id']);
        if (!$r['ok']) {
            AuditService::log('backup_failed', 'backup', null, 'Pembuatan cadangan gagal');
            flash('error', 'Cadangan gagal dibuat. ' . $r['error']);
            redirect('/backup');
        }
        AuditService::log('backup_created', 'backup', null, 'Cadangan dibuat: ' . $r['file']);
        flash('success', 'Cadangan dibuat: ' . $r['file'] . ' (' . BackupService::humanSize($r['size']) . '). Unduh dan simpan salinannya di tempat aman.');
        redirect('/backup');
    }

    public function download(string $name): void
    {
        $file = $this->file($name);
        AuditService::log('backup_downloaded', 'backup', null, 'Mengunduh cadangan ' . $name);

        session_write_close();
        header('Content-Type: application/octet-stream');
        header('Content-Disposition: attachment; filename="' . $name . '"');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    public function delete(string $name): void
    {
        $this->file($name);
        if (!BackupService::delete($name)) {
            flash('error', 'Berkas cadangan gagal dihapus.');
            redirect('/backup');
        }
        AuditService::log('backup_deleted', 'backup', null, 'Menghapus cadangan ' . $name);
        flash('success', 'Cadangan dihapus.');
        redirect('/backup');
    }

    private function file(string $name): string
    {
        if (!BackupService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $p = BackupService::path($name);
        if (!is_file($p)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        return $p;
    }
}
'@

$F_SystemController = @'
<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\SettingService;
use App\Services\SystemCheckService;

final class SystemController
{
    public function index(): void
    {
        View::render('system/check', [
            'title'  => 'Sistem',
            'check'  => SystemCheckService::run(),
            'school' => SettingService::get('school_name', ''),
        ], 'main');
    }

    public function saveSchool(): void
    {
        $name = (string) preg_replace('/\s+/u', ' ', Input::str('school_name'));
        if (mb_strlen($name) > 100) {
            flash('error', 'Nama sekolah maksimal 100 karakter.');
            redirect('/system');
        }
        SettingService::set('school_name', $name);
        AuditService::log('school_name_saved', 'setting', null, 'Mengubah nama sekolah untuk kop laporan');
        flash('success', 'Nama sekolah disimpan.');
        redirect('/system');
    }
}
'@

# =====================================================================
#  TAMPILAN
# =====================================================================

$V_ReportsIndex = @'
<?php // NESTA-FASE08
$isAdmin = in_array($role, ['super_admin', 'admin'], true);
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Laporan</h2>
  <p class="text-secondary mb-0">
    Unduh laporan PDF atau Excel. Laporan tidak pernah memuat pilihan individu pemilih dan tidak memuat jam memilih.
    Laporan hasil hanya tersedia setelah hasil dibuka oleh Kepala Sekolah.
  </p>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr>
          <th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th>
          <?php if ($isAdmin): ?><th>Laporan partisipasi</th><?php endif; ?>
          <th>Laporan hasil resmi</th>
        </tr>
      </thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <?php $id = (int) $r['id']; ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?> / <?= (int) $r['voter_count'] ?></td>
          <?php if ($isAdmin): ?>
            <td class="text-nowrap">
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.xlsx')) ?>">Excel</a>
            </td>
          <?php endif; ?>
          <td class="text-nowrap">
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.xlsx')) ?>">Excel</a>
            <?php else: ?>
              <span class="small text-secondary">Belum dibuka</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">Nama sekolah pada kop laporan diatur Super Admin di menu Sistem.</p>
'@

$V_BackupIndex = @'
<?php // NESTA-FASE08 ?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Backup Database</h2>
    <p class="text-secondary mb-0">Salinan seluruh data aplikasi. Buat cadangan sebelum pemilihan dimulai, setelah ditutup, dan sebelum hasil dibuka.</p>
  </div>
  <form method="post" action="<?= e(url('/backup/create')) ?>" class="m-0">
    <?= csrf_field() ?>
    <button type="submit" class="btn btn-nesta" data-loading-text="Membuat cadangan...">+ Buat Cadangan Sekarang</button>
  </form>
</div>

<div class="alert alert-warning" role="alert">
  Berkas cadangan berisi <strong>seluruh data</strong>, termasuk hash password dan data suara. Simpan di tempat aman,
  jangan dikirim lewat grup atau diunggah ke layanan umum. Pemulihan dilakukan manual (lihat DEPLOY.md), bukan dari halaman ini.
</div>

<div class="glass p-2 p-md-3 mb-4">
  <h3 class="h5 px-1 pt-1">Berkas cadangan di server</h3>
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Berkas</th><th>Dibuat</th><th class="text-end">Ukuran</th><th></th></tr></thead>
      <tbody>
      <?php if (!$files): ?>
        <tr><td colspan="4" class="text-center text-secondary py-4">Belum ada berkas cadangan.</td></tr>
      <?php endif; ?>
      <?php foreach ($files as $f): ?>
        <tr>
          <td><code><?= e($f['name']) ?></code></td>
          <td class="small text-secondary"><?= e(date('d/m/Y H:i', $f['time'])) ?></td>
          <td class="text-end"><?= e(\App\Services\BackupService::humanSize($f['size'])) ?></td>
          <td class="text-end text-nowrap">
            <a class="btn btn-sm btn-outline-light" href="<?= e(url('/backup/download/' . rawurlencode($f['name']))) ?>">Unduh</a>
            <form method="post" action="<?= e(url('/backup/delete/' . rawurlencode($f['name']))) ?>" class="d-inline"
                  data-confirm="Hapus berkas cadangan ini dari server? Pastikan Anda sudah mengunduh salinannya.">
              <?= csrf_field() ?>
              <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
            </form>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<div class="glass p-2 p-md-3 mb-4">
  <h3 class="h5 px-1 pt-1">Riwayat terakhir</h3>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>Waktu</th><th>Berkas</th><th>Oleh</th><th class="text-end">Ukuran</th><th>Hasil</th></tr></thead>
      <tbody>
      <?php if (!$logs): ?>
        <tr><td colspan="5" class="text-center text-secondary py-3">Belum ada riwayat.</td></tr>
      <?php endif; ?>
      <?php foreach ($logs as $l): ?>
        <tr>
          <td class="text-nowrap small"><?= e($l['created_at']) ?></td>
          <td><code><?= e($l['file_name']) ?></code></td>
          <td><?= e($l['username'] ?? 'otomatis') ?></td>
          <td class="text-end"><?= e(\App\Services\BackupService::humanSize((int) $l['file_size'])) ?></td>
          <td><span class="badge <?= $l['status'] === 'success' ? 'text-bg-success' : 'text-bg-danger' ?>"><?= $l['status'] === 'success' ? 'Berhasil' : 'Gagal' ?></span></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<div class="glass p-4">
  <h3 class="h5">Cadangan otomatis</h3>
  <p class="small text-secondary mb-2">
    Jalankan perintah ini terjadwal (Task Scheduler di Windows, atau cron di hosting). Angka di belakang = jumlah cadangan otomatis yang disimpan (bawaan 14).
  </p>
  <code>php bin/backup.php 14</code>
</div>
'@

$V_SystemCheck = @'
<?php // NESTA-FASE08
$labels = ['ok' => '&#10003;', 'warn' => '!', 'bad' => '&#10007;'];
$group  = '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/system.css')) ?>">

<div class="mb-3">
  <h2 class="h3 mb-1">Sistem dan Kesiapan Online</h2>
  <p class="text-secondary mb-0">
    Periksa ini sebelum website dibuka untuk umum. Peringatan kuning wajar selama masih di komputer lokal (Laragon);
    semua harus hijau saat pemilihan sungguhan berjalan di server online.
  </p>
</div>

<div class="row g-3 mb-3">
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['ok'] ?></div><div class="stat-label">Baik</div></div></div>
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['warn'] ?></div><div class="stat-label">Perlu perhatian</div></div></div>
  <div class="col-4"><div class="glass stat-tile h-100"><div class="stat-value"><?= (int) $check['bad'] ?></div><div class="stat-label">Harus diperbaiki</div></div></div>
</div>

<div class="glass p-4 mb-3">
  <?php foreach ($check['items'] as $it): ?>
    <?php if ($it['group'] !== $group): ?>
      <?php if ($group !== ''): ?></ul><?php endif; ?>
      <?php $group = $it['group']; ?>
      <h3 class="h6 text-secondary text-uppercase mt-3 mb-2"><?= e($group) ?></h3>
      <ul class="checklist list-unstyled mb-0">
    <?php endif; ?>
    <li class="<?= e($it['status']) ?>">
      <span class="mark"><?= $labels[$it['status']] ?></span>
      <span><?= e($it['label']) ?><?= $it['detail'] !== '' ? ' <span class="text-secondary small">(' . e($it['detail']) . ')</span>' : '' ?></span>
    </li>
  <?php endforeach; ?>
  <?php if ($group !== ''): ?></ul><?php endif; ?>
</div>

<div class="glass p-4">
  <h3 class="h5 mb-1">Nama sekolah untuk kop laporan</h3>
  <p class="small text-secondary">Tampil di bagian atas laporan PDF. Boleh dikosongkan.</p>
  <form method="post" action="<?= e(url('/system/school')) ?>" class="row g-2" novalidate>
    <?= csrf_field() ?>
    <div class="col-md">
      <input type="text" class="form-control" name="school_name" maxlength="100" value="<?= e($school) ?>" placeholder="Contoh: SMA Negeri 1 Contoh">
    </div>
    <div class="col-md-auto"><button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan</button></div>
  </form>
</div>
'@

$A_SystemCss = @'
/* NESTA-FASE08 - status "perlu perhatian" pada daftar periksa */
.checklist .warn .mark { background: #facc1522; color: #facc15; border: 1px solid #facc15; }
'@

# =====================================================================
#  BIN, PANDUAN, DAN BERKAS PENDUKUNG
# =====================================================================

$F_BinBackup = @'
<?php
// NESTA-FASE08
// Cadangan otomatis lewat terminal. Contoh: php bin/backup.php 14   (simpan 14 cadangan otomatis terbaru)
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit('Not Found');
}

require dirname(__DIR__) . '/bootstrap/app.php';
require dirname(__DIR__) . '/bootstrap/database.php';
require dirname(__DIR__) . '/bootstrap/web.php';

$keep = (isset($argv[1]) && ctype_digit($argv[1])) ? (int) $argv[1] : 14;
$r = App\Services\BackupService::create(null);

if (!$r['ok']) {
    fwrite(STDERR, '[GAGAL] ' . $r['error'] . PHP_EOL);
    exit(1);
}

$removed = App\Services\BackupService::prune($keep);
echo '[OK] ' . $r['file'] . ' (' . App\Services\BackupService::humanSize($r['size']) . ')';
echo $removed > 0 ? ', ' . $removed . ' cadangan lama dihapus' : '';
echo PHP_EOL;
'@

$F_BinHtaccess = @'
# NESTA-FASE08 Folder ini tidak boleh diakses langsung dari web (Apache 2.4)
Require all denied
'@

$F_EnvProd = @'
# NESTA-FASE08 - contoh .env untuk SERVER ONLINE. Salin menjadi .env di server, lalu isi nilainya.
APP_NAME=NESTA E-VOTING
APP_ENV=production
APP_DEBUG=false
APP_URL=https://evoting.contoh-sekolah.sch.id
APP_KEY=ISI_DENGAN_64_KARAKTER_ACAK

DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=nama_database_di_hosting
DB_USER=user_database_di_hosting
DB_PASS=password_database_di_hosting

# Jika QR sudah pernah dicetak, nilai ini HARUS sama dengan .env lokal. Jika belum, isi 64 karakter acak baru.
TOKEN_PEPPER=ISI_DENGAN_64_KARAKTER_ACAK
SESSION_SECURE=true
'@

$F_DeployMd = @'
<!-- NESTA-FASE08 -->
# Panduan Memindahkan NESTA E-VOTING ke Server Online

Panduan ini untuk pemilihan sungguhan yang diakses siswa lewat internet.

## 1. Syarat hosting

- PHP 8.2 atau lebih baru, dengan ekstensi: pdo_mysql, mbstring, gd, zip, openssl, fileinfo, dom, curl, xml, xmlwriter, simplexml.
- **MySQL 8.0 atau lebih baru.** MariaDB TIDAK didukung (kueri voting memakai `FOR UPDATE OF`).
- HTTPS aktif (sertifikat gratis Let's Encrypt biasanya tersedia di panel hosting).
- Bisa mengarahkan **document root ke folder `public`**. Jika tidak bisa, letakkan seluruh folder project di luar `public_html`, lalu salin isi folder `public` ke `public_html` dan ubah dua baris `require dirname(__DIR__)` di `index.php` agar menunjuk ke folder project.

## 2. Langkah pemindahan

1. Di komputer lokal, buka menu **Backup > Buat Cadangan**, lalu unduh berkasnya.
2. Di hosting, buat database MySQL kosong (catat nama, user, dan passwordnya).
3. Impor cadangan: ekstrak `.sql.gz` lalu impor lewat phpMyAdmin, atau `gunzip -c berkas.sql.gz | mysql -u USER -p NAMA_DB`.
4. Unggah folder project **tanpa** `.env`, `storage/uploads/*`, `storage/backups/*`, `storage/cache/*`, `storage/logs/*`, dan `public/status.php`. Folder `vendor` ikut diunggah (atau jalankan `composer install --no-dev` di server jika ada akses terminal).
5. Salin `.env.production.example` menjadi `.env` di server dan isi nilainya (lihat bagian 3).
6. Unggah juga isi `storage/uploads` (foto calon dan gambar kartu) bila pemilihan sudah dibuat di lokal.
7. Pastikan folder `storage` dan isinya dapat ditulisi oleh PHP.
8. Buka website, login sebagai Super Admin, lalu buka menu **Sistem**. Semua item harus hijau.

## 3. Nilai penting di .env server

| Kunci | Nilai |
| --- | --- |
| APP_ENV | production |
| APP_DEBUG | false |
| SESSION_SECURE | true (setelah HTTPS aktif) |
| TOKEN_PEPPER | **sama dengan .env lokal jika QR sudah dicetak** |

## 4. QR Code dan alamat website

QR berisi alamat lengkap website. Karena itu:

- **Paling aman: terbitkan dan cetak QR SETELAH website online**, dengan alamat website resmi di kolom "Alamat website yang ditulis di QR".
- QR yang dicetak saat masih di Laragon berisi alamat lokal dan tidak bisa dibuka siswa.
- Jangan mengubah `TOKEN_PEPPER` setelah QR dicetak: semua QR akan tidak berlaku.

## 5. Daftar periksa hari pelaksanaan

1. Buat cadangan database.
2. Pastikan menu Sistem tidak punya item merah.
3. Uji satu siswa percobaan dari HP: scan QR, pilih, kirim. Setelah itu hapus pemilihan percobaan (status Draf) atau gunakan pemilihan terpisah.
4. Mulai pemilihan. Pantau lewat Monitoring.
5. Tutup pemilihan, lalu buat cadangan lagi.
6. Pastikan pemeriksaan konsistensi di Monitoring hijau.
7. Kepala Sekolah membuka hasil lewat menu Pembukaan Hasil.
8. Unduh Laporan Hasil (PDF dan Excel) dan simpan bersama cadangan terakhir.

## 6. Cadangan otomatis

- Windows (Task Scheduler): jalankan `php C:\laragon\www\nesta-evoting\bin\backup.php 14` tiap hari atau tiap jam selama pemilihan.
- Linux/hosting (cron): `0 * * * * php /home/USER/nesta-evoting/bin/backup.php 14`

## 7. Memulihkan cadangan (manual)

1. Ekstrak berkas `.sql.gz`.
2. Impor ke database kosong lewat phpMyAdmin atau `mysql -u USER -p NAMA_DB < berkas.sql`.
3. Berkas cadangan memuat perintah `DROP TABLE`, jadi tabel yang ada akan ditimpa.

## 8. Setelah pemilihan selesai

- Simpan cadangan terakhir dan laporan hasil di tempat aman (hanya orang berwenang).
- Hapus berkas cadangan lama dari server, karena berisi data suara dan hash password.
- Tonaktifkan atau hapus akun yang tidak dipakai lagi.
'@

# =====================================================================
#  UJI (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_Fase08Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $out = [];
    $out[] = 'REP_OK ' . count(App\Services\ReportService::electionList());
    $s = App\Services\SystemCheckService::run();
    $out[] = 'SYS_OK ' . count($s['items']);
    $t = App\Services\ReportService::selfTest();
    $out[] = 'PDF_' . ($t['pdf'] ? 'y' : 'n');
    $out[] = 'XLS_' . ($t['xlsx'] ? 'y' : 'n');
    if ($t['error'] !== null) {
        $out[] = '(' . $t['error'] . ')';
    }
    $b = App\Services\BackupService::create(null);
    $out[] = 'BAK_' . ($b['ok'] ? 'y' : 'n ' . $b['error']);
    echo implode(' ', $out);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# 1. routes/web.php
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 08: laporan PDF dan Excel ----
    ['GET',  '/reports',                          'ReportController@index',             ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/reports/{id}/participation.pdf',   'ReportController@participationPdf',  ['auth', 'role:super_admin,admin']],
    ['GET',  '/reports/{id}/participation.xlsx',  'ReportController@participationXlsx', ['auth', 'role:super_admin,admin']],
    ['GET',  '/reports/{id}/results.pdf',         'ReportController@resultsPdf',        ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/reports/{id}/results.xlsx',        'ReportController@resultsXlsx',       ['auth', 'role:super_admin,admin,kepala_sekolah']],

    // ---- Fase 08: backup dan sistem (HANYA Super Admin) ----
    ['GET',  '/backup',                  'BackupController@index',    ['auth', 'role:super_admin']],
    ['POST', '/backup/create',           'BackupController@create',   ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/backup/download/{name}',  'BackupController@download', ['auth', 'role:super_admin']],
    ['POST', '/backup/delete/{name}',    'BackupController@delete',   ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/system',                  'SystemController@index',    ['auth', 'role:super_admin']],
    ['POST', '/system/school',           'SystemController@saveSchool', ['auth', 'role:super_admin', 'csrf']],
];

'@

# 2. layouts/main.php: menu navigasi
$P_NavRegex = "\['/audit',\s+'Audit',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/audit',           'Audit',          ['super_admin']],
    ['/reports',         'Laporan',        ['super_admin', 'admin', 'kepala_sekolah']],
    ['/backup',          'Backup',         ['super_admin']],
    ['/system',          'Sistem',         ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 3. dashboard Super Admin
$P_DashSARegex = "\['Backup',\s+'Cadangan database',\s+'Fase 08', null\],"
$P_DashSANew = @'
['Laporan',       'Unduh laporan PDF dan Excel',                               'Aktif', '/reports'],
        ['Backup',        'Cadangan database (unduh dan simpan di tempat aman)',       'Aktif', '/backup'],
        ['Sistem',        'Pemeriksaan kesiapan sebelum website dibuka untuk umum',    'Aktif', '/system'],
'@
$P_DashSANew = $P_DashSANew.TrimEnd("`r","`n")

# 4. dashboard Admin
$P_DashAdRegex = "\['Monitoring',\s+'Pantau partisipasi \(dibuka dari halaman pemilihan\)',\s+'Aktif', '/elections'\],"
$P_DashAdNew = @'
['Monitoring',          'Pantau partisipasi (dibuka dari halaman pemilihan)', 'Aktif', '/elections'],
        ['Laporan',             'Unduh laporan partisipasi dan hasil (PDF, Excel)',   'Aktif', '/reports'],
'@
$P_DashAdNew = $P_DashAdNew.TrimEnd("`r","`n")

# 5. dashboard Kepala Sekolah
$P_DashKsRegex = "\['Pembukaan Hasil',\s+'Otorisasi dengan PIN, animasi scan tangan',\s+'Aktif',\s+'/ceremony'\],"
$P_DashKsNew = @'
['Pembukaan Hasil',  'Otorisasi dengan PIN, animasi scan tangan',    'Aktif',   '/ceremony'],
        ['Laporan Hasil',    'Unduh laporan hasil resmi (PDF, Excel)',       'Aktif',   '/reports'],
'@
$P_DashKsNew = $P_DashKsNew.TrimEnd("`r","`n")

# 6. elections/show.php: tombol Laporan
$P_ShowOld = 'Hasil</a>'
$P_ShowNew = @'
Hasil</a>
      <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports')) ?>">Laporan</a>
'@
$P_ShowNew = $P_ShowNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 07'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 07...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Services\ResultService.php','app\Services\CeremonyService.php','app\Services\MonitorService.php','app\Controllers\CeremonyController.php','app\Controllers\ResultController.php','app\Models\Election.php','app\Models\Voter.php','app\Helpers\Input.php','app\Views\layouts\main.php','app\Views\elections\show.php','app\Views\dashboard\index.php','public\assets\css\results.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 07 belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -match 'Fase 07') { Say-Ok 'routes/web.php sudah berisi rute Fase 07' }
    else { Say-Warn 'routes/web.php tidak memuat rute Fase 07. Pastikan Fase 07 sudah berhasil dijalankan.' }

    foreach ($lib in @(@('dompdf\dompdf','Dompdf (PDF)'), @('phpoffice\phpspreadsheet','PhpSpreadsheet (Excel)'))) {
        if (Test-Path (Join-Path $ProjectRoot ('vendor\' + $lib[0]))) { Say-Ok ('Library ' + $lib[1] + ' terpasang') }
        else { Say-Warn ('Library ' + $lib[1] + ' belum ada di vendor. Jalankan: composer install (di terminal Laragon, folder project).') }
    }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.backup_logs) + (SELECT COUNT(*) FROM nesta_evoting.system_settings) + (SELECT COUNT(*) FROM nesta_evoting.elections);'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel backup_logs, system_settings, elections bisa diakses'
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Memeriksa struktur database dan menyiapkan folder'
    # -------------------------------------------------------------
    $cols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND ((table_name='backup_logs' AND column_name IN ('file_name','file_size','status','created_by','created_at')) OR (table_name='system_settings' AND column_name IN ('setting_key','setting_value')));"
    if ($cols -eq '7') { Say-Ok 'Semua kolom yang dibutuhkan Fase 08 sudah ada. TIDAK ada perubahan database.' }
    else { throw ('Struktur backup_logs/system_settings tidak sesuai (kolom ditemukan: ' + $cols + ' dari 7).') }

    $ver = Mysql-Scalar 'SELECT VERSION();'
    if ($ver -match 'MariaDB') { Say-Warn ('Server database adalah MariaDB (' + $ver + '). Aplikasi ini dirancang untuk MySQL 8; pakai hosting MySQL 8 untuk pemilihan sungguhan.') }
    else { Say-Ok ('MySQL versi ' + $ver) }

    foreach ($d in @('app/Views/reports','app/Views/backup','app/Views/system','app/Services','app/Controllers','public/assets/css','bin','storage/backups','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Database dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Services/SettingService.php'          $F_SettingService      'Membaca/menyimpan pengaturan umum (nama sekolah)'
    Write-Full 'app/Services/ReportService.php'           $F_ReportService       'Laporan PDF (Dompdf) dan Excel (PhpSpreadsheet) - kerangka kosong Fase 01 diisi'
    Write-Full 'app/Services/BackupService.php'           $F_BackupService       'Cadangan database dengan PHP murni, daftar, hapus, pangkas'
    Write-Full 'app/Services/SystemCheckService.php'      $F_SystemCheckService  'Daftar periksa kesiapan online'
    Write-Full 'app/Controllers/ReportController.php'     $F_ReportController    'Halaman laporan dan unduhan PDF/Excel'
    Write-Full 'app/Controllers/BackupController.php'     $F_BackupController    'Halaman backup (Super Admin)'
    Write-Full 'app/Controllers/SystemController.php'     $F_SystemController    'Halaman sistem dan nama sekolah (Super Admin)'
    Write-Full 'app/Views/reports/index.php'              $V_ReportsIndex        'Daftar pemilihan dengan tombol unduh laporan'
    Write-Full 'app/Views/backup/index.php'               $V_BackupIndex         'Daftar cadangan, buat, unduh, hapus, riwayat'
    Write-Full 'app/Views/system/check.php'               $V_SystemCheck         'Daftar periksa kesiapan online dan nama sekolah'
    Write-Full 'public/assets/css/system.css'             $A_SystemCss           'Gaya status "perlu perhatian"'
    Write-Full 'bin/backup.php'                           $F_BinBackup           'Cadangan otomatis lewat terminal / Task Scheduler / cron'
    Write-Full 'bin/.htaccess'                            $F_BinHtaccess         'Folder bin tidak bisa dibuka dari web'
    Write-Full '.env.production.example'                  $F_EnvProd             'Contoh .env untuk server online'
    Write-Full 'DEPLOY.md'                                $F_DeployMd            'Panduan pemindahan ke hosting dan daftar periksa hari pelaksanaan'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 11 rute di bagian paling bawah (reports, backup, system)' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Laporan", "Backup", "Sistem" di bar navigasi (sesuai peran)' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashSARegex $P_DashSANew 'Dashboard Super Admin: kartu Laporan, Backup, Sistem menjadi Aktif' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashAdRegex $P_DashAdNew 'Dashboard Admin: kartu Laporan' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashKsRegex $P_DashKsNew 'Dashboard Kepala Sekolah: kartu Laporan Hasil' -Regex
    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Laporan" di samping tombol "Hasil"'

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
    Show-Step 5 'Uji PDF, Excel, backup, dan uji cepat lewat Apache'
    # -------------------------------------------------------------
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase08test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Fase08Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'REP_OK \d+ SYS_OK \d+ PDF_y XLS_y BAK_y') {
            Say-Ok 'Uji berhasil: PDF dan Excel bisa dibuat, cadangan database pertama sudah dibuat (storage\backups)'
        }
        else { Say-Warn ('Uji layanan belum lolos. Pesan: ' + $r.Output.Trim() + ' | Coba: composer install, lalu jalankan ulang skrip ini.') }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/reports','/reports/1/participation.pdf','/reports/1/participation.xlsx','/reports/1/results.pdf','/reports/1/results.xlsx','/backup','/backup/download/contoh.sql','/system')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $code = Get-HttpStatus ($baseUrl + '/backup/create')
        if ($code -eq 405) { Say-Ok '/backup/create hanya menerima POST (GET ditolak 405)' }
        else { Say-Warn ('/backup/create lewat GET memberi kode ' + $code + ' (harapannya 405).') }
        $code = Get-HttpStatus ($baseUrl + '/assets/css/system.css')
        if ($code -eq 200) { Say-Ok '/assets/css/system.css dapat dimuat' } else { Say-Warn ('/assets/css/system.css memberi kode ' + $code) }
        Say-Info 'Uji di balik login (unduh laporan, buat cadangan, menu Sistem) dilakukan manual, lihat daftar uji di chat.'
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
    Move-Bar $pct 100 'Fase 08 selesai'; $pct = 100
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
        'FASE 08 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Semua peran  : menu "Laporan" (PDF dan Excel)',
        'Super Admin  : menu "Backup" dan "Sistem"',
        'Laporan hasil hanya bisa diunduh setelah hasil DIBUKA.',
        'Cadangan otomatis: php bin\backup.php 14',
        'Panduan online: baca DEPLOY.md di folder project.',
        '',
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
    Write-Typing '  Berikutnya: uji menyeluruh dan pemindahan ke server online (lihat DEPLOY.md).' 'Cyan' 14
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
