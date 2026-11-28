<#
.SYNOPSIS
    NESTA E-VOTING - Fase 10: Login pemilih (scan QR) satu halaman dengan admin, dan Latar per Halaman / per Perangkat

.DESCRIPTION
    1. Halaman /login punya dua tab: "Pemilih (Scan QR)" dan "Admin / Panitia".
       Pemilih bisa scan QR lewat kamera, foto/gambar QR, atau tempel kode.
    2. Menu baru "Latar Halaman" (Super Admin): unggah latar untuk Login, Dashboard/Menu Admin,
       Halaman Memilih, dan Halaman Hasil. Tiap area punya gambar untuk komputer dan untuk HP.

    TIDAK ADA perubahan struktur database (memakai tabel system_settings).
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase10-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase10-login-latar.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 10' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|10)'
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN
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
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase10-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isMine = ($old -match $MARK_RE)
        if (-not ($isMine -or $Force)) {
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

function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) {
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
}

# =====================================================================
#  ISI FILE
# =====================================================================

$F_AreaBgService = @'
<?php
// NESTA-FASE10
declare(strict_types=1);

namespace App\Services;

use App\Helpers\Router;

/**
 * Latar per halaman (area) dan per perangkat (komputer / HP).
 * Nilai disimpan di tabel system_settings dengan kunci bg_{area}_{desktop|mobile|overlay}.
 * Berkas gambar disimpan lewat CardAssetService (storage/uploads/cards) dan disajikan lewat /bg/{nama}.
 */
final class AreaBgService
{
    /** kunci area => [nama tampil, keterangan] */
    public const AREAS = [
        'login'  => ['Halaman Login',            'Halaman pertama yang dilihat pemilih dan admin sebelum masuk.'],
        'panel'  => ['Dashboard dan Menu Admin', 'Dashboard dan semua menu setelah admin / panitia / kepala sekolah login.'],
        'vote'   => ['Halaman Memilih Paslon',   'Surat suara tempat pemilih memilih calon, serta halaman pesan setelah scan QR.'],
        'result' => ['Halaman Hasil',            'Halaman hasil pemilihan yang sudah dibuka.'],
    ];

    public const DEVICES = ['desktop' => 'Komputer / Tablet', 'mobile' => 'HP'];

    private static ?array $cache = null;

    /** @return array<string,array{desktop:string,mobile:string,overlay:int}> */
    public static function all(): array
    {
        if (self::$cache !== null) {
            return self::$cache;
        }
        $out  = [];
        $keys = [];
        foreach (self::AREAS as $a => $_) {
            $out[$a] = ['desktop' => '', 'mobile' => '', 'overlay' => 40];
            foreach (['desktop', 'mobile', 'overlay'] as $f) {
                $keys['bg_' . $a . '_' . $f] = [$a, $f];
            }
        }
        try {
            $in = implode(',', array_fill(0, count($keys), '?'));
            $st = db()->prepare("SELECT setting_key, setting_value FROM system_settings WHERE setting_key IN ({$in})");
            $st->execute(array_keys($keys));
            foreach ($st->fetchAll() as $r) {
                [$a, $f] = $keys[$r['setting_key']] ?? [null, null];
                if ($a === null || $r['setting_value'] === null) {
                    continue;
                }
                $v = (string) $r['setting_value'];
                if ($f === 'overlay') {
                    if (ctype_digit($v)) {
                        $out[$a]['overlay'] = min(80, (int) $v);
                    }
                } elseif (CardAssetService::isValidName($v)) {
                    $out[$a][$f] = $v;
                }
            }
        } catch (\Throwable $e) {
            error_log('[areabg] ' . $e->getMessage());
        }
        return self::$cache = $out;
    }

    public static function get(string $area): array
    {
        return self::all()[$area] ?? ['desktop' => '', 'mobile' => '', 'overlay' => 40];
    }

    /** @param array{desktop:string,mobile:string,overlay:string|int} $v */
    public static function save(string $area, array $v): void
    {
        if (!isset(self::AREAS[$area])) {
            return;
        }
        SettingService::set('bg_' . $area . '_desktop', (string) $v['desktop']);
        SettingService::set('bg_' . $area . '_mobile', (string) $v['mobile']);
        SettingService::set('bg_' . $area . '_overlay', (string) (int) $v['overlay']);
        self::$cache = null;
    }

