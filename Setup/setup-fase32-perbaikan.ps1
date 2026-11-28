<#
.SYNOPSIS
    NESTA E-VOTING - Fase 32: Navbar dikelompokkan, surat suara per halaman (gaya Pramuka),
    dashboard pemilihan berjalan (banner), tombol isi otomatis, dan pengaturan Berita Acara

.DESCRIPTION
    1. Navbar atas dikelompokkan menjadi menu tarik-turun (Pemilihan / Pengguna / Pengaturan)
       untuk Super Admin, Kepala Sekolah, dan Panitia.
    2. Surat suara dibuat ulang bergaya gambar Pratama: papan judul coklat-emas, foto bingkai emas,
       nomor besar, papan nama. SATU KATEGORI = SATU HALAMAN, tombol Sebelumnya / Berikutnya,
       tombol Kirim Suara hanya di halaman terakhir.
    3. Dashboard Pemilihan (Kepala Sekolah): bagian tengah menjadi banner yang bergerak ke samping
       terus-menerus (judul pemilihan, banner paslon, surat suara). Progres pemilihan di bawah tetap.
       Super Admin mengunggah banner di menu baru "Banner Pemilihan".
       Bila belum ada banner, ditampilkan kartu calon otomatis.
    4. Tombol "Isi Otomatis (Uji Coba)" di surat suara (hanya tampil bila ALLOW_RESET=true di .env).
    5. Menu "Atur Berita Acara" di halaman Laporan: kop surat 3 baris + alamat, logo kiri dan kanan,
       nomor surat, dan daftar penandatangan (jabatan, nama, NIP/NTA opsional).

    TIDAK ADA perubahan struktur database (memakai tabel system_settings).
    File lama yang diubah dicadangkan ke storage\cache\backup-fase32-...
    Aman dijalankan berulang kali. Syarat: Fase 02 sampai 31 sudah dijalankan.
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|[12][0-9]|3[0-2])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase32-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}

# =====================================================================
#  SERVICE: BannerService
# =====================================================================
$F_BannerService = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Services;

/**
 * Banner untuk Dashboard Pemilihan (Kepala Sekolah): banner paslon dan gambar surat suara.
 * Daftar disimpan sebagai JSON di system_settings (kunci board_banners_{id pemilihan}).
 * Berkas gambar disimpan lewat CardAssetService (storage/uploads/cards).
 */
final class BannerService
{
    public const KINDS = ['banner' => 'Banner paslon', 'ballot' => 'Surat suara'];
    public const MAX   = 24;

    private static function key(int $eid): string
    {
        return 'board_banners_' . $eid;
    }

    /** @return array<int,array{file:string,kind:string,caption:string}> */
    public static function list(int $eid): array
    {
        $a = json_decode(SettingService::get(self::key($eid), ''), true);
        if (!is_array($a)) {
            return [];
        }
        $out = [];
        foreach ($a as $r) {
            if (!is_array($r)) {
                continue;
            }
            $f = (string) ($r['file'] ?? '');
            if (!CardAssetService::isValidName($f) || !is_file(CardAssetService::path($f))) {
                continue;
            }
            $k = (string) ($r['kind'] ?? 'banner');
            if (!isset(self::KINDS[$k])) {
                $k = 'banner';
            }
            $out[] = ['file' => $f, 'kind' => $k, 'caption' => mb_substr((string) ($r['caption'] ?? ''), 0, 80)];
        }
        return $out;
    }

    public static function count(int $eid): int
    {
        return count(self::list($eid));
    }

    private static function put(int $eid, array $list): void
    {
        SettingService::set(self::key($eid), (string) json_encode(array_values($list), JSON_UNESCAPED_UNICODE));
    }

    public static function url(string $file): string
    {
        return url('/banner/' . $file);
    }

    public static function add(int $eid, string $file, string $kind, string $caption): void
    {
        $l = self::list($eid);
        $l[] = ['file' => $file, 'kind' => isset(self::KINDS[$kind]) ? $kind : 'banner', 'caption' => mb_substr($caption, 0, 80)];
        self::put($eid, $l);
    }

    public static function remove(int $eid, string $file): bool
    {
        $l = self::list($eid);
        $n = array_values(array_filter($l, static fn($r) => $r['file'] !== $file));
        if (count($n) === count($l)) {
            return false;
        }
        self::put($eid, $n);
        return true;
    }

    public static function move(int $eid, string $file, string $dir): void
    {
        $l = self::list($eid);
        foreach ($l as $i => $r) {
            if ($r['file'] !== $file) {
                continue;
            }
            $j = $dir === 'up' ? $i - 1 : $i + 1;
            if (isset($l[$j])) {
                [$l[$i], $l[$j]] = [$l[$j], $l[$i]];
                self::put($eid, $l);
            }
            return;
        }
    }

    /** Hanya berkas yang sedang terdaftar sebagai banner yang boleh disajikan. */
    public static function isUsed(string $name): bool
    {
        if (!CardAssetService::isValidName($name)) {
            return false;
        }
        $st = db()->prepare("SELECT 1 FROM system_settings WHERE setting_key LIKE 'board_banners%' AND setting_value LIKE :n LIMIT 1");
        $st->execute(['n' => '%' . $name . '%']);
        return (bool) $st->fetchColumn();
    }
}
'@

# =====================================================================
#  SERVICE: MinutesSettings (kop, logo, penandatangan Berita Acara)
# =====================================================================
$F_MinutesSettings = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Services;

/** Pengaturan Berita Acara: kop surat, logo kiri/kanan, nomor, dan daftar penandatangan. */
final class MinutesSettings
{
    public const TEXT = [
        'head1'   => 'minutes_head1',
        'head2'   => 'minutes_head2',
        'head3'   => 'minutes_head3',
        'address' => 'minutes_address',
        'number'  => 'minutes_number',
    ];
    public const LOGO = ['logo_left' => 'minutes_logo_left', 'logo_right' => 'minutes_logo_right'];
    public const MAX_SIGNERS = 6;
    private const DOTS = '................................';

    public static function all(): array
    {
        $o = [];
        foreach (self::TEXT as $k => $key) {
            $o[$k] = SettingService::get($key, '');
        }
        foreach (self::LOGO as $k => $key) {
            $v = SettingService::get($key, '');
            $o[$k] = CardAssetService::isValidName($v) ? $v : '';
        }
        return $o;
    }

    public static function save(array $text, array $logos): void
    {
        foreach (self::TEXT as $k => $key) {
            SettingService::set($key, (string) ($text[$k] ?? ''));
        }
        foreach (self::LOGO as $k => $key) {
            SettingService::set($key, (string) ($logos[$k] ?? ''));
        }
    }

    public static function defaultSigners(): array
    {
        $b = BrandService::all();
        $r = static fn(string $role, string $name = '', string $pre = ''): array => [
            'on' => 1, 'pre' => $pre, 'role' => $role, 'name' => $name, 'idt' => 'NIP', 'idn' => '',
        ];
        return [
            $r('Saksi 1'),
            $r('Saksi 2'),
            $r('Ketua Panitia', (string) $b['committee_chair']),
            $r('Kepala Sekolah', (string) $b['principal_name'], 'Mengetahui,'),
        ];
    }

    public static function cleanSigner(array $s): array
    {
        $t = static fn($v, int $max): string => mb_substr(trim((string) preg_replace('/\s+/u', ' ', (string) $v)), 0, $max);
        return [
            'on'   => !empty($s['on']) ? 1 : 0,
            'pre'  => $t($s['pre'] ?? '', 40),
            'role' => $t($s['role'] ?? '', 60),
            'name' => $t($s['name'] ?? '', 100),
            'idt'  => (($s['idt'] ?? '') === 'NTA') ? 'NTA' : 'NIP',
            'idn'  => $t($s['idn'] ?? '', 40),
        ];
    }

    public static function signers(): array
    {
        $a = json_decode(SettingService::get('minutes_signers', ''), true);
        if (!is_array($a) || !$a) {
            return self::defaultSigners();
        }
        $out = [];
        foreach (array_slice($a, 0, self::MAX_SIGNERS) as $s) {
            if (is_array($s)) {
                $out[] = self::cleanSigner($s);
            }
        }
        return $out ?: self::defaultSigners();
    }

    public static function saveSigners(array $rows): void
    {
        $out = [];
        foreach (array_slice($rows, 0, self::MAX_SIGNERS) as $s) {
            $c = self::cleanSigner($s);
            if ($c['role'] !== '' || $c['name'] !== '') {
                $out[] = $c;
            }
        }
        SettingService::set('minutes_signers', (string) json_encode($out, JSON_UNESCAPED_UNICODE));
    }

    public static function isLogo(string $name): bool
    {
        if (!CardAssetService::isValidName($name)) {
            return false;
        }
        $a = self::all();
        return $name === $a['logo_left'] || $name === $a['logo_right'];
    }

    public static function logoUrl(string $name): ?string
    {
        if ($name === '' || !is_file(CardAssetService::path($name))) {
            return null;
        }
        return url('/minutes-logo/' . $name);
    }

    private static function logoImg(string $name, string $align): string
    {
        if ($name === '' || !CardAssetService::isValidName($name)) {
            return '';
        }
        $p = CardAssetService::path($name);
        if (!is_file($p)) {
            return '';
        }
        $bin = @file_get_contents($p);
        if ($bin === false) {
            return '';
        }
        $mime = str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg';
        return '<img src="data:' . $mime . ';base64,' . base64_encode($bin) . '" style="height:66px;">';
    }

