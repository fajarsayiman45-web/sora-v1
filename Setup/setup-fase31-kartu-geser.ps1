<#
.SYNOPSIS
    NESTA E-VOTING - Fase 31: Kartu Pemilih Bisa Digeser Bebas (posisi, ukuran, huruf, tebal, warna)

.DESCRIPTION
    Menambah "mode geser bebas" pada editor Desain Kartu Login:
      - Setiap komponen kartu bisa DIGESER dengan mouse / jari:
        logo, judul, sub judul, nama pemilih, kelas/NIS, nama pemilihan, QR Code, catatan bawah.
      - QR Code dan logo bisa DIPERBESAR / DIPERKECIL (tarik kotak biru di sudut, atau geser slider).
      - Setiap tulisan bisa diubah: JENIS HURUF, UKURAN, TEBAL (bold), MIRING, RATA (kiri/tengah/kanan), WARNA.
      - Susunan disimpan terpisah untuk kartu MENDATAR dan kartu TEGAK.
      - Hasil yang sama dipakai di halaman Cetak Contoh dan di cetak kartu asli (QR asli).
      - Mode ini bisa dimatikan kapan saja; kartu kembali ke susunan otomatis lama.

    PERUBAHAN DATABASE: hanya menambah 1 kolom (layout_json) di tabel card_designs.
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase31-...
    Aman dijalankan berulang kali.
    Syarat: Fase 04C sampai 30 sudah dijalankan, Laragon (Apache + MySQL) menyala.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase31-kartu-geser.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 31' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|[123][0-9])'
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null
$script:mysql     = $null
$script:my        = @()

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
function Mysql-Scalar { param([string]$Sql)
    $r = Invoke-Native $script:mysql ($script:my + @('-N','-B','-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
    return $r.Output.Trim()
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase31-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[string]$Guard='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn "$Rel tidak ditemukan."; return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) { Say-Warn "$Rel sudah Anda ubah sendiri, tidak ditambal (pakai -Force)."; return }
    $text = $raw -replace "`r`n", "`n"
    $oldN = ($Old -replace "`r`n", "`n").TrimEnd("`n")
    $newN = ($New -replace "`r`n", "`n").TrimEnd("`n")
    if (($Guard -ne '' -and $text.Contains($Guard)) -or $text.Contains($newN)) {
        Write-Host "  [=] $Rel (tambalan sudah terpasang: $Note)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return
    }
    $idx = $text.IndexOf($oldN)
    if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) {
        Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya. [$Note]"; return
    }
    $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL)" -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
}

# =====================================================================
#  FILE BARU - SERVICE (menyimpan, memeriksa, dan membuat CSS susunan kartu)
# =====================================================================
$F_CardLayoutService = @'
<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Services;

/**
 * Susunan bebas kartu login (posisi, ukuran, huruf, warna tiap komponen).
 * Disimpan sebagai JSON di card_designs.layout_json, terpisah untuk kartu mendatar dan tegak.
 * Semua nilai DIPERIKSA ulang di server (angka dibatasi, warna harus #rrggbb, huruf hanya dari daftar),
 * sehingga CSS yang dihasilkan aman.
 */
final class CardLayoutService
{
    public const ORIENTATIONS = ['landscape', 'portrait'];
    public const ROLES = ['logo', 'title', 'subtitle', 'name', 'meta', 'election', 'qr', 'footer'];
    public const TEXT  = ['title', 'subtitle', 'name', 'meta', 'election', 'footer'];

    /** kunci => [nama tampil, font-family CSS]. Huruf bawaan komputer, tidak butuh internet. */
    public const FONTS = [
        'default'   => ['Bawaan kartu', ''],
        'arial'     => ['Arial', 'Arial, Helvetica, sans-serif'],
        'verdana'   => ['Verdana', 'Verdana, Geneva, sans-serif'],
        'tahoma'    => ['Tahoma', 'Tahoma, Geneva, sans-serif'],
        'trebuchet' => ['Trebuchet MS', "'Trebuchet MS', Helvetica, sans-serif"],
        'segoe'     => ['Segoe UI', "'Segoe UI', system-ui, sans-serif"],
        'georgia'   => ['Georgia (berkait)', "Georgia, 'Times New Roman', serif"],
        'times'     => ['Times New Roman', "'Times New Roman', Times, serif"],
        'palatino'  => ['Palatino', "'Palatino Linotype', Palatino, 'Book Antiqua', serif"],
        'courier'   => ['Courier New', "'Courier New', Courier, monospace"],
        'impact'    => ['Impact (tebal besar)', "Impact, 'Arial Narrow Bold', sans-serif"],
        'comic'     => ['Comic Sans', "'Comic Sans MS', 'Comic Neue', cursive"],
        'script'    => ['Tulisan tangan', "'Brush Script MT', 'Segoe Script', cursive"],
    ];

    private static ?bool $has = null;
    /** @var array<int,array> */
    private static array $cache = [];