    /** Alamat gambar, atau null jika kosong / berkas hilang. */
    public static function fileUrl(string $name): ?string
    {
        if ($name === '' || !CardAssetService::isValidName($name) || !is_file(CardAssetService::path($name))) {
            return null;
        }
        return url('/bg/' . $name);
    }

    /** Hanya berkas yang sedang dipakai yang boleh disajikan ke publik. */
    public static function isCurrentFile(string $name): bool
    {
        if ($name === '') {
            return false;
        }
        foreach (self::all() as $c) {
            if ($name === $c['desktop'] || $name === $c['mobile']) {
                return true;
            }
        }
        return false;
    }

    /** Area untuk halaman yang sedang dibuka (menentukan latar mana yang dipakai). */
    public static function area(): string
    {
        $p = Router::$currentPath;
        if ($p === '/login' || $p === '/') {
            return 'login';
        }
        if (str_starts_with($p, '/vote') || str_starts_with($p, '/v/')) {
            return 'vote';
        }
        if (str_starts_with($p, '/results/')) {
            return 'result';
        }
        return auth_user() !== null ? 'panel' : 'login';
    }

    public static function version(): string
    {
        return substr(md5((string) json_encode(self::all())), 0, 8);
    }

    public static function css(string $area): string
    {
        if (!isset(self::AREAS[$area])) {
            return '';
        }
        $c = self::get($area);
        $d = self::fileUrl((string) $c['desktop']);
        $m = self::fileUrl((string) $c['mobile']);
        $desk = $d ?? $m;
        $mob  = $m ?? $d;
        if ($desk === null || $mob === null) {
            return '';
        }
        $a   = round(((int) $c['overlay']) / 100, 2);
        $img = static function (string $u) use ($a): string {
            $u = (string) preg_replace('/[^A-Za-z0-9._~\/:\-]/', '', $u);
            return "linear-gradient(rgba(5,8,22,{$a}),rgba(5,8,22,{$a})),url('{$u}')";
        };
        $css  = 'body{background-image:' . $img($desk) . ';background-size:cover;background-position:center;background-repeat:no-repeat;background-attachment:fixed;}' . "\n";
        $css .= '@media (max-width:767.98px){body{background-image:' . $img($mob) . ';background-attachment:scroll;}}' . "\n";
        return $css;
    }
}
'@

$F_BackgroundController = @'
<?php
// NESTA-FASE10
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AreaBgService;
use App\Services\AuditService;
use App\Services\CardAssetService;

/** Pengaturan latar per halaman (Super Admin) + rute publik /area.css dan /bg/{nama}. */
final class BackgroundController
{
    public function index(): void
    {
        View::render('backgrounds/index', ['title' => 'Latar Halaman'], 'main');
    }

    public function save(): void
    {
        $errors   = [];
        $overlays = [];
        foreach (AreaBgService::AREAS as $area => $info) {
            $ov = Input::str('overlay_' . $area);
            if ($ov === '' || !ctype_digit($ov) || (int) $ov > 80) {
                $errors[] = 'Kegelapan lapisan "' . $info[0] . '" harus 0-80.';
                $ov = '40';
            }
            $overlays[$area] = (int) $ov;
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/backgrounds');
        }

        $old = [];
        $new = [];
        $upErr = [];
        $vals = [];
        foreach (AreaBgService::AREAS as $area => $info) {
            $cur = AreaBgService::get($area);
            $row = ['overlay' => $overlays[$area]];
            foreach (AreaBgService::DEVICES as $dev => $devLabel) {
                $file = (string) $cur[$dev];
                if ($file !== '' && Input::flag('remove_' . $area . '_' . $dev)) {
                    $old[] = $file;
                    $file = '';
                }
                $err = null;
                $saved = CardAssetService::save(CardAssetService::upload('bg_' . $area . '_' . $dev), 'background', $err);
                if ($err !== null) {
                    $upErr[] = $info[0] . ' (' . $devLabel . '): ' . $err;
                } elseif ($saved !== null) {
                    $new[] = $saved;
                    if ($file !== '') {
                        $old[] = $file;
                    }
                    $file = $saved;
                }
                $row[$dev] = $file;
            }
            $vals[$area] = $row;
        }

        try {
            foreach ($vals as $area => $row) {
                AreaBgService::save($area, $row);
            }
        } catch (\Throwable $ex) {
            error_log('[areabg] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/backgrounds');
        }

        CardAssetService::deleteMany($old);   // berkas lama dihapus hanya setelah data baru tersimpan
        AuditService::log('area_bg_saved', 'setting', null, 'Mengubah latar per halaman');
        flash('success', 'Latar halaman disimpan.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/backgrounds');
    }