    /** Kop surat: logo kiri, 3 baris teks tengah + alamat, logo kanan, garis ganda, lalu judul. */
    public static function kopHtml(array $e): string
    {
        $m = self::all();
        $b = BrandService::all();
        $h3 = $m['head3'] !== '' ? $m['head3'] : (string) $b['school_name'];
        $left  = self::logoImg($m['logo_left'] !== '' ? $m['logo_left'] : (string) $b['logo_school'], 'left');
        $right = self::logoImg($m['logo_right'] !== '' ? $m['logo_right'] : (string) $b['logo_app'], 'right');

        $c = '';
        if ($m['head1'] !== '') {
            $c .= '<div style="font-size:13px;font-weight:bold;">' . e($m['head1']) . '</div>';
        }
        if ($m['head2'] !== '') {
            $c .= '<div style="font-size:13px;font-weight:bold;">' . e($m['head2']) . '</div>';
        }
        if ($h3 !== '') {
            $c .= '<div style="font-size:17px;font-weight:bold;letter-spacing:.5px;">' . e($h3) . '</div>';
        }
        if ($m['address'] !== '') {
            $c .= '<div style="font-size:10.5px;">' . e($m['address']) . '</div>';
        }

        $h  = '<table style="width:100%;border-collapse:collapse;"><tr>'
            . '<td style="width:14%;text-align:left;vertical-align:middle;">' . $left . '</td>'
            . '<td style="text-align:center;vertical-align:middle;">' . $c . '</td>'
            . '<td style="width:14%;text-align:right;vertical-align:middle;">' . $right . '</td></tr></table>';
        $h .= '<div style="border-top:3px solid #111;border-bottom:1px solid #111;height:1px;margin:6px 0 12px;"></div>';
        $h .= '<div style="text-align:center;margin-bottom:10px;">'
            . '<div style="font-size:14px;font-weight:bold;text-decoration:underline;letter-spacing:1px;">BERITA ACARA PEMILIHAN</div>';
        if ($m['number'] !== '') {
            $h .= '<div style="font-size:11px;">Nomor : ' . e($m['number']) . '</div>';
        }
        $h .= '<div style="font-size:11px;">' . e((string) $e['election_name']) . '</div></div>';
        return $h;
    }

    /** Tempat, tanggal, dan kotak tanda tangan (2 kolom). */
    public static function signHtml(string $city): string
    {
        $on = array_values(array_filter(self::signers(), static fn($s) => (int) $s['on'] === 1));
        $h  = '<div class="place">' . ($city !== '' ? e($city) : self::DOTS) . ', '
            . e(MinutesService::tanggal(date('Y-m-d'), false)) . '</div>';
        if (!$on) {
            return $h;
        }
        $cell = static function (array $s): string {
            $x = '<td>' . ($s['pre'] !== '' ? e($s['pre']) . '<br>' : '<br>') . e($s['role']) . '<br><br><br><br>'
                . ($s['name'] !== '' ? '<b><u>' . e($s['name']) . '</u></b>' : '(' . self::DOTS . ')');
            if ($s['idn'] !== '') {
                $x .= '<br>' . e($s['idt']) . '. ' . e($s['idn']);
            }
            return $x . '</td>';
        };
        $h .= '<table class="sign">';
        foreach (array_chunk($on, 2) as $pair) {
            $h .= '<tr>' . $cell($pair[0]) . (isset($pair[1]) ? $cell($pair[1]) : '<td></td>') . '</tr>';
        }
        return $h . '</table>';
    }
}
'@

# =====================================================================
#  CONTROLLER: Banner
# =====================================================================
$F_BannerController = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\BannerService;
use App\Services\CardAssetService;

/** Banner Dashboard Pemilihan. Mengelola: Super Admin. Menampilkan gambar: semua pengguna panel yang login. */
final class BannerController
{
    public function index(): void
    {
        $rows = [];
        foreach (Election::all() as $r) {
            $r['bn'] = BannerService::count((int) $r['id']);
            $rows[] = $r;
        }
        View::render('banners/index', ['title' => 'Banner Pemilihan', 'rows' => $rows], 'main');
    }

    public function manage(string $id): void
    {
        $e = $this->election($id);
        View::render('banners/manage', [
            'title' => 'Banner Pemilihan',
            'e'     => $e,
            'items' => BannerService::list((int) $e['id']),
        ], 'main');
    }

    public function upload(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/banners/' . $eid;
        $kind = Input::str('kind');
        if (!isset(BannerService::KINDS[$kind])) {
            $kind = 'banner';
        }
        $cap   = mb_substr((string) preg_replace('/\s+/u', ' ', Input::str('caption')), 0, 80);
        $files = self::files('banner');
        if (!$files) {
            flash('error', 'Pilih minimal satu gambar.');
            redirect($back);
        }

        $room = BannerService::MAX - BannerService::count($eid);
        $ok   = 0;
        $errs = [];
        foreach ($files as $f) {
            if ($ok >= $room) {
                $errs[] = 'Batas ' . BannerService::MAX . ' gambar per pemilihan tercapai.';
                break;
            }
            $err   = null;
            $saved = CardAssetService::save($f, 'background', $err);
            if ($err !== null) {
                $errs[] = ($f['name'] !== '' ? $f['name'] : 'Gambar') . ': ' . $err;
                continue;
            }
            if ($saved !== null) {
                BannerService::add($eid, $saved, $kind, $cap);
                $ok++;
            }
        }
        if ($ok > 0) {
            AuditService::log('banner_uploaded', 'election', (string) $eid, $ok . ' banner diunggah untuk ' . $e['election_code']);
            flash('success', $ok . ' gambar ditambahkan.');
        }
        if ($errs) {
            flash('error', implode("\n", $errs));
        }
        redirect($back);
    }

    public function remove(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $file = Input::str('file');
        if (BannerService::remove($eid, $file)) {
            CardAssetService::delete($file);
            AuditService::log('banner_removed', 'election', (string) $eid, 'Banner dihapus dari ' . $e['election_code']);
            flash('success', 'Gambar dihapus.');
        }
        redirect('/banners/' . $eid);
    }

    public function move(string $id): void
    {
        $e   = $this->election($id);
        $dir = Input::str('dir') === 'up' ? 'up' : 'down';
        BannerService::move((int) $e['id'], Input::str('file'), $dir);
        redirect('/banners/' . (int) $e['id']);
    }

    public function media(string $name): void
    {
        if (!BannerService::isUsed($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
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

    /** @return array<int,array{name:string,tmp_name:string,error:int,size:int}> */
    private static function files(string $key): array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error'])) {
            return [];
        }
        $out = [];
        if (is_array($f['error'])) {
            foreach ($f['error'] as $i => $er) {
                if ((int) $er === UPLOAD_ERR_NO_FILE) {
                    continue;
                }
                $out[] = [
                    'name'     => (string) ($f['name'][$i] ?? ''),
                    'tmp_name' => (string) ($f['tmp_name'][$i] ?? ''),
                    'error'    => (int) $er,
                    'size'     => (int) ($f['size'][$i] ?? 0),
                ];
            }
        } elseif ((int) $f['error'] !== UPLOAD_ERR_NO_FILE) {
            $out[] = ['name' => (string) $f['name'], 'tmp_name' => (string) $f['tmp_name'], 'error' => (int) $f['error'], 'size' => (int) $f['size']];
        }
        return $out;
    }
}
'@

# =====================================================================
#  CONTROLLER: MinutesSetting
# =====================================================================
$F_MinutesSettingController = @'
<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\CardAssetService;
use App\Services\MinutesSettings;

/** Pengaturan Berita Acara. Super Admin dan Panitia (diatur di routes/web.php). */
final class MinutesSettingController
{
    public function index(): void
    {
        $signers = MinutesSettings::signers();
        while (count($signers) < MinutesSettings::MAX_SIGNERS) {
            $signers[] = ['on' => 0, 'pre' => '', 'role' => '', 'name' => '', 'idt' => 'NIP', 'idn' => ''];
        }
        View::render('minutes/settings', [
            'title'   => 'Atur Berita Acara',
            'm'       => MinutesSettings::all(),
            'signers' => $signers,
        ], 'main');
    }

    public function save(): void
    {
        $cur = MinutesSettings::all();
        $max = ['head1' => 120, 'head2' => 120, 'head3' => 120, 'address' => 200, 'number' => 60];
        $text = [];
        $errors = [];
        foreach ($max as $k => $len) {
            $v = (string) preg_replace('/\s+/u', ' ', Input::str($k));
            if (mb_strlen($v) > $len) {
                $errors[] = 'Isian "' . $k . '" maksimal ' . $len . ' karakter.';
            }
            $text[$k] = $v;
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/minutes-setting');
        }

        $old = [];
        $new = [];
        $upErr = [];
        $logos = [];
        foreach (['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'] as $k => $label) {
            $file = (string) $cur[$k];
            if ($file !== '' && Input::flag('remove_' . $k)) {
                $old[] = $file;
                $file = '';
            }
            $err = null;
            $saved = CardAssetService::save(CardAssetService::upload($k), 'logo', $err);
            if ($err !== null) {
                $upErr[] = $label . ': ' . $err;
            } elseif ($saved !== null) {
                $new[] = $saved;
                if ($file !== '') {
                    $old[] = $file;
                }
                $file = $saved;
            }
            $logos[$k] = $file;
        }

        $rows = [];
        for ($i = 0; $i < MinutesSettings::MAX_SIGNERS; $i++) {
            $n = (string) $i;
            $rows[] = [
                'on'   => Input::nestedFlag('sg_on', $n) ? 1 : 0,
                'pre'  => Input::nested('sg_pre', $n),
                'role' => Input::nested('sg_role', $n),
                'name' => Input::nested('sg_name', $n),
                'idt'  => Input::nested('sg_idt', $n),
                'idn'  => Input::nested('sg_idn', $n),
            ];
        }

        try {
            MinutesSettings::save($text, $logos);
            MinutesSettings::saveSigners($rows);
        } catch (\Throwable $ex) {
            error_log('[minutes-setting] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/minutes-setting');
        }

        CardAssetService::deleteMany($old);
        AuditService::log('minutes_settings_saved', 'setting', null, 'Mengubah pengaturan Berita Acara');
        flash('success', 'Pengaturan Berita Acara disimpan. Unduh Berita Acara di menu Laporan untuk melihat hasilnya.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/minutes-setting');
    }