    /** Posisi awal (persen dari lebar / tinggi kartu). Ukuran huruf dalam satuan em (1 em = ukuran huruf dasar kartu). */
    public static function defaults(): array
    {
        $t = static fn(float $x, float $y, float $w, float $s, int $b = 0, string $a = 'left'): array => [
            'x' => $x, 'y' => $y, 'w' => $w, 's' => $s, 'b' => $b, 'i' => 0, 'a' => $a, 'c' => '', 'f' => 'default',
        ];
        return [
            'landscape' => [
                'logo'     => ['x' => 4.0,  'y' => 5.0,  'w' => 14.0],
                'title'    => $t(22, 6, 60, 1.15, 1),
                'subtitle' => $t(22, 17, 60, 0.8),
                'name'     => $t(4, 36, 58, 1.25, 1),
                'meta'     => $t(4, 50, 58, 0.9),
                'election' => $t(4, 59, 58, 0.78, 1),
                'qr'       => ['x' => 68.0, 'y' => 30.0, 'w' => 28.0],
                'footer'   => $t(4, 88, 92, 0.62, 0, 'center'),
            ],
            'portrait' => [
                'logo'     => ['x' => 38.0, 'y' => 3.0,  'w' => 24.0],
                'title'    => $t(6, 19, 88, 1.15, 1, 'center'),
                'subtitle' => $t(6, 25, 88, 0.8, 0, 'center'),
                'name'     => $t(6, 31, 88, 1.25, 1, 'center'),
                'meta'     => $t(6, 43, 88, 0.9, 0, 'center'),
                'election' => $t(6, 49, 88, 0.78, 1, 'center'),
                'qr'       => ['x' => 25.0, 'y' => 54.0, 'w' => 50.0],
                'footer'   => $t(6, 92, 88, 0.62, 0, 'center'),
            ],
        ];
    }

    /** @return array<string,string> kunci huruf => font-family */
    public static function fontFamilies(): array
    {
        $o = [];
        foreach (self::FONTS as $k => $f) {
            $o[$k] = $f[1];
        }
        return $o;
    }

    /** Apakah kolom layout_json sudah ada di database? */
    public static function available(): bool
    {
        if (self::$has === null) {
            try {
                self::$has = (bool) db()->query("SHOW COLUMNS FROM card_designs LIKE 'layout_json'")->fetch();
            } catch (\Throwable $e) {
                self::$has = false;
            }
        }
        return self::$has;
    }

    private static function num(mixed $v, float $min, float $max, float $fallback): float
    {
        if (!is_int($v) && !is_float($v) && !(is_string($v) && is_numeric($v))) {
            return $fallback;
        }
        return round(max($min, min($max, (float) $v)), 2);
    }

    /** Membersihkan JSON kiriman browser. Mengembalikan susunan lengkap yang sudah aman, atau null jika tidak sah. */
    public static function clean(string $json): ?array
    {
        $json = trim($json);
        if ($json === '' || strlen($json) > 30000) {
            return null;
        }
        $raw = json_decode($json, true);
        if (!is_array($raw)) {
            return null;
        }
        $def = self::defaults();
        $out = [];
        foreach (self::ORIENTATIONS as $o) {
            $src  = is_array($raw[$o] ?? null) ? $raw[$o] : [];
            $els  = is_array($src['els'] ?? null) ? $src['els'] : [];
            $item = [];
            foreach (self::ROLES as $r) {
                $e = is_array($els[$r] ?? null) ? $els[$r] : [];
                $d = $def[$o][$r];
                $row = [
                    'x' => self::num($e['x'] ?? null, -10, 98, (float) $d['x']),
                    'y' => self::num($e['y'] ?? null, -10, 98, (float) $d['y']),
                    'w' => self::num($e['w'] ?? null, 4, 100, (float) $d['w']),
                ];
                if (in_array($r, self::TEXT, true)) {
                    $row['s'] = self::num($e['s'] ?? null, 0.3, 6, (float) $d['s']);
                    $row['b'] = !empty($e['b']) ? 1 : 0;
                    $row['i'] = !empty($e['i']) ? 1 : 0;
                    $row['a'] = in_array($e['a'] ?? '', ['left', 'center', 'right'], true) ? (string) $e['a'] : (string) $d['a'];
                    $row['c'] = (is_string($e['c'] ?? null) && preg_match('/^#[0-9a-fA-F]{6}$/', $e['c'])) ? strtolower($e['c']) : '';
                    $row['f'] = (is_string($e['f'] ?? null) && isset(self::FONTS[$e['f']])) ? (string) $e['f'] : 'default';
                }
                $item[$r] = $row;
            }
            $out[$o] = ['free' => !empty($src['free']) ? 1 : 0, 'els' => $item];
        }
        return $out;
    }

    /** Susunan tersimpan untuk satu pemilihan (kosong bila belum pernah disimpan). */
    public static function stored(int $eid): array
    {
        if (isset(self::$cache[$eid])) {
            return self::$cache[$eid];
        }
        $out = [];
        if (self::available()) {
            try {
                $st = db()->prepare('SELECT layout_json FROM card_designs WHERE election_id = :e LIMIT 1');
                $st->execute(['e' => $eid]);
                $v = $st->fetchColumn();
                if (is_string($v) && $v !== '') {
                    $out = self::clean($v) ?? [];
                }
            } catch (\Throwable $e) {
                error_log('[cardlayout] ' . $e->getMessage());
            }
        }
        return self::$cache[$eid] = $out;
    }

    /** Apakah kartu orientasi ini memakai mode geser bebas? */
    public static function isFree(int $eid, string $orientation): bool
    {
        return (int) (self::stored($eid)[$orientation]['free'] ?? 0) === 1;
    }