    public function reset(): void
    {
        $area = Input::str('area');
        if (!isset(AreaBgService::AREAS[$area])) {
            flash('error', 'Area tidak valid.');
            redirect('/backgrounds');
        }
        $c = AreaBgService::get($area);
        $files = array_values(array_filter([(string) $c['desktop'], (string) $c['mobile']], static fn($f) => $f !== ''));
        AreaBgService::save($area, ['desktop' => '', 'mobile' => '', 'overlay' => 40]);
        CardAssetService::deleteMany($files);
        AuditService::log('area_bg_reset', 'setting', null, 'Latar ' . $area . ' dikembalikan ke bawaan');
        flash('success', 'Latar "' . AreaBgService::AREAS[$area][0] . '" dikembalikan ke tema bawaan.');
        redirect('/backgrounds');
    }

    /** Stylesheet latar untuk satu area (publik). Nilai berasal dari nama berkas yang sudah divalidasi. */
    public function css(): void
    {
        $a = $_GET['a'] ?? '';
        $css = (is_string($a) && isset(AreaBgService::AREAS[$a])) ? AreaBgService::css($a) : '';
        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }

    /** Gambar latar (publik, hanya berkas yang sedang dipakai). */
    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name) || !AreaBgService::isCurrentFile($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: public, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}
'@

$V_BackgroundsIndex = @'
<?php // NESTA-FASE10
$A = \App\Services\AreaBgService::class;
?>
<div class="row justify-content-center">
  <div class="col-lg-10">
    <div class="mb-3">
      <h2 class="h3 mb-1">Latar per Halaman</h2>
      <p class="text-secondary mb-0">
        Atur gambar latar untuk setiap bagian aplikasi, terpisah untuk komputer dan HP.
        Area yang tidak diberi gambar memakai tema dari menu Tampilan.
        Ukuran ideal: komputer 1920 x 1080, HP 1080 x 1920 (tegak). Maksimal 3 MB per gambar.
      </p>
    </div>

    <div class="alert alert-secondary small" role="alert">
      Jika hanya satu gambar yang diunggah, gambar itu dipakai di komputer dan HP.
      Jika muncul pesan "Sesi formulir berakhir" saat menyimpan, unggah 2-3 gambar saja per kali simpan (batas total unggah PHP).
    </div>

    <form method="post" action="<?= e(url('/backgrounds')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <?php foreach ($A::AREAS as $key => $info): ?>
        <?php $cfg = $A::get($key); ?>
        <div class="glass p-4 mb-3">
          <h3 class="h5 mb-1"><?= e($info[0]) ?></h3>
          <p class="small text-secondary"><?= e($info[1]) ?></p>

          <div class="row g-3">
            <?php foreach ($A::DEVICES as $dev => $devLabel): ?>
              <?php $u = $A::fileUrl((string) $cfg[$dev]); ?>
              <div class="col-md-6">
                <label class="form-label" for="bg_<?= e($key . '_' . $dev) ?>"><?= e($devLabel) ?></label>
                <?php if ($u !== null): ?>
                  <div><div class="logo-preview"><img class="bg-preview" src="<?= e($u) ?>" alt="Latar <?= e($info[0] . ' ' . $devLabel) ?>"></div></div>
                  <div class="form-check mb-2">
                    <input class="form-check-input" type="checkbox" id="remove_<?= e($key . '_' . $dev) ?>" name="remove_<?= e($key . '_' . $dev) ?>" value="1">
                    <label class="form-check-label" for="remove_<?= e($key . '_' . $dev) ?>">Hapus gambar ini</label>
                  </div>
                <?php else: ?>
                  <div class="small text-secondary mb-2">Belum ada gambar.</div>
                <?php endif; ?>
                <input type="file" class="form-control" id="bg_<?= e($key . '_' . $dev) ?>" name="bg_<?= e($key . '_' . $dev) ?>" accept="image/jpeg,image/png,image/webp">
              </div>
            <?php endforeach; ?>
          </div>

          <div class="mt-3">
            <label for="overlay_<?= e($key) ?>" class="form-label">Kegelapan lapisan di atas gambar: <span data-out="overlay_<?= e($key) ?>"><?= (int) $cfg['overlay'] ?></span>%</label>
            <input type="range" class="form-range" id="overlay_<?= e($key) ?>" name="overlay_<?= e($key) ?>" min="0" max="80" step="5" value="<?= (int) $cfg['overlay'] ?>" data-range-out="overlay_<?= e($key) ?>">
          </div>
        </div>
      <?php endforeach; ?>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Latar</button>
        <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
      </div>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-2">Kembalikan ke tema bawaan</h3>
      <p class="small text-secondary">Menghapus kedua gambar pada area yang dipilih.</p>
      <div class="d-flex flex-wrap gap-2">
        <?php foreach ($A::AREAS as $key => $info): ?>
          <form method="post" action="<?= e(url('/backgrounds/reset')) ?>" data-confirm="Hapus gambar latar &quot;<?= e($info[0]) ?>&quot;?" class="m-0">
            <?= csrf_field() ?>
            <input type="hidden" name="area" value="<?= e($key) ?>">
            <button type="submit" class="btn btn-sm btn-outline-danger">Reset <?= e($info[0]) ?></button>
          </form>
        <?php endforeach; ?>
      </div>
    </div>
  </div>