    public function logo(string $name): void
    {
        if (!MinutesSettings::isLogo($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=300');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}
'@

# =====================================================================
#  VIEW: surat suara per halaman
# =====================================================================
$V_Ballot = @'
<?php // NESTA-FASE32
$total  = count($categories);
$cls    = (string) ($row['class_name'] ?? '');
$school = trim((string) (\App\Services\BrandService::all()['school_name'] ?? ''));
$test   = class_exists(\App\Services\ResetService::class) && \App\Services\ResetService::allowed();
$dlgs   = [];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-pages.css')) ?>?v=32">

<div id="pg" class="pg" data-total="<?= (int) $total ?>">

  <div class="pg-voter">
    <span>Pemilih: <strong><?= e($row['full_name']) ?></strong><?= $cls !== '' ? ' &middot; ' . e($cls) : '' ?></span>
    <span class="pg-voter-note">Pilih satu calon di setiap kategori</span>
  </div>

  <form id="pg-form" method="post" action="<?= e(url('/vote')) ?>" novalidate>
    <?= csrf_field() ?>

    <?php foreach ($categories as $ci => $c): ?>
      <?php $cid = (int) $c['id']; $cnt = count($c['options']); ?>
      <section class="pg-sheet pg-page" data-page="<?= (int) $ci ?>" data-cat-name="<?= e($c['category_name']) ?>"<?= $ci > 0 ? ' hidden' : '' ?>>
        <header class="pg-plaque">
          <h1 class="pg-plq-title"><?= e($c['category_name']) ?></h1>
          <div class="pg-plq-sub"><?= e($row['election_name']) ?></div>
          <?php if ($school !== ''): ?><div class="pg-plq-sch"><?= e($school) ?></div><?php endif; ?>
          <div class="pg-plq-step"><?= $total > 1 ? 'Kategori ' . ($ci + 1) . ' dari ' . (int) $total . ' &middot; ' : '' ?>pilih satu</div>
        </header>

        <div class="pg-grid pg-n<?= min($cnt, 6) ?>" role="radiogroup" aria-label="<?= e($c['category_name']) ?>">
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
            <div class="pg-item">
              <input class="pg-radio" type="radio" name="choice[<?= $cid ?>]" id="opt<?= $oid ?>" value="<?= $oid ?>"
                     data-label="No. <?= (int) $o['ballot_number'] ?> - <?= e($o['option_name']) ?>">
              <label class="pg-card" for="opt<?= $oid ?>">
                <span class="pg-photos<?= $pair ? ' pair' : '' ?>">
                  <?php foreach ($mem as $m): ?>
                    <span class="pg-ph">
                      <?php if (!empty($m['photo'])): ?>
                        <img src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" loading="lazy" decoding="async">
                      <?php else: ?>
                        <span class="pg-ph-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></span>
                      <?php endif; ?>
                    </span>
                  <?php endforeach; ?>
                  <span class="pg-no"><?= (int) $o['ballot_number'] ?></span>
                  <span class="pg-check" aria-hidden="true">&#10003;</span>
                </span>
                <span class="pg-name">
                  <?php foreach ($mem as $pos => $m): ?>
                    <span class="pg-nm"><?= $pair ? '<small>' . e(\App\Models\Candidate::positionLabel($pos)) . '</small> ' : '' ?><?= e($m['full_name']) ?></span>
                  <?php endforeach; ?>
                </span>
              </label>
              <?php if ($more): ?>
                <button type="button" class="pg-vm" data-dlg="dlg<?= $oid ?>">Visi &amp; Misi</button>
              <?php endif; ?>
            </div>
          <?php endforeach; ?>
        </div>
      </section>
    <?php endforeach; ?>

    <div id="pg-info" class="pg-info" role="status" hidden></div>
    <div id="pg-error" class="pg-error" role="alert" hidden></div>

    <div class="pg-nav">
      <button type="button" id="pg-prev" class="btn pg-btn pg-btn-ghost" hidden>&larr; Sebelumnya</button>
      <div class="pg-nav-mid">
        <span id="pg-count" class="pg-count">Kategori 1 dari <?= (int) $total ?></span>
        <span id="pg-dots" class="pg-dots"></span>
      </div>
      <button type="button" id="pg-next" class="btn pg-btn"<?= $total > 1 ? '' : ' hidden' ?>>Berikutnya &rarr;</button>
      <button type="button" id="pg-send" class="btn pg-btn pg-btn-send"<?= $total > 1 ? ' hidden' : '' ?>>Kirim Suara</button>
    </div>

    <?php if ($test): ?>
      <div class="pg-test">
        <button type="button" id="pg-auto" class="btn btn-sm btn-outline-warning">Isi Otomatis (Uji Coba)</button>
        <span>Hanya tampil saat mode uji coba aktif (ALLOW_RESET=true). Memilih acak satu calon di tiap kategori.</span>
      </div>
    <?php endif; ?>
  </form>
</div>

<?php foreach ($dlgs as $d): ?>
  <?php [$oid, $o, $mem, $catName] = $d; ?>
  <dialog class="pg-dialog" id="dlg<?= (int) $oid ?>">
    <div class="pg-dlg-head">
      <span class="pg-dlg-no"><?= (int) $o['ballot_number'] ?></span>
      <div>
        <div class="pg-dlg-cat"><?= e($catName) ?></div>
        <div class="pg-dlg-name"><?= e($o['option_name']) ?></div>
      </div>
    </div>
    <div class="pg-dlg-body">
      <?php if (!empty($o['vision'])): ?><h4>Visi</h4><div><?= nl2br(e($o['vision'])) ?></div><?php endif; ?>
      <?php if (!empty($o['mission'])): ?><h4>Misi</h4><div><?= nl2br(e($o['mission'])) ?></div><?php endif; ?>
      <?php foreach ($mem as $m): ?>
        <?php if (!empty($m['biography'])): ?><h4>Profil <?= e($m['full_name']) ?></h4><div><?= nl2br(e($m['biography'])) ?></div><?php endif; ?>
      <?php endforeach; ?>
    </div>
    <form method="dialog" class="pg-dlg-foot"><button type="submit" class="btn pg-btn">Tutup</button></form>
  </dialog>
<?php endforeach; ?>

<div class="modal fade" id="confirmModal" tabindex="-1" aria-labelledby="confirmTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable">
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
        <button type="button" id="confirm-send" class="btn pg-btn">Ya, kirim suara</button>
      </div>
    </div>
  </div>
</div>
<script src="<?= e(url('/assets/js/ballot-pages.js')) ?>?v=32"></script>
'@

$A_BallotCss = @'
/* NESTA-FASE32 - surat suara per halaman, gaya Pramuka (coklat, emas, krem). Tanpa style="" di HTML (CSP). */
[hidden] { display: none !important; }
body:has(#pg) .vote-wrap { max-width: 1240px; }

.pg { --cream: #f7efdc; --brown: #4a2512; --brown2: #6b3a1b; --gold: #d4a950; --gold2: #f1dc9b; color: var(--brown); text-shadow: none; }
.pg *, .pg *::before, .pg *::after { text-shadow: none; }

.pg-voter {
  display: flex; flex-wrap: wrap; justify-content: space-between; gap: 4px 14px; margin-bottom: 12px; padding: 9px 16px;
  border-radius: 14px; color: #e8ecf7; background: rgba(7, 11, 25, .85); border: 1px solid rgba(241, 220, 155, .35);
}
.pg-voter strong { color: #fff; }
.pg-voter-note { color: var(--gold2); font-size: .85rem; }

/* Lembar krem berbingkai emas dengan pita coklat atas-bawah */
.pg-sheet {
  position: relative; padding: 40px clamp(12px, 2.4vw, 30px) 42px; overflow: hidden;
  background: linear-gradient(180deg, #fbf5e6, #f1e7cc); border: 3px solid var(--gold); border-radius: 22px;
  box-shadow: 0 0 0 3px var(--brown2), 0 18px 44px rgba(0, 0, 0, .45);
}
.pg-sheet::before, .pg-sheet::after {
  content: ''; position: absolute; left: 0; right: 0; height: 16px;
  background: linear-gradient(90deg, var(--brown), var(--brown2), var(--brown));
}
.pg-sheet::before { top: 0; border-bottom: 3px solid var(--gold); }
.pg-sheet::after  { bottom: 0; border-top: 3px solid var(--gold); }

/* Papan judul coklat berbingkai emas */
.pg-plaque {
  margin: 0 auto 22px; max-width: 920px; padding: 16px 24px 14px; text-align: center; color: #fff;
  background: linear-gradient(180deg, #5a2d14, #3d1c0c); border: 3px solid var(--gold); border-radius: 30px;
  box-shadow: inset 0 0 0 3px #3d1c0c, inset 0 0 0 5px var(--gold), 0 8px 20px rgba(0, 0, 0, .35);
}
.pg-plq-title {
  margin: 0; font-family: Georgia, 'Times New Roman', serif; font-weight: 800; line-height: 1.12; text-transform: uppercase;
  letter-spacing: .02em; font-size: clamp(1.4rem, 4.6vw, 3rem); color: #fffaf0;
}
.pg-plq-sub { margin-top: 6px; font-weight: 800; text-transform: uppercase; color: var(--gold2); font-size: clamp(.8rem, 2vw, 1.25rem); }
.pg-plq-sch { font-weight: 700; text-transform: uppercase; color: #fffaf0; font-size: clamp(.78rem, 1.8vw, 1.1rem); }
.pg-plq-step { margin-top: 6px; font-size: .78rem; letter-spacing: .2em; text-transform: uppercase; color: var(--gold2); opacity: .9; }

/* Deretan calon */
.pg-grid { display: grid; gap: clamp(8px, 1.4vw, 18px); justify-content: center; }
.pg-n1 { grid-template-columns: minmax(0, 340px); }
.pg-n2 { grid-template-columns: repeat(2, minmax(0, 1fr)); max-width: 780px; margin: 0 auto; }
.pg-n3 { grid-template-columns: repeat(3, minmax(0, 1fr)); max-width: 930px; margin: 0 auto; }
.pg-n4 { grid-template-columns: repeat(4, minmax(0, 1fr)); max-width: 1100px; margin: 0 auto; }
.pg-n5 { grid-template-columns: repeat(5, minmax(0, 1fr)); }
.pg-n6 { grid-template-columns: repeat(6, minmax(0, 1fr)); }
@media (max-width: 767.98px) {
  .pg-n3, .pg-n4, .pg-n5, .pg-n6 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}

.pg-item { position: relative; min-width: 0; }
.pg-radio { position: absolute; opacity: 0; width: 1px; height: 1px; }
.pg-card {
  display: flex; flex-direction: column; height: 100%; margin: 0; cursor: pointer; overflow: hidden; color: var(--brown);
  background: #fffaf0; border: 3px solid var(--gold); border-radius: 12px; box-shadow: 0 8px 18px rgba(74, 37, 18, .28);
  transition: transform .18s ease, box-shadow .18s ease, filter .2s ease;
}
.pg-card:hover { transform: translateY(-3px); }
.pg-radio:focus-visible + .pg-card { outline: 4px solid #38bdf8; outline-offset: 2px; }

.pg-photos { position: relative; display: grid; grid-template-columns: 1fr; aspect-ratio: 3 / 4; background: linear-gradient(180deg, #d90f0f 0 55%, #ffffff 55% 100%); }
.pg-photos.pair { grid-template-columns: 1fr 1fr; }
.pg-ph { position: relative; min-width: 0; overflow: hidden; }
.pg-photos.pair .pg-ph + .pg-ph { border-left: 2px solid var(--gold); }
.pg-ph img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: center top; }
.pg-ph-empty { position: absolute; inset: 0; display: grid; place-items: center; font-family: Georgia, serif; font-size: 3.4rem; font-weight: 800; color: #fff; background: linear-gradient(135deg, #7c2d12, #b45309); }
.pg-no {
  position: absolute; top: 6px; left: 0; right: 0; text-align: center; font-weight: 800; line-height: 1; color: #fff;
  font-size: clamp(1.7rem, 4.2vw, 3.2rem); text-shadow: 0 2px 5px rgba(0, 0, 0, .55);
}
.pg-check {
  position: absolute; top: 8px; right: 8px; width: 34px; height: 34px; display: none; place-items: center; border-radius: 50%;
  font-size: 1.1rem; font-weight: 800; color: #fff; background: #16a34a; border: 2px solid #fff; box-shadow: 0 4px 10px rgba(0, 0, 0, .45);
}
.pg-name {
  display: flex; flex-direction: column; gap: 3px; align-items: center; justify-content: center; min-height: 3.4em; padding: 8px 6px;
  text-align: center; font-weight: 800; text-transform: uppercase; line-height: 1.2; color: var(--brown);
  font-size: clamp(.68rem, 1.35vw, 1rem); border-top: 2px solid var(--gold); background: #fffaf0;
}
.pg-nm small { font-size: .7em; letter-spacing: .12em; color: var(--brown2); opacity: .85; }

.pg-radio:checked + .pg-card {
  border-color: #b8860b; transform: translateY(-3px); box-shadow: 0 0 0 4px #f1c232, 0 0 30px rgba(241, 194, 50, .85);
}
.pg-radio:checked + .pg-card .pg-check { display: grid; }
.pg-radio:checked + .pg-card .pg-name { background: #fff1c2; }
.pg-grid:has(.pg-radio:checked) .pg-item:not(:has(.pg-radio:checked)) .pg-card { filter: saturate(.55) brightness(.88); }

.pg-vm {
  display: block; margin: 7px auto 0; padding: 3px 14px; border-radius: 99px; font-size: .74rem; font-weight: 700; cursor: pointer;
  color: var(--brown); background: var(--gold2); border: 1px solid var(--brown2);
}
.pg-vm:hover, .pg-vm:focus-visible { background: var(--gold); outline: none; }

/* Navigasi halaman */
.pg-info, .pg-error { margin: 12px 0 0; padding: 9px 14px; border-radius: 12px; font-weight: 600; font-size: .9rem; }
.pg-info  { color: #fde68a; background: rgba(7, 11, 25, .88); border: 1px solid rgba(250, 204, 21, .5); }
.pg-error { color: #fecaca; background: rgba(60, 10, 10, .9); border: 1px solid rgba(248, 113, 113, .6); }

.pg-nav {
  position: sticky; bottom: 8px; z-index: 6; display: flex; align-items: center; justify-content: space-between; gap: 10px;
  margin-top: 14px; padding: 10px 14px; border-radius: 18px; background: rgba(7, 11, 25, .9);
  border: 1px solid rgba(241, 220, 155, .4); box-shadow: 0 12px 30px rgba(0, 0, 0, .5);
}
.pg-nav-mid { flex: 1 1 auto; display: flex; flex-direction: column; align-items: center; gap: 6px; min-width: 0; }
.pg-count { font-size: .85rem; font-weight: 700; color: #e8ecf7; }
.pg-dots { display: flex; flex-wrap: wrap; justify-content: center; gap: 7px; }
.pg-dot { width: 12px; height: 12px; padding: 0; border: 0; border-radius: 50%; background: #64748b; cursor: pointer; transition: transform .15s ease, background-color .15s ease; }
.pg-dot.done { background: #34d399; }
.pg-dot.active { background: var(--gold); transform: scale(1.5); }

.pg-btn {
  min-width: 140px; font-weight: 800; letter-spacing: .03em; color: #3a1d0e; border: 0; border-radius: 12px;
  background: linear-gradient(135deg, var(--gold2), var(--gold));
}
.pg-btn:hover, .pg-btn:focus-visible { color: #3a1d0e; filter: brightness(1.08); }
.pg-btn-ghost { background: transparent; color: #f1dc9b; border: 1px solid rgba(241, 220, 155, .6); }
.pg-btn-ghost:hover, .pg-btn-ghost:focus-visible { color: #fff; background: rgba(241, 220, 155, .15); }
.pg-btn-send { min-width: 180px; animation: pgglow 1.8s ease-in-out infinite; }
@keyframes pgglow { 0%, 100% { box-shadow: 0 0 0 0 rgba(241, 220, 155, .6); } 50% { box-shadow: 0 0 0 9px rgba(241, 220, 155, 0); } }

.pg-test { display: flex; flex-wrap: wrap; align-items: center; gap: 8px 12px; margin-top: 12px; font-size: .78rem; color: #e8ecf7; }

/* Jendela visi dan misi */
.pg-dialog { width: min(92vw, 620px); max-height: 86vh; padding: 0; border: 3px solid var(--gold); border-radius: 22px; background: #fffaf0; color: var(--brown); }
.pg-dialog::backdrop { background: rgba(0, 0, 0, .72); }
.pg-dlg-head { display: flex; align-items: center; gap: 14px; padding: 16px 20px; color: #fff; background: linear-gradient(180deg, #5a2d14, #3d1c0c); }
.pg-dlg-no { flex: 0 0 auto; width: 44px; height: 44px; display: grid; place-items: center; border-radius: 12px; font-size: 1.4rem; font-weight: 800; color: #3a1d0e; background: var(--gold2); }
.pg-dlg-cat { font-size: .72rem; letter-spacing: .2em; text-transform: uppercase; color: var(--gold2); }
.pg-dlg-name { font-family: Georgia, serif; font-size: 1.25rem; font-weight: 800; }
.pg-dlg-body { max-height: 50vh; overflow: auto; padding: 14px 20px; line-height: 1.6; }
.pg-dlg-body h4 { margin: 14px 0 4px; font-size: .72rem; letter-spacing: .18em; text-transform: uppercase; color: var(--brown2); }
.pg-dlg-foot { margin: 0; padding: 10px 20px 18px; text-align: right; }

@media (max-width: 575.98px) {
  .pg-sheet { padding: 36px 10px 38px; border-radius: 18px; }
  .pg-plaque { padding: 12px 14px 10px; border-radius: 22px; }
  .pg-btn { min-width: 0; padding-left: 14px; padding-right: 14px; }
  .pg-btn-send { min-width: 0; }
  .pg-voter-note { display: none; }
}
@media (prefers-reduced-motion: reduce) { .pg-card, .pg-dot { transition: none; } .pg-btn-send { animation: none; } .pg-card:hover { transform: none; } }
'@

$A_BallotJs = @'
// NESTA-FASE32 - surat suara per halaman: Sebelumnya / Berikutnya / Kirim, isi otomatis (uji coba)
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('pg-form');
  if (!form) { return; }
  function byId(id) { return document.getElementById(id); }

  var pages = Array.prototype.slice.call(form.querySelectorAll('.pg-page'));
  var N = pages.length, cur = 0;
  var prev = byId('pg-prev'), next = byId('pg-next'), send = byId('pg-send');
  var count = byId('pg-count'), dotsBox = byId('pg-dots');
  var err = byId('pg-error'), info = byId('pg-info'), auto = byId('pg-auto');
  var list = byId('confirm-list'), confirmSend = byId('confirm-send'), modalEl = byId('confirmModal');
  var modal = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;

  function chosen(i) { return pages[i].querySelector('input[type="radio"]:checked'); }
  function showErr(t) { err.textContent = t; err.hidden = false; info.hidden = true; }
  function clearMsg() { err.hidden = true; }

  var dots = pages.map(function (p, i) {
    var b = document.createElement('button');
    b.type = 'button';
    b.className = 'pg-dot';
    b.setAttribute('aria-label', 'Kategori ' + (i + 1));
    b.addEventListener('click', function () { show(i, true); });
    dotsBox.appendChild(b);
    return b;
  });
  if (N < 2) { dotsBox.hidden = true; }

  function refresh() {
    dots.forEach(function (d, i) {
      d.classList.toggle('active', i === cur);
      d.classList.toggle('done', !!chosen(i));
    });
    if (count) { count.textContent = N > 1 ? 'Kategori ' + (cur + 1) + ' dari ' + N : 'Surat suara'; }
  }

  function show(i, scroll) {
    cur = Math.max(0, Math.min(N - 1, i));
    pages.forEach(function (p, k) { p.hidden = (k !== cur); });
    prev.hidden = (N < 2 || cur === 0);
    next.hidden = (cur >= N - 1);
    send.hidden = (cur < N - 1);
    clearMsg();
    refresh();
    if (scroll) { window.scrollTo({ top: 0, behavior: 'smooth' }); }
  }

  prev.addEventListener('click', function () { show(cur - 1, true); });
  next.addEventListener('click', function () {
    if (!chosen(cur)) { showErr('Pilih satu calon terlebih dahulu sebelum lanjut.'); return; }
    show(cur + 1, true);
  });

  form.addEventListener('change', function () { clearMsg(); refresh(); });
  form.addEventListener('submit', function (ev) { ev.preventDefault(); });   // Enter tidak mengirim formulir

  // Jendela visi dan misi
  form.querySelectorAll('[data-dlg]').forEach(function (b) {
    var dlg = byId(b.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { b.hidden = true; return; }
    b.addEventListener('click', function () { dlg.showModal(); });
    dlg.addEventListener('click', function (ev) { if (ev.target === dlg) { dlg.close(); } });
  });

  // Kirim suara (di halaman terakhir)
  send.addEventListener('click', function () {
    var missing = -1;
    list.textContent = '';
    pages.forEach(function (p, i) {
      var pick = chosen(i);
      if (!pick) { if (missing < 0) { missing = i; } return; }
      var li = document.createElement('li');
      li.className = 'mb-2';
      var s = document.createElement('div');
      s.className = 'small text-secondary';
      s.textContent = p.getAttribute('data-cat-name') || 'Kategori';
      var b = document.createElement('div');
      b.className = 'fw-semibold';
      b.textContent = pick.getAttribute('data-label') || '';
      li.appendChild(s);
      li.appendChild(b);
      list.appendChild(li);
    });
    if (missing >= 0) {
      show(missing, true);
      showErr('Anda belum memilih di kategori: ' + (pages[missing].getAttribute('data-cat-name') || '') + '.');
      return;
    }
    clearMsg();
    if (modal) { modal.show(); }
    else if (window.confirm('Kirim suara? Suara tidak dapat diubah.')) { form.submit(); }
  });

  confirmSend.addEventListener('click', function () {
    confirmSend.disabled = true;
    send.disabled = true;
    confirmSend.textContent = 'Mengirim...';
    form.submit();
  });

  // Isi otomatis untuk uji coba (tombol hanya dibuat server saat ALLOW_RESET=true)
  if (auto) {
    auto.addEventListener('click', function () {
      pages.forEach(function (p) {
        var rs = p.querySelectorAll('input[type="radio"]');
        if (rs.length) { rs[Math.floor(Math.random() * rs.length)].checked = true; }
      });
      show(N - 1, true);
      info.textContent = 'Terisi otomatis (uji coba). Periksa pilihan, lalu klik Kirim Suara.';
      info.hidden = false;
    });
  }

  show(0, false);
});
'@

# =====================================================================
#  VIEW + CSS + JS: banner berjalan di Dashboard Pemilihan
# =====================================================================
$V_Marquee = @'
<?php // NESTA-FASE32
$eid   = (int) $e['id'];
$items = \App\Services\BannerService::list($eid);
$fmtD  = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/board-marquee.css')) ?>?v=32">
<main class="bd-marquee" id="mq" aria-label="Banner pemilihan">
  <div class="mq-track" id="mq-track">
    <?php for ($rep = 0; $rep < 2; $rep++): ?>
      <div class="mq-set"<?= $rep === 1 ? ' aria-hidden="true"' : '' ?>>

        <div class="mq-slide mq-title">
          <div class="mq-plaque">
            <div class="mq-kick">PEMILIHAN</div>
            <h2><?= e($e['election_name']) ?></h2>
            <div class="mq-dates"><?= e($fmtD((string) $e['start_at'])) ?> s/d <?= e($fmtD((string) $e['end_at'])) ?></div>
          </div>
        </div>

        <?php foreach ($items as $it): ?>
          <figure class="mq-slide mq-img">
            <img src="<?= e(\App\Services\BannerService::url($it['file'])) ?>" alt="<?= e($it['caption'] !== '' ? $it['caption'] : \App\Services\BannerService::KINDS[$it['kind']]) ?>" decoding="async">
            <?php if ($it['caption'] !== ''): ?><figcaption><?= e($it['caption']) ?></figcaption><?php endif; ?>
          </figure>
        <?php endforeach; ?>

        <?php if (!$items): ?>
          <?php foreach ($cats as $c): ?>
            <?php if (!$c['options']) { continue; } ?>
            <section class="mq-slide mq-cat">
              <div class="mq-plaque mq-plaque-s"><div class="mq-kick">CALON</div><h3><?= e($c['category_name']) ?></h3></div>
              <div class="mq-cards">
                <?php foreach ($c['options'] as $o): ?>
                  <div class="mq-card">
                    <span class="mq-ph">
                      <?php
                      $any = false;
                      foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
                          $m = $o['members'][$pos] ?? null;
                          if ($m && !empty($m['photo'])) { $any = true; echo '<img src="' . e(url('/media/' . $m['photo'])) . '" alt="">'; }
                      }
                      if (!$any) { echo '<span class="mq-init">' . e(mb_strtoupper(mb_substr((string) $o['option_name'], 0, 1))) . '</span>'; }
                      ?>
                      <span class="mq-no"><?= (int) $o['ballot_number'] ?></span>
                    </span>
                    <span class="mq-nm"><?= e($o['option_name']) ?></span>
                  </div>
                <?php endforeach; ?>
              </div>
            </section>
          <?php endforeach; ?>
        <?php endif; ?>

      </div>
    <?php endfor; ?>
  </div>
</main>
<script src="<?= e(url('/assets/js/board-marquee.js')) ?>?v=32"></script>
'@

$A_MarqueeCss = @'
/* NESTA-FASE32 - banner bergerak ke samping terus-menerus di Dashboard Pemilihan. Tanpa style="" di HTML (CSP). */
.bd-marquee {
  position: relative; flex: 1 1 0; min-height: 0; min-width: 0; overflow: hidden; border-radius: 22px;
  background: rgba(7, 11, 25, .55); border: 1px solid rgba(255, 255, 255, .12);
  -webkit-mask-image: linear-gradient(90deg, transparent 0, #000 4%, #000 96%, transparent 100%);
  mask-image: linear-gradient(90deg, transparent 0, #000 4%, #000 96%, transparent 100%);
}
.mq-track { display: flex; height: 100%; width: max-content; padding: 14px 0; box-sizing: border-box; animation: mqmove 90s linear infinite; will-change: transform; }
.bd-marquee:hover .mq-track { animation-play-state: paused; }
.mq-set { display: flex; flex: 0 0 auto; height: 100%; gap: 26px; padding-right: 26px; }
.mq-slide { flex: 0 0 auto; height: 100%; margin: 0; display: flex; align-items: center; justify-content: center; position: relative; }
@keyframes mqmove { from { transform: translateX(0); } to { transform: translateX(-50%); } }

.mq-img img { display: block; height: 100%; width: auto; max-width: none; border-radius: 18px; box-shadow: 0 14px 34px rgba(0, 0, 0, .5); border: 2px solid rgba(241, 220, 155, .55); }
.mq-img figcaption {
  position: absolute; left: 14px; bottom: 14px; padding: 4px 14px; border-radius: 99px; font-size: .8rem; font-weight: 700;
  color: #fff; background: rgba(7, 11, 25, .8); border: 1px solid rgba(241, 220, 155, .5);
}

/* Papan judul */
.mq-plaque {
  max-width: min(70vw, 760px); padding: 22px 38px; text-align: center; color: #fff;
  background: linear-gradient(180deg, #5a2d14, #3d1c0c); border: 3px solid #d4a950; border-radius: 34px;
  box-shadow: inset 0 0 0 3px #3d1c0c, inset 0 0 0 5px #d4a950, 0 14px 34px rgba(0, 0, 0, .5);
}
.mq-kick { font-size: .8rem; letter-spacing: .5em; color: #f1dc9b; }
.mq-plaque h2, .mq-plaque h3 {
  margin: 8px 0 6px; font-family: Georgia, 'Times New Roman', serif; font-weight: 800; line-height: 1.12; text-transform: uppercase; color: #fffaf0;
}
.mq-plaque h2 { font-size: clamp(1.5rem, 4.2vh, 3rem); }
.mq-plaque h3 { font-size: clamp(1.2rem, 3.4vh, 2.2rem); }
.mq-dates { font-size: clamp(.8rem, 1.8vh, 1.05rem); color: #f1dc9b; }
.mq-plaque-s { padding: 12px 26px; margin-right: 18px; }

/* Cadangan: kartu calon otomatis bila belum ada banner */
.mq-cat { gap: 4px; padding: 0 10px; }
.mq-cards { display: flex; align-items: stretch; gap: 14px; height: 78%; }
.mq-card { display: flex; flex-direction: column; width: clamp(130px, 17vh, 200px); overflow: hidden; border-radius: 12px; border: 3px solid #d4a950; background: #fffaf0; }
.mq-ph { position: relative; flex: 1 1 0; min-height: 0; display: flex; background: linear-gradient(180deg, #d90f0f 0 55%, #fff 55% 100%); }
.mq-ph img { flex: 1 1 0; min-width: 0; height: 100%; object-fit: cover; object-position: center top; }
.mq-init { flex: 1; display: grid; place-items: center; font-family: Georgia, serif; font-size: 2.6rem; font-weight: 800; color: #fff; background: linear-gradient(135deg, #7c2d12, #b45309); }
.mq-no { position: absolute; top: 4px; left: 0; right: 0; text-align: center; font-size: clamp(1.4rem, 3.4vh, 2.4rem); font-weight: 800; color: #fff; text-shadow: 0 2px 5px rgba(0, 0, 0, .55); }
.mq-nm { padding: 6px 4px; text-align: center; font-weight: 800; text-transform: uppercase; font-size: clamp(.62rem, 1.5vh, .85rem); line-height: 1.2; color: #4a2512; border-top: 2px solid #d4a950; }

@media (prefers-reduced-motion: reduce) {
  .mq-track { animation: none; }
  .bd-marquee { overflow-x: auto; -webkit-mask-image: none; mask-image: none; }
}
'@

$A_MarqueeJs = @'
// NESTA-FASE32 - mengatur kecepatan banner berjalan dan mengisi lebar layar bila isinya sedikit.
document.addEventListener('DOMContentLoaded', function () {
  var box = document.getElementById('mq');
  var track = document.getElementById('mq-track');
  if (!box || !track) { return; }
  var sets = track.querySelectorAll('.mq-set');
  if (sets.length < 2) { return; }
  var baseA = Array.prototype.slice.call(sets[0].children);
  var baseB = Array.prototype.slice.call(sets[1].children);
  var SPEED = 60;   // piksel per detik. Makin besar makin cepat.
  var built = false;

  function tune() {
    if (!built) {
      var w = sets[0].getBoundingClientRect().width;
      var bw = box.getBoundingClientRect().width;
      if (w > 0 && w < bw) {
        var copies = Math.ceil(bw / w) - 1;
        for (var i = 0; i < copies; i++) {
          baseA.forEach(function (n) { sets[0].appendChild(n.cloneNode(true)); });
          baseB.forEach(function (n) { sets[1].appendChild(n.cloneNode(true)); });
        }
      }
      built = true;
    }
    var width = sets[0].getBoundingClientRect().width;
    if (width > 0) { track.style.animationDuration = Math.max(20, width / SPEED) + 's'; }
  }

  var imgs = track.querySelectorAll('img');
  var pending = imgs.length;
  function done() { pending--; if (pending <= 0) { tune(); } }
  imgs.forEach(function (im) {
    if (im.complete) { done(); } else { im.addEventListener('load', done); im.addEventListener('error', done); }
  });
  if (!imgs.length) { tune(); }
  window.addEventListener('load', tune);
});
'@

# =====================================================================
#  VIEW: banner admin
# =====================================================================
$V_BannersIndex = @'
<?php // NESTA-FASE32 ?>
<div class="mb-3">
  <h2 class="h3 mb-1">Banner Pemilihan</h2>
  <p class="text-secondary mb-0">
    Unggah banner paslon dan gambar surat suara untuk tampilan bergerak di Dashboard Pemilihan (Kepala Sekolah).
    Pilih pemilihan untuk mengelola banner-nya.
  </p>
</div>
<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Jumlah gambar</th><th></th></tr></thead>
      <tbody>
      <?php if (!$rows): ?><tr><td colspan="4" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr><?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['bn'] ?></td>
          <td class="text-end"><a class="btn btn-sm btn-nesta" href="<?= e(url('/banners/' . (int) $r['id'])) ?>">Kelola Banner</a></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_BannersManage = @'
<?php // NESTA-FASE32
$id = (int) $e['id'];
$kinds = \App\Services\BannerService::KINDS;
?>
<div class="mb-3"><a class="small" href="<?= e(url('/banners')) ?>">&larr; Kembali ke daftar pemilihan</a></div>
<h2 class="h3 mb-1">Banner: <?= e($e['election_name']) ?></h2>
<p class="text-secondary">
  Gambar tampil bergerak ke samping di Dashboard Pemilihan, berurutan seperti daftar di bawah (setelah papan judul pemilihan).
  Ukuran ideal banner lebar sekitar 1600 x 800 piksel. JPG, PNG, atau WEBP, maksimal 3 MB per gambar.
  Jika belum ada gambar, dashboard menampilkan kartu calon otomatis.
</p>

<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Tambah gambar</h3>
  <form method="post" action="<?= e(url('/banners/' . $id)) ?>" enctype="multipart/form-data" novalidate>
    <?= csrf_field() ?>
    <div class="row g-3 align-items-end">
      <div class="col-md-3">
        <label for="kind" class="form-label">Jenis</label>
        <select class="form-select" id="kind" name="kind">
          <?php foreach ($kinds as $k => $l): ?><option value="<?= e($k) ?>"><?= e($l) ?></option><?php endforeach; ?>
        </select>
      </div>
      <div class="col-md-4">
        <label for="caption" class="form-label">Keterangan <span class="text-secondary">(boleh kosong)</span></label>
        <input type="text" class="form-control" id="caption" name="caption" maxlength="80" placeholder="Contoh: Calon Pratama Putri">
      </div>
      <div class="col-md-5">
        <label for="banner" class="form-label">Pilih gambar (boleh banyak sekaligus)</label>
        <input type="file" class="form-control" id="banner" name="banner[]" multiple accept="image/jpeg,image/png,image/webp">
      </div>
    </div>
    <div class="form-text mt-2">Jika muncul "Sesi formulir berakhir", unggah 2 sampai 3 gambar saja per kali (batas total unggah PHP).</div>
    <button type="submit" class="btn btn-nesta mt-3" data-loading-text="Mengunggah...">Unggah</button>
  </form>
</div>

<div class="glass p-3">
  <h3 class="h5 mb-3">Daftar gambar (<?= count($items) ?>)</h3>
  <?php if (!$items): ?><p class="text-secondary mb-0">Belum ada gambar.</p><?php endif; ?>
  <div class="bn-grid">
    <?php foreach ($items as $i => $it): ?>
      <div class="bn-item">
        <img class="bn-thumb" src="<?= e(\App\Services\BannerService::url($it['file'])) ?>" alt="">
        <div class="bn-meta">
          <span class="badge <?= $it['kind'] === 'ballot' ? 'text-bg-info' : 'text-bg-warning' ?>"><?= e($kinds[$it['kind']]) ?></span>
          <span class="small text-secondary">#<?= $i + 1 ?></span>
        </div>
        <?php if ($it['caption'] !== ''): ?><div class="small"><?= e($it['caption']) ?></div><?php endif; ?>
        <div class="bn-btns">
          <form method="post" action="<?= e(url('/banners/' . $id . '/move')) ?>" class="d-inline">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>"><input type="hidden" name="dir" value="up">
            <button type="submit" class="btn btn-sm btn-outline-light" title="Geser maju"<?= $i === 0 ? ' disabled' : '' ?>>&larr;</button>
          </form>
          <form method="post" action="<?= e(url('/banners/' . $id . '/move')) ?>" class="d-inline">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>"><input type="hidden" name="dir" value="down">
            <button type="submit" class="btn btn-sm btn-outline-light" title="Geser mundur"<?= $i === count($items) - 1 ? ' disabled' : '' ?>>&rarr;</button>
          </form>
          <form method="post" action="<?= e(url('/banners/' . $id . '/remove')) ?>" class="d-inline" data-confirm="Hapus gambar ini?">
            <?= csrf_field() ?><input type="hidden" name="file" value="<?= e($it['file']) ?>">
            <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
          </form>
        </div>
      </div>
    <?php endforeach; ?>
  </div>
</div>
'@

# =====================================================================
#  VIEW: pengaturan berita acara
# =====================================================================
$V_MinutesSettings = @'
<?php // NESTA-FASE32
$logos = ['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'];
?>
<div class="row justify-content-center">
  <div class="col-lg-10">
    <div class="mb-3"><a class="small" href="<?= e(url('/reports')) ?>">&larr; Kembali ke Laporan</a></div>
    <h2 class="h3 mb-1">Atur Berita Acara</h2>
    <p class="text-secondary">Kop surat, logo kiri dan kanan, nomor surat, dan penandatangan. Berlaku untuk PDF Berita Acara semua pemilihan.</p>

    <form method="post" action="<?= e(url('/minutes-setting')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Kop surat</h3>
        <p class="small text-secondary">Contoh: baris 1 "PEMERINTAH DAERAH KABUPATEN SUMEDANG", baris 2 "DINAS PENDIDIKAN", baris 3 nama sekolah. Baris yang dikosongkan tidak dicetak (baris 3 kosong memakai nama sekolah dari menu Tampilan).</p>
        <div class="mb-3"><label class="form-label" for="head1">Baris 1</label>
          <input type="text" class="form-control" id="head1" name="head1" maxlength="120" value="<?= e($m['head1']) ?>"></div>
        <div class="mb-3"><label class="form-label" for="head2">Baris 2</label>
          <input type="text" class="form-control" id="head2" name="head2" maxlength="120" value="<?= e($m['head2']) ?>"></div>
        <div class="mb-3"><label class="form-label" for="head3">Baris 3 (nama sekolah, huruf paling besar)</label>
          <input type="text" class="form-control" id="head3" name="head3" maxlength="120" value="<?= e($m['head3']) ?>"></div>
        <div class="mb-3"><label class="form-label" for="address">Alamat</label>
          <input type="text" class="form-control" id="address" name="address" maxlength="200" value="<?= e($m['address']) ?>" placeholder="Alamat : Jalan ... Kode Pos ..."></div>
        <div><label class="form-label" for="number">Nomor surat <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control w-input-md" id="number" name="number" maxlength="60" value="<?= e($m['number']) ?>" placeholder="422/...../SMP.045/2026"></div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Logo kop</h3>
        <p class="small text-secondary">JPG, PNG, atau WEBP maksimal 3 MB. Disarankan PNG berlatar transparan. Bila dikosongkan, logo dari menu Tampilan dipakai.</p>
        <div class="row g-3">
          <?php foreach ($logos as $k => $label): ?>
            <?php $u = \App\Services\MinutesSettings::logoUrl((string) $m[$k]); ?>
            <div class="col-md-6">
              <label class="form-label" for="<?= e($k) ?>"><?= e($label) ?></label>
              <?php if ($u !== null): ?>
                <div><div class="logo-preview"><img src="<?= e($u) ?>" alt="<?= e($label) ?>"></div></div>
                <div class="form-check mb-2">
                  <input class="form-check-input" type="checkbox" id="remove_<?= e($k) ?>" name="remove_<?= e($k) ?>" value="1">
                  <label class="form-check-label" for="remove_<?= e($k) ?>">Hapus logo ini</label>
                </div>
              <?php endif; ?>
              <input type="file" class="form-control" id="<?= e($k) ?>" name="<?= e($k) ?>" accept="image/jpeg,image/png,image/webp">
            </div>
          <?php endforeach; ?>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Penandatangan</h3>
        <p class="small text-secondary">Centang yang ikut dicetak. Dua penandatangan per baris. Nama kosong dicetak sebagai titik-titik untuk diisi tangan. NIP/NTA boleh kosong.</p>
        <?php foreach ($signers as $i => $s): ?>
          <div class="sg-row">
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="sg_on_<?= $i ?>" name="sg_on[<?= $i ?>]" value="1"<?= (int) $s['on'] === 1 ? ' checked' : '' ?>>
              <label class="form-check-label fw-semibold" for="sg_on_<?= $i ?>">Penandatangan <?= $i + 1 ?></label>
            </div>
            <div class="row g-2">
              <div class="col-md-3"><input type="text" class="form-control form-control-sm" name="sg_pre[<?= $i ?>]" maxlength="40" value="<?= e($s['pre']) ?>" placeholder="Teks di atas (mis. Mengetahui,)" aria-label="Teks di atas jabatan"></div>
              <div class="col-md-3"><input type="text" class="form-control form-control-sm" name="sg_role[<?= $i ?>]" maxlength="60" value="<?= e($s['role']) ?>" placeholder="Jabatan" aria-label="Jabatan"></div>
              <div class="col-md-3"><input type="text" class="form-control form-control-sm" name="sg_name[<?= $i ?>]" maxlength="100" value="<?= e($s['name']) ?>" placeholder="Nama" aria-label="Nama"></div>
              <div class="col-md-3">
                <div class="input-group input-group-sm">
                  <select class="form-select" name="sg_idt[<?= $i ?>]" aria-label="Jenis nomor">
                    <option value="NIP"<?= $s['idt'] === 'NIP' ? ' selected' : '' ?>>NIP</option>
                    <option value="NTA"<?= $s['idt'] === 'NTA' ? ' selected' : '' ?>>NTA</option>
                  </select>
                  <input type="text" class="form-control" name="sg_idn[<?= $i ?>]" maxlength="40" value="<?= e($s['idn']) ?>" placeholder="Nomor (opsional)" aria-label="Nomor NIP atau NTA">
                </div>
              </div>
            </div>
          </div>
        <?php endforeach; ?>
      </div>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Pengaturan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/reports')) ?>">Batal</a>
      </div>
    </form>
  </div>
</div>
'@

# =====================================================================
#  CSS: navbar kelompok + halaman admin fase 32
# =====================================================================
$A_Fase32Css = @'
/* NESTA-FASE32 - menu atas berkelompok, banner admin, pengaturan berita acara. Tanpa style="" di HTML (CSP). */
.navbar-nesta .nav-grp-toggle { width: auto !important; padding: 0 12px !important; gap: 7px; display: inline-flex; align-items: center; white-space: nowrap; }
.navbar-nesta .nav-grp-toggle::after { display: none !important; }
.nav-grp-toggle .nav-label { font-weight: 700; font-size: .9rem; }
.nav-grp-toggle .nav-caret { display: inline-flex; opacity: .85; transition: transform .15s ease; }
.nav-grp-toggle.show .nav-caret { transform: rotate(90deg); }

.nav-grp-menu {
  min-width: 240px; padding: 6px; border-radius: 14px; background: rgba(7, 11, 25, .97);
  border: 1px solid rgba(255, 255, 255, .16); box-shadow: 0 16px 36px rgba(0, 0, 0, .5);
}
.nav-grp-menu .dropdown-item {
  display: flex; align-items: center; gap: 10px; padding: 9px 12px; border-radius: 9px; font-weight: 600; color: #e2e8f0;
}
.nav-grp-menu .dropdown-item:hover, .nav-grp-menu .dropdown-item:focus { background: rgba(255, 255, 255, .12); color: #fff; }
.nav-grp-menu .dropdown-item.active { background: linear-gradient(135deg, #2563eb, #7c3aed); color: #fff; }
@media (max-width: 1199.98px) {
  .nav-grp-menu { position: static !important; transform: none !important; min-width: 0; margin: 2px 0 6px 14px; background: transparent; border: 0; box-shadow: none; }
  .navbar-nesta .nav-grp-toggle { width: 100% !important; }
}

.bn-grid { display: grid; gap: 14px; grid-template-columns: repeat(auto-fill, minmax(230px, 1fr)); }
.bn-item { display: flex; flex-direction: column; gap: 8px; padding: 10px; border-radius: 14px; background: rgba(255, 255, 255, .06); border: 1px solid rgba(255, 255, 255, .16); }
.bn-thumb { display: block; width: 100%; aspect-ratio: 16 / 9; object-fit: contain; border-radius: 10px; background: rgba(0, 0, 0, .35); }
.bn-meta { display: flex; justify-content: space-between; align-items: center; }
.bn-btns { display: flex; flex-wrap: wrap; gap: 6px; margin-top: auto; }

.sg-row { padding: 12px 0; border-top: 1px solid rgba(255, 255, 255, .1); }
.sg-row:first-of-type { border-top: 0; }
'@

# =====================================================================
#  TAMBALAN: navbar (layouts/main.php)
# =====================================================================
$P_NavUlRegex = '(?s)<ul class="navbar-nav me-auto mb-2 mb-xl-0">.*?</ul>'
$P_NavUlNew = @'
<ul class="navbar-nav me-auto mb-2 mb-xl-0">
        <?php
        // NESTA-FASE32: menu dikelompokkan. Kelompok yang hanya punya 1 item tampil sebagai ikon biasa.
        $nGroups = [
            'Pemilihan'  => ['/elections', '/voters', '/pending', '/board', '/ceremony', '/reports', '/reset'],
            'Pengguna'   => ['/users', '/login-reset', '/audit', '/pin', '/password/change'],
            'Pengaturan' => ['/appearance', '/backgrounds', '/ekskul-tema', '/banners', '/system', '/backup'],
        ];
        $nIcons = ['Pemilihan' => 'check', 'Pengguna' => 'users', 'Pengaturan' => 'server'];
        $nOwner = [];
        foreach ($nGroups as $gName => $gUrls) { foreach ($gUrls as $gUrl) { $nOwner[$gUrl] = $gName; } }
        $nBuckets = [];
        foreach ($navItems as $n) {
            if (!in_array($role, $n[3], true)) { continue; }
            $act = ($path === $n[0]) || ($n[0] !== '/dashboard' && str_starts_with($path, $n[0] . '/'));
            $g   = $nOwner[$n[0]] ?? '';
            $key = $g !== '' ? 'g:' . $g : 'i:' . $n[0];
            $nBuckets[$key]['g'] = $g;
            $nBuckets[$key]['items'][] = ['u' => $n[0], 'l' => $n[1], 'i' => $n[2], 'a' => $act];
        }
        ?>
        <?php foreach ($nBuckets as $bk): ?>
          <?php if ($bk['g'] === '' || count($bk['items']) === 1): ?>
            <?php $it = $bk['items'][0]; ?>
            <li class="nav-item">
              <a class="nav-link nav-ico<?= $it['a'] ? ' active' : '' ?>"<?= $it['a'] ? ' aria-current="page"' : '' ?>
                 href="<?= e(url($it['u'])) ?>" data-tip="<?= e($it['l']) ?>" aria-label="<?= e($it['l']) ?>">
                <?= $I($it['i'], 22) ?><span class="nav-label d-xl-none"><?= e($it['l']) ?></span>
              </a>
            </li>
          <?php else: ?>
            <?php $gAct = false; foreach ($bk['items'] as $it) { if ($it['a']) { $gAct = true; } } ?>
            <li class="nav-item dropdown">
              <button type="button" class="nav-link nav-ico nav-grp-toggle<?= $gAct ? ' active' : '' ?>" data-bs-toggle="dropdown" aria-expanded="false">
                <?= $I($nIcons[$bk['g']] ?? 'grid', 20) ?><span class="nav-label"><?= e($bk['g']) ?></span><span class="nav-caret"><?= $I('chevron', 14) ?></span>
              </button>
              <ul class="dropdown-menu nav-grp-menu">
                <?php foreach ($bk['items'] as $it): ?>
                  <li>
                    <a class="dropdown-item<?= $it['a'] ? ' active' : '' ?>" href="<?= e(url($it['u'])) ?>">
                      <?= $I($it['i'], 18) ?><span><?= e($it['l']) ?></span>
                    </a>
                  </li>
                <?php endforeach; ?>
              </ul>
            </li>
          <?php endif; ?>
        <?php endforeach; ?>
      </ul>
'@
$P_NavUlNew = $P_NavUlNew.TrimEnd("`r","`n")

$P_HeadOld = '<?= \App\Services\BrandService::head() ?>'
$P_HeadNew = @'
<?= \App\Services\BrandService::head() ?>
<link href="<?= e(url('/assets/css/fase32.css')) ?>?v=32" rel="stylesheet">
'@
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")

$P_NavBnRegex = '\[''/backgrounds'',[^\n]*\],'
$P_NavBnNew = @'
['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/banners',         'Banner Pemilihan',     'image',      ['super_admin']],
'@
$P_NavBnNew = $P_NavBnNew.TrimEnd("`r","`n")

# =====================================================================
#  TAMBALAN: rute, board, berita acara, laporan
# =====================================================================
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = "`n`n    // ---- Fase 32: banner dashboard pemilihan dan pengaturan berita acara ----`n" +
 "    ['GET',  '/banners',                'BannerController@index',  ['auth', 'role:super_admin']],`n" +
 "    ['GET',  '/banners/{id}',           'BannerController@manage', ['auth', 'role:super_admin']],`n" +
 "    ['POST', '/banners/{id}',           'BannerController@upload', ['auth', 'role:super_admin', 'csrf']],`n" +
 "    ['POST', '/banners/{id}/remove',    'BannerController@remove', ['auth', 'role:super_admin', 'csrf']],`n" +
 "    ['POST', '/banners/{id}/move',      'BannerController@move',   ['auth', 'role:super_admin', 'csrf']],`n" +
 "    ['GET',  '/banner/{name}',          'BannerController@media',  ['auth']],`n" +
 "    ['GET',  '/minutes-setting',        'MinutesSettingController@index', ['auth', 'role:super_admin,admin']],`n" +
 "    ['POST', '/minutes-setting',        'MinutesSettingController@save',  ['auth', 'role:super_admin,admin', 'csrf']],`n" +
 "    ['GET',  '/minutes-logo/{name}',    'MinutesSettingController@logo',  ['auth', 'role:super_admin,admin']],`n" +
 "];`n"

$P_BoardRegex = '(?s)  <main class="bd-cats.*?</main>'
$P_BoardNew   = "  <?php require base_path('app/Views/board/_marquee.php'); ?>"

$P_KopRegex = @'
(?s)        // Kop\n.*?</div></div>';\n
'@
$P_KopRegex = $P_KopRegex.TrimEnd("`r","`n")
$P_KopNew = "        // Kop (Fase 32)`n        `$h = \App\Services\MinutesSettings::kopHtml(`$e);`n"

$P_SignRegex = @'
(?s)        // Tanda tangan\n.*?</td></tr></table>';\n
'@
$P_SignRegex = $P_SignRegex.TrimEnd("`r","`n")
$P_SignNew = "        // Tanda tangan (Fase 32)`n        `$h .= \App\Services\MinutesSettings::signHtml(`$city);`n"

$P_RepOld = '<h2 class="h3 mb-1">Laporan</h2>'
$P_RepNew = @'
<h2 class="h3 mb-1">Laporan</h2>
  <?php if (in_array($role, ['super_admin', 'admin'], true)): ?>
    <a class="btn btn-sm btn-outline-light my-2" href="<?= e(url('/minutes-setting')) ?>">Atur Berita Acara (kop, logo, penandatangan)</a>
  <?php endif; ?>
'@
$P_RepNew = $P_RepNew.TrimEnd("`r","`n")

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 32 | Navbar, surat suara per halaman, banner berjalan, berita acara' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\layouts\main.php','app\Views\board\show.php','app\Views\voting\ballot.php','app\Views\reports\index.php','app\Services\MinutesService.php','app\Services\BrandService.php','app\Services\SettingService.php','app\Services\CardAssetService.php','app\Helpers\Icon.php','app\Helpers\Input.php','routes\web.php')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Pastikan Fase 02 sampai 31 sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    Write-Host '  [i] Fase ini TIDAK mengubah struktur database.' -ForegroundColor Cyan

    Show-Step 2 'Menulis file baru'
    foreach ($d in @('app/Services','app/Controllers','app/Views/banners','app/Views/minutes','app/Views/board','app/Views/voting','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'app/Services/BannerService.php'                $F_BannerService            'daftar banner per pemilihan'
    Write-Full 'app/Services/MinutesSettings.php'              $F_MinutesSettings          'kop, logo, penandatangan berita acara'
    Write-Full 'app/Controllers/BannerController.php'         $F_BannerController         'unggah/hapus/urutkan banner (Super Admin)'
    Write-Full 'app/Controllers/MinutesSettingController.php' $F_MinutesSettingController  'halaman Atur Berita Acara'
    Write-Full 'app/Views/banners/index.php'                  $V_BannersIndex             'daftar pemilihan untuk banner'
    Write-Full 'app/Views/banners/manage.php'                 $V_BannersManage            'kelola banner satu pemilihan'
    Write-Full 'app/Views/minutes/settings.php'               $V_MinutesSettings          'formulir pengaturan berita acara'
    Write-Full 'app/Views/board/_marquee.php'                 $V_Marquee                  'banner berjalan di dashboard pemilihan'
    Write-Full 'app/Views/voting/ballot.php'                  $V_Ballot                   'surat suara per halaman gaya Pramuka + isi otomatis'
    Write-Full 'public/assets/css/ballot-pages.css'           $A_BallotCss                'gaya surat suara'
    Write-Full 'public/assets/js/ballot-pages.js'             $A_BallotJs                 'navigasi halaman, kirim, isi otomatis'
    Write-Full 'public/assets/css/board-marquee.css'          $A_MarqueeCss               'gaya banner berjalan'
    Write-Full 'public/assets/js/board-marquee.js'            $A_MarqueeJs                'kecepatan dan pengisian banner berjalan'
    Write-Full 'public/assets/css/fase32.css'                 $A_Fase32Css                'menu berkelompok + halaman admin'

    Show-Step 3 'Menambal file lama'
    Patch-File 'app/Views/layouts/main.php' $P_NavUlRegex $P_NavUlNew 'menu atas dikelompokkan' -Regex -Guard 'nav-grp-toggle'
    Patch-File 'app/Views/layouts/main.php' $P_HeadOld $P_HeadNew 'memuat fase32.css' -Guard 'fase32.css'
    Patch-File 'app/Views/layouts/main.php' $P_NavBnRegex $P_NavBnNew 'item menu Banner Pemilihan' -Regex -Guard "'/banners'"
    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'rute banner dan pengaturan berita acara' -Regex -Guard 'BannerController@index'
    Patch-File 'app/Views/board/show.php' $P_BoardRegex $P_BoardNew 'bagian tengah dashboard menjadi banner berjalan' -Regex -Guard '_marquee.php'
    Patch-File 'app/Services/MinutesService.php' $P_KopRegex $P_KopNew 'kop berita acara memakai pengaturan' -Regex -Guard 'MinutesSettings::kopHtml'
    Patch-File 'app/Services/MinutesService.php' $P_SignRegex $P_SignNew 'penandatangan berita acara memakai pengaturan' -Regex -Guard 'MinutesSettings::signHtml'
    Patch-File 'app/Views/reports/index.php' $P_RepOld $P_RepNew 'tombol Atur Berita Acara' -Guard 'minutes-setting'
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
    $checks = @(
        @('app/Views/layouts/main.php',      'nav-grp-toggle',           'menu atas berkelompok'),
        @('app/Views/board/show.php',        '_marquee.php',             'dashboard pemilihan memakai banner berjalan'),
        @('app/Services/MinutesService.php', 'MinutesSettings::kopHtml', 'berita acara memakai kop baru'),
        @('app/Services/MinutesService.php', 'MinutesSettings::signHtml','berita acara memakai penandatangan baru'),
        @('app/Views/reports/index.php',     'minutes-setting',          'tombol Atur Berita Acara di Laporan')
    )
    foreach ($c in $checks) { if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') } }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($p in @('/banners','/banners/1','/minutes-setting','/banner/0123456789abcdef0123456789abcdef.jpg')) {
            $c = Get-HttpStatus ($baseUrl + $p)
            if ($c -eq 302) { Say-Ok ($p + ' terlindungi (302)') } else { Say-Warn ($p + ' memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($a in @('/assets/css/ballot-pages.css','/assets/js/ballot-pages.js','/assets/css/board-marquee.css','/assets/js/board-marquee.js','/assets/css/fase32.css')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 32 SELESAI. Tekan Ctrl+F5 di browser (di HP: tutup tab lalu buka lagi).' -ForegroundColor Green
    Write-Host '  - Menu atas      : Pemilihan / Pengguna / Pengaturan (menu tarik-turun).' -ForegroundColor Green
    Write-Host '  - Surat suara    : 1 kategori = 1 halaman. Tombol Isi Otomatis muncul bila ALLOW_RESET=true di .env.' -ForegroundColor Green
    Write-Host '  - Banner         : Super Admin > menu Pengaturan > Banner Pemilihan > pilih pemilihan > unggah.' -ForegroundColor Green
    Write-Host '  - Berita acara   : menu Laporan > tombol "Atur Berita Acara".' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