    /** Menyimpan kiriman dari editor. Baris card_designs harus sudah ada (CardDesign::save dijalankan lebih dulu). */
    public static function saveFromPost(int $eid, string $json): void
    {
        if (!self::available()) {
            return;
        }
        $clean = self::clean($json);
        if ($clean === null) {
            return;
        }
        try {
            $st = db()->prepare('UPDATE card_designs SET layout_json = :j WHERE election_id = :e');
            $st->execute(['j' => json_encode($clean, JSON_UNESCAPED_UNICODE), 'e' => $eid]);
        } catch (\Throwable $e) {
            error_log('[cardlayout] ' . $e->getMessage());
        }
        unset(self::$cache[$eid]);
    }

    /** Menyalin susunan dari pemilihan lain (dipakai fitur "Salin desain"). */
    public static function copy(int $from, int $to): void
    {
        if (!self::available() || $from === $to) {
            return;
        }
        try {
            $st = db()->prepare(
                'UPDATE card_designs t JOIN card_designs s ON s.election_id = :f
                 SET t.layout_json = s.layout_json WHERE t.election_id = :t'
            );
            $st->execute(['f' => $from, 't' => $to]);
        } catch (\Throwable $e) {
            error_log('[cardlayout] ' . $e->getMessage());
        }
        unset(self::$cache[$to]);
    }

    /**
     * CSS tambahan untuk /elections/{id}/card.css.
     * Bagian dasar selalu dikirim (agar editor bisa mengaktifkan mode bebas); bagian per komponen
     * hanya untuk orientasi yang sudah disimpan dalam mode bebas.
     */
    public static function css(int $eid, string $sel): string
    {
        $s = $sel . '.vcard-free';
        $all  = [];
        $text = [];
        foreach (self::ROLES as $r) {
            $all[] = $s . ' [data-role="' . $r . '"]';
        }
        foreach (self::TEXT as $r) {
            $text[] = $s . ' [data-role="' . $r . '"]';
        }
        $o  = $s . ' .vcard-body{position:absolute;inset:0;padding:0;display:block;}' . "\n";
        $o .= $s . ' .vcard-head,' . $s . ' .vcard-main,' . $s . ' .vcard-info,' . $s . ' .vcard-titles{display:contents;}' . "\n";
        $o .= implode(',', $all) . '{position:absolute;margin:0;box-sizing:border-box;}' . "\n";
        $o .= implode(',', $text) . '{white-space:normal;overflow-wrap:anywhere;line-height:1.25;text-transform:none;letter-spacing:0;opacity:1;}' . "\n";
        $o .= $s . ' [data-role="qr"]{height:auto;aspect-ratio:1 / 1;}' . "\n";
        $o .= $s . ' [data-role="logo"]{height:auto;max-width:none;object-fit:contain;}' . "\n";

        $stored = self::stored($eid);
        foreach (self::ORIENTATIONS as $or) {
            if ((int) ($stored[$or]['free'] ?? 0) !== 1) {
                continue;
            }
            foreach (self::ROLES as $r) {
                $e = $stored[$or]['els'][$r];
                $p = 'left:' . $e['x'] . '%;top:' . $e['y'] . '%;width:' . $e['w'] . '%;';
                if (in_array($r, self::TEXT, true)) {
                    $p .= 'font-size:' . $e['s'] . 'em;font-weight:' . ($e['b'] ? 700 : 400) . ';font-style:' . ($e['i'] ? 'italic' : 'normal')
                        . ';text-align:' . $e['a'] . ';';
                    if ($e['c'] !== '') {
                        $p .= 'color:' . $e['c'] . ';';
                    }
                    $fam = self::FONTS[$e['f']][1] ?? '';
                    if ($fam !== '') {
                        $p .= 'font-family:' . $fam . ';';
                    }
                }
                $o .= $s . '.vcard-' . $or . ' [data-role="' . $r . '"]{' . $p . '}' . "\n";
            }
        }
        return $o;
    }
}
'@