</div>
<script src="<?= e(url('/assets/js/backgrounds.js')) ?>"></script>
'@

$V_Login = @'
<?php // NESTA-FASE10
$flashError   = flash('error');
$flashSuccess = flash('success');
$b      = \App\Services\BrandService::all();
$school = trim((string) $b['school_name']);
$tag    = trim((string) $b['tagline']);
$startAdmin = $flashError !== null || $flashSuccess !== null || old('username') !== '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/scan.css')) ?>">
<section class="login-card glass" id="login-card" data-base="<?= e(url('/')) ?>">
  <div class="brand text-center mb-4">
    <?= \App\Services\BrandService::logoRow() ?>
    <h1 class="brand-title">NESTA E-VOTING</h1>
    <?php if ($school !== ''): ?><p class="brand-school"><?= e($school) ?></p><?php endif; ?>
    <p class="brand-sub"><?= e($tag !== '' ? $tag : 'Silakan masuk untuk melanjutkan') ?></p>
  </div>

  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert"><?= e($flashError) ?></div>
  <?php endif; ?>
  <?php if ($flashSuccess): ?>
    <div class="alert alert-success" role="alert"><?= e($flashSuccess) ?></div>
  <?php endif; ?>

  <div class="role-tabs" role="tablist">
    <button type="button" class="role-tab<?= $startAdmin ? '' : ' active' ?>" data-tab="voter" role="tab" aria-selected="<?= $startAdmin ? 'false' : 'true' ?>">Pemilih (Scan QR)</button>
    <button type="button" class="role-tab<?= $startAdmin ? ' active' : '' ?>" data-tab="admin" role="tab" aria-selected="<?= $startAdmin ? 'true' : 'false' ?>">Admin / Panitia</button>
  </div>

  <div data-tab-panel="voter"<?= $startAdmin ? ' hidden' : '' ?>>
    <p class="text-secondary small text-center">Arahkan kamera ke QR Code pada kartu pemilih Anda.</p>

    <div class="scan-box" id="scan-box" hidden>
      <video id="scan-video" class="scan-video" muted playsinline></video>
      <div class="scan-frame"></div>
    </div>
    <canvas id="scan-canvas" hidden></canvas>

    <div id="scan-msg" class="scan-msg" role="status"></div>

    <button type="button" id="scan-start" class="btn btn-nesta btn-lg w-100">Buka Kamera dan Scan QR</button>
    <button type="button" id="scan-stop" class="btn btn-outline-light w-100 mt-2" hidden>Tutup Kamera</button>

    <div class="scan-or"><span>atau</span></div>

    <input type="file" id="scan-file" class="visually-hidden" accept="image/*">
    <label for="scan-file" class="btn btn-outline-light w-100">Pilih / foto gambar QR</label>

    <div class="scan-or"><span>atau tempel kode</span></div>

    <div class="input-group">
      <input type="text" id="scan-code" class="form-control" placeholder="Tempel alamat atau kode dari kartu" autocomplete="off" autocapitalize="off" spellcheck="false" maxlength="300">
      <button type="button" id="scan-go" class="btn btn-nesta">Masuk</button>
    </div>
  </div>

  <div data-tab-panel="admin"<?= $startAdmin ? '' : ' hidden' ?>>
    <form method="post" action="<?= e(url('/login')) ?>" novalidate>
      <?= csrf_field() ?>
      <div class="mb-3">
        <label for="username" class="form-label">Username</label>
        <input type="text" class="form-control form-control-lg" id="username" name="username"
               value="<?= e(old('username')) ?>" maxlength="50" required autocomplete="username">
      </div>
      <div class="mb-4">
        <label for="password" class="form-label">Password</label>
        <div class="input-group input-group-lg">
          <input type="password" class="form-control" id="password" name="password"
                 maxlength="200" required autocomplete="current-password">
          <button class="btn btn-outline-light" type="button" data-toggle-password="#password">Lihat</button>
        </div>
      </div>
      <button type="submit" class="btn btn-nesta btn-lg w-100" data-loading-text="Memeriksa...">Masuk</button>
    </form>
  </div>