# =====================================================================
#  FILE BARU - CSS EDITOR
# =====================================================================
$A_EditorCss = @'
/* NESTA-FASE31 - tampilan editor geser bebas. Tanpa style="" di HTML karena diblokir CSP. */
.vcard-editing { touch-action: none; -webkit-user-select: none; user-select: none; }
.vcard-editing [data-role="logo"],
.vcard-editing [data-role="title"],
.vcard-editing [data-role="subtitle"],
.vcard-editing [data-role="name"],
.vcard-editing [data-role="meta"],
.vcard-editing [data-role="election"],
.vcard-editing [data-role="qr"],
.vcard-editing [data-role="footer"] {
  cursor: move; touch-action: none; outline: 1px dashed rgba(255, 255, 255, .5); outline-offset: 2px;
}
.vcard-editing .ce-sel { outline: 2px solid #38bdf8 !important; outline-offset: 2px; }

.ce-handle {
  position: absolute; z-index: 30; width: 16px; height: 16px; border-radius: 4px; cursor: nwse-resize; touch-action: none;
  background: #38bdf8; border: 2px solid #ffffff; transform: translate(-50%, -50%); box-shadow: 0 2px 8px rgba(0, 0, 0, .6);
}

.ce-chips { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 12px; }
.ce-chip {
  padding: 4px 12px; border-radius: 99px; font-size: .8rem; font-weight: 600; cursor: pointer;
  color: #dbe4f5; background: rgba(8, 13, 30, .85); border: 1px solid rgba(255, 255, 255, .25);
}
.ce-chip:hover { border-color: #7dd3fc; color: #fff; }
.ce-chip.active { color: #fff; border-color: transparent; background: linear-gradient(135deg, #2563eb, #7c3aed); }

.ce-tools { padding: 12px; margin-bottom: 4px; border-radius: 14px; background: rgba(255, 255, 255, .05); border: 1px solid rgba(255, 255, 255, .14); }
.ce-sel-name { font-weight: 800; color: #7dd3fc; }
.ce-btns { display: flex; flex-wrap: wrap; gap: 6px; }
.ce-btns .btn.active { color: #fff; border-color: transparent; background: linear-gradient(135deg, #2563eb, #7c3aed); }
.ce-out { font-variant-numeric: tabular-nums; color: #7dd3fc; }
input.ce-color { width: 52px; height: 34px; padding: 2px; }
'@

# =====================================================================
#  FILE BARU - JAVASCRIPT EDITOR
# =====================================================================
$A_EditorJs = @'
// NESTA-FASE31 - editor kartu: geser komponen, ubah ukuran, huruf, tebal, warna
document.addEventListener('DOMContentLoaded', function () {
  var card = document.getElementById('vcard-preview');
  var panel = document.getElementById('ce-panel');
  var form = document.getElementById('card-form');
  var hiddenField = document.getElementById('layout_json');
  if (!card || !panel || !form || !hiddenField) { return; }

  function $(id) { return document.getElementById(id); }
  function parse(txt, fallback) {
    try { var v = JSON.parse(txt || ''); return (v && typeof v === 'object') ? v : fallback; } catch (e) { return fallback; }
  }
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function r2(v) { return Math.round(v * 100) / 100; }

  var ROLES = ['logo', 'title', 'subtitle', 'name', 'meta', 'election', 'qr', 'footer'];
  var TEXT  = ['title', 'subtitle', 'name', 'meta', 'election', 'footer'];
  var NAMES = {
    logo: 'Logo', title: 'Judul', subtitle: 'Sub judul', name: 'Nama pemilih',
    meta: 'Kelas / NIS', election: 'Nama pemilihan', qr: 'QR Code', footer: 'Catatan bawah'
  };
  var defaults = parse(panel.getAttribute('data-defaults'), {});
  var saved    = parse(panel.getAttribute('data-layout'), {});
  var fonts    = parse(panel.getAttribute('data-fonts'), {});

  function isText(r) { return TEXT.indexOf(r) > -1; }
  function copyInto(target, src) { Object.keys(src || {}).forEach(function (k) { target[k] = src[k]; }); return target; }
  function freshEls(o) {
    var els = {};
    ROLES.forEach(function (r) { els[r] = copyInto({}, (defaults[o] || {})[r]); });
    return els;
  }

  // Susunan per orientasi = bawaan + yang tersimpan
  var layouts = {};
  ['landscape', 'portrait'].forEach(function (o) {
    var els = freshEls(o);
    var s = (saved[o] && saved[o].els) || {};
    ROLES.forEach(function (r) { copyInto(els[r], s[r]); });
    layouts[o] = { free: !!(saved[o] && saved[o].free), els: els };
  });

  var selected = null, drag = null;
  var handle = document.createElement('div');
  handle.className = 'ce-handle';
  handle.hidden = true;
  card.appendChild(handle);

  var chips = Array.prototype.slice.call(panel.querySelectorAll('.ce-chip'));
  var tools = $('ce-tools'), body = $('ce-body'), freeBox = $('ce-free');

  function orient() { var f = form.elements['orientation']; return (f && f.value === 'portrait') ? 'portrait' : 'landscape'; }
  function cur() { return layouts[orient()]; }
  function sel() { return selected ? cur().els[selected] : null; }
  function elOf(r) { return card.querySelector('[data-role="' + r + '"]'); }

  // card.js menyetel ulang warna "nama pemilihan"; kita pulihkan warna pilihan pengguna sesudahnya
  function refreshAccent() { form.dispatchEvent(new Event('input', { bubbles: true })); }
  function fixElection() {
    var L = cur(), e = elOf('election');
    if (e && L.free && L.els.election.c) { e.style.color = L.els.election.c; }
  }
  form.addEventListener('input', fixElection);

  function applyPos(r) {
    var el = elOf(r);
    if (!el) { return; }
    var c = cur().els[r];
    el.style.left = c.x + '%';
    el.style.top = c.y + '%';
    el.style.width = c.w + '%';
  }
  function applyStyle(r) {
    var el = elOf(r);
    if (!el || !isText(r)) { return; }
    var c = cur().els[r];
    el.style.fontSize = c.s + 'em';
    el.style.fontWeight = c.b ? '700' : '400';
    el.style.fontStyle = c.i ? 'italic' : 'normal';
    el.style.textAlign = c.a || 'left';
    if (c.c) { el.style.color = c.c; } else { el.style.removeProperty('color'); }
    var fam = (c.f && fonts[c.f]) ? fonts[c.f] : '';
    if (fam) { el.style.fontFamily = fam; } else { el.style.removeProperty('font-family'); }
  }
  function clearEl(r) {
    var el = elOf(r);
    if (!el) { return; }
    ['left', 'top', 'width', 'font-size', 'font-weight', 'font-style', 'text-align', 'font-family'].forEach(function (p) { el.style.removeProperty(p); });
    if (r !== 'election') { el.style.removeProperty('color'); }
  }

  function place() {
    var L = cur();
    if (!selected || !L.free) { handle.hidden = true; return; }
    var el = elOf(selected);
    if (!el || el.hidden) { handle.hidden = true; return; }
    var cr = card.getBoundingClientRect(), er = el.getBoundingClientRect();
    handle.style.left = (er.right - cr.left) + 'px';
    handle.style.top = (er.bottom - cr.top) + 'px';
    handle.hidden = false;
  }

  function save() {
    var out = {};
    ['landscape', 'portrait'].forEach(function (o) { out[o] = { free: layouts[o].free ? 1 : 0, els: layouts[o].els }; });
    hiddenField.value = JSON.stringify(out);
  }

  function apply() {
    var L = cur();
    if (!L.free) {
      ROLES.forEach(clearEl);
      card.classList.remove('vcard-free', 'vcard-editing');
    } else {
      card.classList.add('vcard-free', 'vcard-editing');
      ROLES.forEach(function (r) { applyPos(r); applyStyle(r); });
    }
    refreshAccent();
    place();
  }
  function commit() {
    if (!selected) { return; }
    applyPos(selected);
    applyStyle(selected);
    if (selected === 'election') { refreshAccent(); }
    place();
    save();
  }

  function syncTools() {
    var c = sel();
    if (!c) { return; }
    var t = isText(selected);
    panel.querySelectorAll('[data-text-only]').forEach(function (n) { n.hidden = !t; });
    $('ce-sel-name').textContent = NAMES[selected];
    $('ce-w').value = c.w;
    $('ce-w-out').textContent = Math.round(c.w) + '%';
    if (t) {
      $('ce-font').value = c.f || 'default';
      $('ce-size').value = c.s;
      $('ce-size-out').textContent = String(c.s);
      $('ce-bold').classList.toggle('active', !!c.b);
      $('ce-italic').classList.toggle('active', !!c.i);
      panel.querySelectorAll('[data-al]').forEach(function (b) { b.classList.toggle('active', b.getAttribute('data-al') === c.a); });
      $('ce-color').value = c.c || '#ffffff';
    }
  }

  function select(r) {
    selected = r;
    ROLES.forEach(function (x) { var e = elOf(x); if (e) { e.classList.toggle('ce-sel', x === r); } });
    chips.forEach(function (b) { b.classList.toggle('active', b.getAttribute('data-role') === r); });
    tools.hidden = !r;
    if (r) { syncTools(); }
    place();
  }

  function syncFree() {
    var L = cur();
    freeBox.checked = L.free;
    body.hidden = !L.free;
  }

  // ---------------- Saklar mode bebas ----------------
  freeBox.addEventListener('change', function () {
    cur().free = freeBox.checked;
    body.hidden = !freeBox.checked;
    if (!freeBox.checked) { select(null); }
    apply();
    save();
  });

  // Ganti arah kartu (mendatar / tegak): pakai susunan milik arah itu
  form.addEventListener('change', function (ev) {
    if (ev.target && ev.target.name === 'orientation') {
      select(null);
      syncFree();
      apply();
      save();
    }
  });
  form.addEventListener('submit', save);

  chips.forEach(function (b) { b.addEventListener('click', function () { select(b.getAttribute('data-role')); }); });

  // ---------------- Menggeser dan memperbesar ----------------
  function roleOf(target) {
    var t = target && target.closest ? target.closest('[data-role]') : null;
    while (t && ROLES.indexOf(t.getAttribute('data-role')) < 0) {
      t = t.parentElement && t.parentElement.closest ? t.parentElement.closest('[data-role]') : null;
    }
    return (t && card.contains(t)) ? t.getAttribute('data-role') : null;
  }

  card.addEventListener('pointerdown', function (ev) {
    if (!cur().free) { return; }
    if (document.activeElement && document.activeElement.blur) { document.activeElement.blur(); }
    if (ev.target === handle) {
      if (!selected) { return; }
      ev.preventDefault();
      drag = { mode: 'size', role: selected, id: ev.pointerId };
      try { card.setPointerCapture(ev.pointerId); } catch (e) { /* abaikan */ }
      return;
    }
    var r = roleOf(ev.target);
    if (!r) { select(null); return; }
    ev.preventDefault();
    select(r);
    var c = cur().els[r];
    drag = { mode: 'move', role: r, id: ev.pointerId, sx: ev.clientX, sy: ev.clientY, ox: c.x, oy: c.y };
    try { card.setPointerCapture(ev.pointerId); } catch (e) { /* abaikan */ }
  });

  card.addEventListener('pointermove', function (ev) {
    if (!drag || ev.pointerId !== drag.id) { return; }
    var rect = card.getBoundingClientRect();
    var c = cur().els[drag.role];
    if (drag.mode === 'move') {
      c.x = r2(clamp(drag.ox + (ev.clientX - drag.sx) / rect.width * 100, -10, 98));
      c.y = r2(clamp(drag.oy + (ev.clientY - drag.sy) / rect.height * 100, -10, 98));
    } else {
      var el = elOf(drag.role);
      if (!el) { return; }
      var er = el.getBoundingClientRect();
      c.w = r2(clamp((ev.clientX - er.left) / rect.width * 100, 4, 100));
      if (selected === drag.role) { $('ce-w').value = c.w; $('ce-w-out').textContent = Math.round(c.w) + '%'; }
    }
    applyPos(drag.role);
    place();
    save();
  });

  function endDrag(ev) {
    if (!drag || (ev && ev.pointerId !== drag.id)) { return; }
    try { card.releasePointerCapture(drag.id); } catch (e) { /* abaikan */ }
    drag = null;
  }
  card.addEventListener('pointerup', endDrag);
  card.addEventListener('pointercancel', endDrag);
  window.addEventListener('resize', place);

  // Panah keyboard menggeser halus (Shift = lebih jauh)
  document.addEventListener('keydown', function (ev) {
    if (!selected || !cur().free) { return; }
    var tag = (document.activeElement && document.activeElement.tagName) || '';
    if (/^(INPUT|SELECT|TEXTAREA)$/.test(tag)) { return; }
    var step = ev.shiftKey ? 2 : 0.5, dx = 0, dy = 0;
    if (ev.key === 'ArrowLeft') { dx = -step; }
    else if (ev.key === 'ArrowRight') { dx = step; }
    else if (ev.key === 'ArrowUp') { dy = -step; }
    else if (ev.key === 'ArrowDown') { dy = step; }
    else { return; }
    ev.preventDefault();
    var c = sel();
    c.x = r2(clamp(c.x + dx, -10, 98));
    c.y = r2(clamp(c.y + dy, -10, 98));
    applyPos(selected);
    place();
    save();
  });

  // ---------------- Kotak pengaturan ----------------
  $('ce-font').addEventListener('change', function () { var c = sel(); if (!c) { return; } c.f = this.value; commit(); });
  $('ce-size').addEventListener('input', function () {
    var c = sel(); if (!c) { return; }
    c.s = r2(parseFloat(this.value) || 1);
    $('ce-size-out').textContent = String(c.s);
    commit();
  });
  $('ce-w').addEventListener('input', function () {
    var c = sel(); if (!c) { return; }
    c.w = r2(parseFloat(this.value) || 20);
    $('ce-w-out').textContent = Math.round(c.w) + '%';
    commit();
  });
  $('ce-bold').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.b = c.b ? 0 : 1; this.classList.toggle('active', !!c.b); commit(); });
  $('ce-italic').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.i = c.i ? 0 : 1; this.classList.toggle('active', !!c.i); commit(); });
  panel.querySelectorAll('[data-al]').forEach(function (b) {
    b.addEventListener('click', function () { var c = sel(); if (!c) { return; } c.a = b.getAttribute('data-al'); syncTools(); commit(); });
  });
  $('ce-color').addEventListener('input', function () { var c = sel(); if (!c) { return; } c.c = this.value.toLowerCase(); commit(); });
  $('ce-color-auto').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.c = ''; syncTools(); commit(); refreshAccent(); });
  $('ce-center').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.x = r2((100 - c.w) / 2); commit(); });
  $('ce-reset').addEventListener('click', function () {
    if (!window.confirm('Kembalikan semua posisi, ukuran, dan huruf ke susunan standar untuk arah kartu ini?')) { return; }
    cur().els = freshEls(orient());
    apply();
    if (selected) { syncTools(); }
    save();
  });

  // ---------------- Awal ----------------
  syncFree();
  select(null);
  apply();
  save();
});
'@

# =====================================================================
#  TAMBALAN - panel pengaturan di halaman editor (edit.php)
# =====================================================================
$P_PanelOld = '<form id="card-form"'
$P_PanelNew = @'
<div class="glass p-4 mb-3" id="ce-panel"
     data-defaults="<?= e((string) json_encode(\App\Services\CardLayoutService::defaults())) ?>"
     data-layout="<?= e((string) json_encode(\App\Services\CardLayoutService::stored($id))) ?>"
     data-fonts="<?= e((string) json_encode(\App\Services\CardLayoutService::fontFamilies())) ?>">
      <h3 class="h5 mb-1">Geser bebas: atur posisi, ukuran, dan huruf</h3>
      <p class="small text-secondary mb-3">
        Nyalakan saklar, lalu <strong>geser</strong> komponen langsung di pratinjau kartu (kanan).
        <strong>Klik</strong> komponen (atau tombol namanya di bawah) untuk mengubah huruf, ukuran, tebal, dan warna.
        Tarik <strong>kotak biru</strong> di sudut komponen untuk memperbesar / memperkecil.
        Panah keyboard menggeser halus. Susunan disimpan terpisah untuk kartu mendatar dan tegak.
        Jangan lupa klik <strong>Simpan Desain</strong> di bagian bawah.
      </p>
      <div class="form-check form-switch mb-3">
        <input class="form-check-input" type="checkbox" role="switch" id="ce-free">
        <label class="form-check-label" for="ce-free">Aktifkan geser bebas untuk arah kartu yang dipilih</label>
      </div>
      <div id="ce-body" hidden>
        <div class="ce-chips">
          <?php foreach (['logo' => 'Logo', 'title' => 'Judul', 'subtitle' => 'Sub judul', 'name' => 'Nama pemilih', 'meta' => 'Kelas / NIS', 'election' => 'Nama pemilihan', 'qr' => 'QR Code', 'footer' => 'Catatan bawah'] as $rk => $rl): ?>
            <button type="button" class="ce-chip" data-role="<?= e($rk) ?>"><?= e($rl) ?></button>
          <?php endforeach; ?>
        </div>
        <div class="ce-tools" id="ce-tools" hidden>
          <div class="mb-2">Komponen terpilih: <span class="ce-sel-name" id="ce-sel-name">-</span></div>
          <div class="row g-3">
            <div class="col-12" data-text-only>
              <label class="form-label small" for="ce-font">Jenis huruf</label>
              <select class="form-select form-select-sm" id="ce-font">
                <?php foreach (\App\Services\CardLayoutService::FONTS as $fk => $fv): ?>
                  <option value="<?= e($fk) ?>"><?= e($fv[0]) ?></option>
                <?php endforeach; ?>
              </select>
            </div>
            <div class="col-md-6" data-text-only>
              <label class="form-label small" for="ce-size">Ukuran huruf: <span class="ce-out" id="ce-size-out">1</span></label>
              <input type="range" class="form-range" id="ce-size" min="0.3" max="4" step="0.05" value="1">
            </div>
            <div class="col-md-6">
              <label class="form-label small" for="ce-w">Lebar / ukuran: <span class="ce-out" id="ce-w-out">20%</span></label>
              <input type="range" class="form-range" id="ce-w" min="4" max="100" step="0.5" value="20">
            </div>
            <div class="col-12" data-text-only>
              <div class="ce-btns">
                <button type="button" class="btn btn-sm btn-outline-light fw-bold" id="ce-bold" title="Tebal">B</button>
                <button type="button" class="btn btn-sm btn-outline-light fst-italic" id="ce-italic" title="Miring">I</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="left">Kiri</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="center">Tengah</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="right">Kanan</button>
              </div>
            </div>
            <div class="col-12" data-text-only>
              <label class="form-label small" for="ce-color">Warna tulisan</label>
              <div class="d-flex align-items-center gap-2">
                <input type="color" class="form-control form-control-color ce-color" id="ce-color" value="#ffffff">
                <button type="button" class="btn btn-sm btn-outline-light" id="ce-color-auto">Warna otomatis</button>
              </div>
            </div>
            <div class="col-12">
              <button type="button" class="btn btn-sm btn-outline-light" id="ce-center">Tengahkan kiri-kanan</button>
            </div>
          </div>
        </div>
        <div class="mt-3">
          <button type="button" class="btn btn-sm btn-outline-danger" id="ce-reset">Kembalikan susunan standar (arah ini)</button>
        </div>
      </div>
    </div>

    <form id="card-form"