</section>
<script src="https://cdn.jsdelivr.net/npm/jsqr@1.4.0/dist/jsQR.js"></script>
<script src="<?= e(url('/assets/js/scan.js')) ?>"></script>
'@

$A_ScanCss = @'
/* NESTA-FASE10 - tab login dan pemindai QR. Tanpa style="" karena diblokir CSP. */
.role-tabs { display: flex; gap: 6px; padding: 4px; margin-bottom: 20px; border-radius: 14px; background: rgba(255, 255, 255, .07); }
.role-tab {
  flex: 1; border: 0; border-radius: 10px; padding: 10px 8px; background: transparent;
  color: #b6c1de; font-weight: 600; transition: background-color .15s ease, color .15s ease;
}
.role-tab:hover { color: #fff; }
.role-tab.active { color: #fff; background: linear-gradient(135deg, #2563eb, #7c3aed); }

.scan-box { position: relative; aspect-ratio: 1 / 1; margin-bottom: 12px; overflow: hidden; border-radius: 16px; background: #000; }
.scan-video { display: block; width: 100%; height: 100%; object-fit: cover; }
.scan-frame {
  position: absolute; inset: 18%; border: 3px solid rgba(56, 189, 248, .9); border-radius: 14px;
  box-shadow: 0 0 0 999px rgba(0, 0, 0, .35); pointer-events: none;
}
.scan-msg { min-height: 1.4em; margin: 8px 0 12px; font-size: .9rem; text-align: center; color: #9aa7c7; }
.scan-msg.ok  { color: #6ee7b7; }
.scan-msg.bad { color: #fca5a5; }

.scan-or { display: flex; align-items: center; gap: 10px; margin: 16px 0; color: #7f8bab; font-size: .8rem; }
.scan-or::before, .scan-or::after { content: ''; flex: 1; height: 1px; background: rgba(255, 255, 255, .14); }
'@

$A_ScanJs = @'
// NESTA-FASE10
document.addEventListener('DOMContentLoaded', function () {
  var card = document.getElementById('login-card');
  if (!card) { return; }

  var base = (card.getAttribute('data-base') || '').replace(/\/+$/, '');
  var tabs = card.querySelectorAll('[data-tab]');
  var panels = card.querySelectorAll('[data-tab-panel]');

  var box = document.getElementById('scan-box');
  var video = document.getElementById('scan-video');
  var canvas = document.getElementById('scan-canvas');
  var msg = document.getElementById('scan-msg');
  var startBtn = document.getElementById('scan-start');
  var stopBtn = document.getElementById('scan-stop');
  var fileInput = document.getElementById('scan-file');
  var codeInput = document.getElementById('scan-code');
  var goBtn = document.getElementById('scan-go');
  var ctx = canvas.getContext('2d', { willReadFrequently: true });
  var stream = null, raf = 0, scanning = false;

  function setMsg(text, kind) {
    msg.textContent = text;
    msg.className = 'scan-msg' + (kind ? ' ' + kind : '');
  }

  function showTab(name) {
    tabs.forEach(function (b) {
      var on = b.getAttribute('data-tab') === name;
      b.classList.toggle('active', on);
      b.setAttribute('aria-selected', on ? 'true' : 'false');
    });
    panels.forEach(function (p) { p.hidden = (p.getAttribute('data-tab-panel') !== name); });
    if (name !== 'voter') { stopCamera(); }
  }
  tabs.forEach(function (b) {
    b.addEventListener('click', function () { showTab(b.getAttribute('data-tab')); });
  });
  if (location.hash === '#admin') { showTab('admin'); }
  else if (location.hash === '#pemilih') { showTab('voter'); }

  // Mengambil kode token dari isi QR. Hanya bentuk /v/{kode heksadesimal} atau kodenya saja yang diterima.
  function extract(text) {
    text = String(text || '').trim();
    var m = text.match(/\/v\/([A-Fa-f0-9]{32,128})(?:[\/?#]|$)/);
    if (m) { return m[1].toLowerCase(); }
    if (/^[A-Fa-f0-9]{32,128}$/.test(text)) { return text.toLowerCase(); }
    return null;
  }

  // Selalu diarahkan ke website ini sendiri, bukan ke alamat yang tertulis di QR.
  function goToken(text) {
    var t = extract(text);
    if (!t) { return false; }
    stopCamera();
    setMsg('QR dikenali. Membuka surat suara...', 'ok');
    window.location.href = base + '/v/' + t;
    return true;
  }

  function stopCamera() {
    scanning = false;
    if (raf) { cancelAnimationFrame(raf); raf = 0; }
    if (stream) {
      stream.getTracks().forEach(function (t) { t.stop(); });
      stream = null;
    }
    if (video) { video.srcObject = null; }
    if (box) { box.hidden = true; }
    if (startBtn) { startBtn.hidden = false; }
    if (stopBtn) { stopBtn.hidden = true; }
  }

  function tick() {
    if (!scanning) { return; }
    if (video.readyState === video.HAVE_ENOUGH_DATA && video.videoWidth) {
      var scale = Math.min(1, 640 / video.videoWidth);
      var w = Math.round(video.videoWidth * scale);
      var h = Math.round(video.videoHeight * scale);
      canvas.width = w;
      canvas.height = h;
      ctx.drawImage(video, 0, 0, w, h);
      var img = ctx.getImageData(0, 0, w, h);
      var code = window.jsQR(img.data, w, h, { inversionAttempts: 'dontInvert' });
      if (code && code.data) {
        if (goToken(code.data)) { return; }
        setMsg('QR terbaca, tetapi bukan QR kartu pemilih NESTA.', 'bad');
      }
    }
    raf = requestAnimationFrame(tick);
  }

  function startCamera() {
    if (!window.jsQR) {
      setMsg('Pemindai belum termuat (butuh internet). Gunakan "Pilih / foto gambar QR" atau tempel kode.', 'bad');
      return;
    }
    if (!window.isSecureContext || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      setMsg('Kamera hanya bisa dibuka lewat HTTPS atau localhost. Gunakan "Pilih / foto gambar QR" di bawah.', 'bad');
      return;
    }
    setMsg('Meminta izin kamera...', '');
    navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' } }, audio: false })
      .then(function (s) {
        stream = s;
        video.srcObject = s;
        box.hidden = false;
        startBtn.hidden = true;
        stopBtn.hidden = false;
        var p = video.play();
        if (p && p.catch) { p.catch(function () {}); }
        scanning = true;
        setMsg('Arahkan kamera ke QR Code...', '');
        tick();
      })
      .catch(function () {
        setMsg('Kamera tidak bisa dibuka. Izinkan akses kamera di browser, atau pakai "Pilih / foto gambar QR".', 'bad');
      });
  }

  startBtn.addEventListener('click', startCamera);
  stopBtn.addEventListener('click', function () { stopCamera(); setMsg('', ''); });
  window.addEventListener('pagehide', stopCamera);

  // Baca QR dari gambar / foto
  fileInput.addEventListener('change', function () {
    var f = fileInput.files && fileInput.files[0];
    if (!f) { return; }
    if (!window.jsQR) {
      setMsg('Pemindai belum termuat (butuh internet). Tempel kode secara manual.', 'bad');
      fileInput.value = '';
      return;
    }
    if (!window.createImageBitmap) {
      setMsg('Browser ini tidak bisa membaca gambar. Tempel kode secara manual.', 'bad');
      fileInput.value = '';
      return;
    }
    setMsg('Membaca gambar...', '');
    window.createImageBitmap(f).then(function (bmp) {
      var scale = Math.min(1, 1600 / Math.max(bmp.width, bmp.height));
      var w = Math.max(1, Math.round(bmp.width * scale));
      var h = Math.max(1, Math.round(bmp.height * scale));
      canvas.width = w;
      canvas.height = h;
      ctx.drawImage(bmp, 0, 0, w, h);
      if (bmp.close) { bmp.close(); }
      var img = ctx.getImageData(0, 0, w, h);
      var code = window.jsQR(img.data, w, h, { inversionAttempts: 'attemptBoth' });
      if (code && code.data && goToken(code.data)) { return; }
      setMsg('QR tidak terbaca pada gambar ini. Coba foto yang lebih dekat dan terang.', 'bad');
    }).catch(function () {
      setMsg('Gambar tidak dapat dibaca.', 'bad');
    });
    fileInput.value = '';
  });

  // Tempel kode manual
  function manual() {
    if (!goToken(codeInput.value)) {
      setMsg('Kode tidak dikenali. Tempel alamat lengkap atau kode dari kartu.', 'bad');
    }
  }
  goBtn.addEventListener('click', manual);
  codeInput.addEventListener('keydown', function (ev) {
    if (ev.key === 'Enter') { ev.preventDefault(); manual(); }
  });
});
'@

$A_BackgroundsJs = @'
// NESTA-FASE10
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('input[data-range-out]').forEach(function (range) {
    var out = document.querySelector('[data-out="' + range.getAttribute('data-range-out') + '"]');
    if (!out) { return; }
    range.addEventListener('input', function () { out.textContent = range.value; });
  });
});
'@

# ---------------- Tambalan ----------------

$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 10: latar per halaman ----
    ['GET',  '/area.css',          'BackgroundController@css',    []],
    ['GET',  '/bg/{name}',         'BackgroundController@media',  []],
    ['GET',  '/backgrounds',       'BackgroundController@index',  ['auth', 'role:super_admin']],
    ['POST', '/backgrounds',       'BackgroundController@save',   ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/backgrounds/reset', 'BackgroundController@reset',  ['auth', 'role:super_admin', 'csrf']],
];

'@

$P_NavRegex = "\['/appearance',\s+'Tampilan',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/appearance',      'Tampilan',       ['super_admin']],
    ['/backgrounds',     'Latar Halaman',  ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

$P_HeadOld = @'
e(url('/theme.css')) . '?v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
'@
$P_HeadOld = $P_HeadOld.TrimEnd("`r","`n")
$P_HeadNew = @'
e(url('/theme.css')) . '?v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
            $h .= '<link href="' . e(url('/area.css')) . '?a=' . e(AreaBgService::area()) . '&amp;v=' . e(AreaBgService::version()) . '" rel="stylesheet">' . "\n";
'@
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 10  |  Login Pemilih (Scan QR) dan Latar per Halaman' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 72)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil Fase 09'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Services\BrandService.php','app\Services\SettingService.php','app\Services\CardAssetService.php','app\Helpers\Input.php','app\Helpers\Router.php','app\Views\auth\login.php','app\Views\layouts\main.php','app\Views\layouts\auth.php','public\assets\css\brand.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 09 belum lengkap.'); throw ('File hilang: ' + $need) }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder (tanpa perubahan database)'
    foreach ($d in @('app/Views/backgrounds','app/Services','app/Controllers','public/assets/css','public/assets/js','storage/uploads/cards')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis dan menambal file'
    Write-Full 'app/Services/AreaBgService.php'              $F_AreaBgService        'Pengaturan latar per area dan per perangkat, deteksi area halaman, pembuat CSS'
    Write-Full 'app/Controllers/BackgroundController.php'    $F_BackgroundController 'Halaman Latar Halaman, simpan, reset, penyaji /area.css dan /bg/{nama}'
    Write-Full 'app/Views/backgrounds/index.php'             $V_BackgroundsIndex     'Tampilan menu Latar Halaman'
    Write-Full 'app/Views/auth/login.php'                    $V_Login                'Login dua tab: Pemilih (Scan QR) dan Admin / Panitia'
    Write-Full 'public/assets/css/scan.css'                  $A_ScanCss              'Gaya tab login dan kotak kamera'
    Write-Full 'public/assets/js/scan.js'                    $A_ScanJs               'Kamera, baca gambar QR, tempel kode, pindah tab'
    Write-Full 'public/assets/js/backgrounds.js'             $A_BackgroundsJs        'Angka geser kegelapan lapisan'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 5 rute di paling bawah (/area.css, /bg/{nama}, /backgrounds)' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Latar Halaman" untuk Super Admin' -Regex
    Patch-File 'app/Services/BrandService.php' $P_HeadOld $P_HeadNew 'Method head(): memuat /area.css (latar sesuai halaman) setelah theme.css'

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
        try {
            $lp = Invoke-WebRequest -Uri ($baseUrl + '/login') -UseBasicParsing -TimeoutSec 8
            if ($lp.Content -match 'data-tab-panel') { Say-Ok 'Login memuat tab Pemilih dan Admin' } else { Say-Warn 'Tab login belum tampil (login.php mungkin tidak diganti).' }
            if ($lp.Content -match 'area\.css')      { Say-Ok 'Stylesheet latar per halaman (area.css) dimuat di login' } else { Say-Warn 'area.css belum dimuat (tambalan BrandService mungkin dilewati).' }
        } catch { Say-Warn 'Isi halaman login tidak bisa diperiksa.' }

        $c = Get-HttpStatus ($baseUrl + '/area.css?a=login')
        if ($c -eq 200) { Say-Ok '/area.css dapat dimuat (200)' } else { Say-Warn ('/area.css memberi kode ' + $c) }
        $c = Get-HttpStatus ($baseUrl + '/bg/0123456789abcdef0123456789abcdef.jpg')
        if ($c -eq 404) { Say-Ok 'Berkas /bg palsu ditolak (404)' } else { Say-Warn ('/bg palsu memberi kode ' + $c + ' (harapannya 404).') }
        $c = Get-HttpStatus ($baseUrl + '/backgrounds')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/backgrounds terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/backgrounds memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        foreach ($a in @('/assets/css/scan.css','/assets/js/scan.js','/assets/js/backgrounds.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
        Say-Info 'Uji scan QR dan unggah latar dilakukan manual, lihat daftar uji di chat.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    # ---------------- 6 ----------------
    Show-Step 6 'Ringkasan perubahan'
    foreach ($grp in @(@('DITAMBAL','POTONGAN FILE LAMA YANG DITAMBAL:','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 10 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Login: tab "Pemilih (Scan QR)" dan tab "Admin / Panitia".',
        'Super Admin: menu "Latar Halaman" untuk latar login, dashboard,',
        '             halaman memilih, dan halaman hasil (komputer dan HP).',
        '',
        'Kamera hanya jalan di HTTPS atau localhost.',
        'Di http://192.168.x.x pakai tombol "Pilih / foto gambar QR".'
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