'@

$P_HiddenOld = '<h3 class="h5 mb-3">Tata letak</h3>'
$P_HiddenNew = @'
<h3 class="h5 mb-3">Tata letak</h3>
        <input type="hidden" name="layout_json" id="layout_json" value="">
'@

$P_CssLinkOld = '<link rel="stylesheet" href="<?= e(url(''/assets/css/card.css'')) ?>">'
$P_CssLinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/card.css')) ?>">
<link rel="stylesheet" href="<?= e(url('/assets/css/card-editor.css')) ?>?v=31">
'@

$P_JsOld = '<script src="<?= e(url(''/assets/js/card.js'')) ?>"></script>'
$P_JsNew = @'
<script src="<?= e(url('/assets/js/card.js')) ?>"></script>
<script src="<?= e(url('/assets/js/card-editor.js')) ?>?v=31"></script>
'@

# =====================================================================
#  TAMBALAN - _card.php (bentuk satu kartu)
# =====================================================================
$P_CardOld = 'vcard-e<?= (int) $eid ?>"'
$P_CardNew = 'vcard-e<?= (int) $eid ?><?= \App\Services\CardLayoutService::isFree((int) $eid, $o) ? '' vcard-free'' : '''' ?>"'

# =====================================================================
#  TAMBALAN - CardController.php
# =====================================================================
$P_SaveOld = 'CardAssetService::deleteMany($oldFiles);'
$P_SaveNew = @'
\App\Services\CardLayoutService::saveFromPost($eid, (string) ($_POST['layout_json'] ?? ''));   // NESTA-FASE31
        CardAssetService::deleteMany($oldFiles);
'@

$P_CopyOld = 'AuditService::log(''card_design_copied'','
$P_CopyNew = @'
\App\Services\CardLayoutService::copy((int) $srcId, $eid);   // NESTA-FASE31
        AuditService::log('card_design_copied',
'@

$P_CssOld = 'echo $c . '' .vcard-election { color: '' . $ac . ''; }'' . "\n";'
$P_CssNew = @'
echo $c . ' .vcard-election { color: ' . $ac . '; }' . "\n";
        echo \App\Services\CardLayoutService::css((int) $e['id'], $c);   // NESTA-FASE31
'@

$P_CacheOld = 'header(''Cache-Control: private, max-age=3600'');'
$P_CacheNew = 'header(''Cache-Control: private, no-cache'');'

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
    $S = 'App\Services\CardLayoutService';
    $j = json_encode(['landscape' => ['free' => 1, 'els' => ['title' => ['x' => 10, 'y' => 10, 'w' => 50, 's' => 1.5, 'b' => 1, 'c' => '#FF0000', 'f' => 'georgia']]]]);
    $c = $S::clean($j);
    $ok1 = $c && $c['landscape']['els']['title']['c'] === '#ff0000' && count($c['landscape']['els']) === 8 && $c['portrait']['free'] === 0;
    $bad = $S::clean('{"landscape":{"free":1,"els":{"title":{"x":"abc","c":"red;}body{display:none","f":"hack"}}}}');
    $ok2 = $bad && $bad['landscape']['els']['title']['c'] === '' && $bad['landscape']['els']['title']['f'] === 'default';
    $css = $S::css(0, '.vcard-e0');
    $ok3 = strpos($css, '.vcard-e0.vcard-free') !== false;
    echo 'LAYOUT_' . ($ok1 ? 'y' : 'n') . ' SAFE_' . ($ok2 ? 'y' : 'n') . ' CSS_' . ($ok3 ? 'y' : 'n') . ' COL_' . ($S::available() ? 'y' : 'n');
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 31  |  Kartu Pemilih Geser Bebas' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 60)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Models\CardDesign.php','app\Controllers\CardController.php','app\Views\cards\_card.php','app\Views\cards\edit.php','app\Views\cards\print.php','public\assets\css\card.css','public\assets\js\card.js','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need + '. Pastikan Fase 04C sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP   : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }
    $script:mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if (-not $script:mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $script:mysql)
    $script:my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $script:my += ('-p' + $DbPass) }
    $t = Invoke-Native $script:mysql ($script:my + @('-N','-B','-e','SELECT COUNT(*) FROM nesta_evoting.card_designs;'))
    if ($t.Code -ne 0) { Say-Fail 'Tabel card_designs tidak bisa dibaca. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel card_designs bisa diakses'

    # ---------------- 2 ----------------
    Show-Step 2 'Database: menambah 1 kolom (layout_json) di tabel card_designs'
    Say-Info 'Hanya menambah kolom. Desain kartu, pemilih, dan suara yang sudah ada TIDAK diubah.'
    $n = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='card_designs' AND column_name='layout_json';"
    if ($n -eq '1') { Say-Info 'Kolom layout_json sudah ada' }
    else {
        [void](Mysql-Scalar 'ALTER TABLE nesta_evoting.card_designs ADD COLUMN layout_json TEXT NULL;')
        Say-Ok 'Kolom layout_json ditambahkan'
    }
    $n = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='card_designs' AND column_name='layout_json';"
    if ($n -ne '1') { throw 'Kolom layout_json belum ada setelah ditambahkan.' }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file baru'
    foreach ($d in @('app/Services','app/Views/cards','public/assets/css','public/assets/js','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
    }
    Write-Full 'app/Services/CardLayoutService.php' $F_CardLayoutService 'BARU: menyimpan, memeriksa, dan membuat CSS susunan bebas kartu'
    Write-Full 'public/assets/css/card-editor.css'  $A_EditorCss         'BARU: gaya editor (garis putus-putus, kotak biru, tombol komponen)'
    Write-Full 'public/assets/js/card-editor.js'    $A_EditorJs          'BARU: geser, ubah ukuran, huruf, tebal, warna'

    # ---------------- 4 ----------------
    Show-Step 4 'Menambal file yang sudah ada (perubahan kecil)'
    Patch-File 'app/Views/cards/edit.php' $P_CssLinkOld $P_CssLinkNew 'Memuat card-editor.css' 'card-editor.css'
    Patch-File 'app/Views/cards/edit.php' $P_PanelOld   $P_PanelNew   'Kotak "Geser bebas" ditambah di atas formulir desain' 'id="ce-panel"'
    Patch-File 'app/Views/cards/edit.php' $P_HiddenOld  $P_HiddenNew  'Kolom tersembunyi layout_json di dalam formulir' 'name="layout_json"'
    Patch-File 'app/Views/cards/edit.php' $P_JsOld      $P_JsNew      'Memuat card-editor.js setelah card.js' 'card-editor.js'
    Patch-File 'app/Views/cards/_card.php' $P_CardOld   $P_CardNew    'Kartu diberi kelas vcard-free bila memakai geser bebas' 'CardLayoutService::isFree'
    Patch-File 'app/Controllers/CardController.php' $P_SaveOld  $P_SaveNew  'save(): menyimpan susunan bebas' 'CardLayoutService::saveFromPost'
    Patch-File 'app/Controllers/CardController.php' $P_CopyOld  $P_CopyNew  'copy(): susunan bebas ikut disalin' 'CardLayoutService::copy'
    Patch-File 'app/Controllers/CardController.php' $P_CssOld   $P_CssNew   'css(): menambah CSS susunan bebas' 'CardLayoutService::css'
    Patch-File 'app/Controllers/CardController.php' $P_CacheOld $P_CacheNew 'css(): tidak disimpan lama di cache browser' 'private, no-cache'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # ---------------- 5 ----------------
    Show-Step 5 'Memeriksa sintaks PHP dan uji layanan'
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

        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase31test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'LAYOUT_y SAFE_y CSS_y COL_y') { Say-Ok 'Uji berhasil: susunan disimpan dengan aman, nilai berbahaya dibersihkan, CSS terbentuk' }
        else { Say-Warn ('Uji layanan belum lolos. Pesan: ' + $r.Output.Trim()) }
    }

    # ---------------- 6 ----------------
    Show-Step 6 'Uji cepat lewat Apache dan ringkasan'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($a in @('/assets/css/card-editor.css','/assets/js/card-editor.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        $c = Get-HttpStatus ($baseUrl + '/elections/1/card')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/elections/1/card terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/elections/1/card memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All).'
        $baseUrl = $candidates[0]
    }

    Write-Host ''
    foreach ($grp in @(@('DITAMBAL','FILE LAMA YANG DITAMBAL (hanya bagian kecil):','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 31 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Cara pakai: Pemilihan > buka salah satu > tombol "Kartu Login"',
        '  > nyalakan saklar "Geser bebas" > geser komponen di pratinjau',
        '  > klik komponen untuk ubah huruf/ukuran/warna > "Simpan Desain".',
        '',
        'Tekan Ctrl+F5 di browser agar CSS dan JS baru terpakai.'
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
