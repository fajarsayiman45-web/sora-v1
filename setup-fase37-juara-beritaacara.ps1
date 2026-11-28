# NESTA-FASE37 - (1) Arena: label Juara sesuai podium, foto Juara 1 besar + mahkota beranimasi
#               (2) Berita Acara gaya berita acara Pramuka + rincian jumlah + pengaturan (judul, deskripsi, logo, 4 penandatangan)
# Cara pakai: taruh file ini di C:\laragon\www\nesta-evoting lalu jalankan:
#   powershell -ExecutionPolicy Bypass -File .\setup-fase37-juara-beritaacara.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe"
param([string]$PhpPath = "")

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Utf8 = New-Object System.Text.UTF8Encoding $false
$BackupDir = Join-Path $Root 'storage\cache\backup-fase37'
$Warn = New-Object System.Collections.ArrayList

if (-not (Test-Path (Join-Path $Root 'app\Services\MinutesService.php'))) {
    Write-Host "GAGAL: skrip ini harus diletakkan di folder project (contoh C:\laragon\www\nesta-evoting)." -ForegroundColor Red
    exit 1
}

function Backup-File([string]$rel) {
    $src = Join-Path $Root $rel
    if (Test-Path $src) {
        $dst = Join-Path $BackupDir $rel
        $dir = Split-Path $dst
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
        if (-not (Test-Path $dst)) { Copy-Item $src $dst -Force }
    }
}

function Save-File([string]$rel, [string]$content) {
    $p = Join-Path $Root $rel
    Backup-File $rel
    $dir = Split-Path $p
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    [IO.File]::WriteAllText($p, ($content -replace "`r`n", "`n"), $Utf8)
    Write-Host "  [TULIS] $rel" -ForegroundColor Green
}

function Patch-File([string]$rel, [string]$old, [string]$new) {
    $p = Join-Path $Root $rel
    if (-not (Test-Path $p)) { [void]$Warn.Add("$rel tidak ditemukan"); Write-Host "  [LEWAT] $rel tidak ada" -ForegroundColor Yellow; return }
    $txt  = ([IO.File]::ReadAllText($p)) -replace "`r`n", "`n"
    $oldN = $old -replace "`r`n", "`n"
    $newN = $new -replace "`r`n", "`n"
    if ($txt.Contains($newN)) { Write-Host "  [SUDAH] $rel" -ForegroundColor DarkGray; return }
    $n = ([regex]::Matches($txt, [regex]::Escape($oldN))).Count
    if ($n -ne 1) {
        [void]$Warn.Add("$rel : teks lama ditemukan $n kali (harus 1). Bagian ini tidak diubah.")
        Write-Host "  [GAGAL PATCH] $rel (teks lama ditemukan $n kali)" -ForegroundColor Yellow
        return
    }
    Backup-File $rel
    [IO.File]::WriteAllText($p, $txt.Replace($oldN, $newN), $Utf8)
    Write-Host "  [PATCH] $rel" -ForegroundColor Green
}

Write-Host "=== NESTA FASE 37 ===" -ForegroundColor Cyan

# =====================================================================
# 1. ARENA: label juara + mahkota
# =====================================================================
Write-Host "1) Arena Perhitungan" -ForegroundColor Cyan

Patch-File 'public\assets\js\arena.js' @'
      putCard(pos >= 4 ? 'PERINGKAT ' + r : 'JUARA ' + r, o, false);
'@ @'
      putCard('JUARA ' + pos, o, false);   // NESTA-FASE37: label mengikuti podium (posisi), bukan peringkat seri
'@

Patch-File 'public\assets\js\arena.js' @'
  function putCard(label, o, tieCls) {
    var card = byId('ar-rcard'); card.textContent = '';
'@ @'
  // NESTA-FASE37: mahkota emas beranimasi untuk Juara 1
  function crown() {
    var w = el('div', 'ar-crown');
    w.appendChild(el('span', 'ar-crown-shape'));
    for (var k = 0; k < 3; k++) { w.appendChild(el('i', 'ar-crown-gem')); }
    return w;
  }
  function putCard(label, o, tieCls, champ) {
    var card = byId('ar-rcard'); card.textContent = '';
    card.classList.toggle('ar-champ', !!champ);
    if (champ) { card.appendChild(crown()); }
'@

Patch-File 'public\assets\js\arena.js' @'
    var nx = byId('ar-next'); nx.hidden = true;
'@ @'
    var nx = byId('ar-next'); nx.hidden = true;
    card.classList.remove('ar-champ');   // NESTA-FASE37
'@

Patch-File 'public\assets\js\arena.js' @'
        putCard('PEMENANG', sorted[0], false);
'@ @'
        putCard('PEMENANG', sorted[0], false, true);   // NESTA-FASE37: foto besar + mahkota
'@

Patch-File 'public\assets\js\arena.js' @'
        card.appendChild(el('div', 'ar-w-label tie', 'SERI'));
'@ @'
        card.classList.add('ar-champ'); card.appendChild(crown());   // NESTA-FASE37
        card.appendChild(el('div', 'ar-w-label tie', 'SERI'));
'@

Patch-File 'app\Views\arena\show.php' @'
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-polish.css')) ?>?v=34">
'@ @'
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-polish.css')) ?>?v=34">
<link rel="stylesheet" href="<?= e(url('/assets/css/arena-crown.css')) ?>?v=37">
'@

Patch-File 'app\Views\arena\show.php' @'
<script src="<?= e(url('/assets/js/arena.js')) ?>?v=34"></script>
'@ @'
<script src="<?= e(url('/assets/js/arena.js')) ?>?v=37"></script>
'@

Save-File 'public\assets\css\arena-crown.css' @'
/* NESTA-FASE37 - Arena: Juara 1 foto besar + mahkota emas beranimasi. Dimuat SETELAH arena-polish.css. */
.ar-rcard.ar-champ { gap: 6px; }
.ar-champ .ar-w-ph {
  height: clamp(170px, 40vh, 440px); max-width: 46vw; border-width: 5px; border-radius: 24px;
  animation: archampglow 2.2s ease-in-out infinite;
}
.ar-champ .ar-w-init { width: clamp(150px, 32vh, 320px); height: clamp(150px, 32vh, 320px); font-size: 6rem; }
.ar-champ .ar-w-name { font-size: clamp(1.6rem, 5.4vh, 3.6rem); }
@keyframes archampglow {
  0%, 100% { box-shadow: 0 0 30px rgba(242, 210, 139, .45); }
  50%      { box-shadow: 0 0 70px rgba(242, 210, 139, .9); }
}

/* Mahkota */
.ar-crown {
  position: relative; width: clamp(80px, 11vh, 140px); height: clamp(52px, 7.2vh, 92px); margin-bottom: -2px;
  filter: drop-shadow(0 0 14px rgba(242, 210, 139, .95));
  animation: arcrownin 1s cubic-bezier(.2, .9, .3, 1.35) both, arcrownfloat 2.4s ease-in-out 1s infinite;
}
.ar-crown-shape {
  position: absolute; inset: 0;
  background: linear-gradient(110deg, #fff6cf, #f2c24a 30%, #b8862b 50%, #f2c24a 70%, #fff6cf);
  background-size: 250% 100%;
  clip-path: polygon(0 100%, 0 28%, 20% 58%, 35% 10%, 50% 48%, 65% 10%, 80% 58%, 100% 28%, 100% 100%);
  animation: arcrownshine 2.6s linear infinite;
}
.ar-crown-gem {
  position: absolute; bottom: 14%; width: 13%; aspect-ratio: 1 / 1; border-radius: 50%; border: 2px solid #fff3c4;
  background: radial-gradient(circle at 35% 35%, #ffffff, #e11d48 55%, #7f1d1d);
  animation: arcrowngem 1.6s ease-in-out infinite;
}
.ar-crown-gem:nth-of-type(1) { left: 14%; }
.ar-crown-gem:nth-of-type(2) { left: 43.5%; background: radial-gradient(circle at 35% 35%, #ffffff, #2563eb 55%, #1e3a8a); animation-delay: .4s; }
.ar-crown-gem:nth-of-type(3) { left: 73%; animation-delay: .8s; }
@keyframes arcrownin {
  0%   { opacity: 0; transform: translateY(-120px) rotate(-25deg) scale(.4); }
  70%  { opacity: 1; transform: translateY(8px) rotate(6deg) scale(1.1); }
  100% { opacity: 1; transform: none; }
}
@keyframes arcrownfloat { 0%, 100% { transform: translateY(0) rotate(-3deg); } 50% { transform: translateY(-10px) rotate(3deg); } }
@keyframes arcrownshine { from { background-position: 0% 50%; } to { background-position: 100% 50%; } }
@keyframes arcrowngem { 0%, 100% { transform: scale(1); filter: brightness(1); } 50% { transform: scale(1.25); filter: brightness(1.5); } }

/* Podium sedikit dikecilkan saat Juara 1 tampil agar foto besar tetap muat satu layar */
.ar-center:has(.ar-champ) .ar-podium { transform: scale(.85); transform-origin: center top; }
@media (max-height: 700px) { .ar-champ .ar-w-ph { height: clamp(140px, 34vh, 300px); } }
@media (prefers-reduced-motion: reduce) {
  .ar-crown, .ar-crown-shape, .ar-crown-gem, .ar-champ .ar-w-ph { animation: none !important; }
}
'@

# =====================================================================
# 2. BERITA ACARA
# =====================================================================
Write-Host "2) Berita Acara" -ForegroundColor Cyan

Save-File 'app\Services\MinutesSettings.php' @'
<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Services;

/**
 * Pengaturan Berita Acara (Fase 37):
 *  - judul di tengah kop (boleh beberapa baris) dan nomor surat (opsional)
 *  - kalimat pembuka / deskripsi
 *  - logo kiri dan kanan
 *  - 4 penandatangan, masing-masing bisa dicentang aktif / tidak
 */
final class MinutesSettings
{
    public const TEXT = [
        'title'  => 'minutes_title',
        'desc'   => 'minutes_desc',
        'number' => 'minutes_number',
    ];
    /** Batas panjang tiap isian (karakter). */
    public const MAX   = ['title' => 600, 'desc' => 1500, 'number' => 60];
    public const LABEL = ['title' => 'Judul pemilihan', 'desc' => 'Kalimat pembuka', 'number' => 'Nomor surat'];
    public const LOGO  = ['logo_left' => 'minutes_logo_left', 'logo_right' => 'minutes_logo_right'];
    public const MAX_SIGNERS = 4;

    public const DEFAULT_TITLE = "BERITA ACARA PEMILIHAN\n{pemilihan}\n{sekolah}";
    public const DEFAULT_DESC  = 'Pada hari ini {tanggal} telah dilaksanakan {pemilihan} di {sekolah} secara elektronik melalui aplikasi NESTA E-VOTING, dengan hasil perhitungan suara sebagai berikut :';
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

    /** Mengganti kata kunci {pemilihan} {sekolah} {kode} {tanggal} {tanggal_angka}. */
    public static function fill(string $s, array $e): string
    {
        $b   = BrandService::all();
        $out = strtr($s, [
            '{pemilihan}'     => (string) $e['election_name'],
            '{sekolah}'       => trim((string) $b['school_name']),
            '{kode}'          => (string) $e['election_code'],
            '{tanggal}'       => MinutesService::tanggalKata(date('Y-m-d')),
            '{tanggal_angka}' => MinutesService::tanggal(date('Y-m-d')),
        ]);
        return (string) preg_replace('/[ \t]{2,}/u', ' ', $out);
    }

    /** Baris-baris judul di tengah kop (huruf besar). @return string[] */
    public static function titleLines(array $e): array
    {
        $raw = self::all()['title'];
        if (trim($raw) === '') {
            $raw = self::DEFAULT_TITLE;
        }
        $out = [];
        foreach (preg_split('/\R/u', self::fill($raw, $e)) ?: [] as $line) {
            $line = trim($line);
            if ($line !== '') {
                $out[] = mb_strtoupper($line);
            }
        }
        return array_slice($out, 0, 8);
    }

    /** Kalimat pembuka (teks biasa, belum di-escape). */
    public static function opening(array $e): string
    {
        $d = trim(self::all()['desc']);
        if ($d === '') {
            $d = self::DEFAULT_DESC;
            if (trim((string) BrandService::all()['school_name']) === '') {
                $d = str_replace(' di {sekolah}', '', $d);
            }
        }
        return self::fill($d, $e);
    }

    public static function defaultSigners(): array
    {
        $b = BrandService::all();
        $r = static fn(int $on, string $role, string $name = '', string $pre = ''): array => [
            'on' => $on, 'pre' => $pre, 'role' => $role, 'name' => $name, 'idt' => 'NIP', 'idn' => '',
        ];
        return [
            $r(1, 'Ketua Panitia', (string) $b['committee_chair']),
            $r(1, 'Saksi'),
            $r(1, 'Kepala Sekolah', (string) $b['principal_name'], 'Mengetahui,'),
            $r(0, 'Pembina'),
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
            if ($c['role'] !== '' || $c['name'] !== '' || $c['on'] === 1) {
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

    private static function logoImg(string $name): string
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
        return '<img src="data:' . $mime . ';base64,' . base64_encode($bin) . '" style="height:80px;max-width:95px;">';
    }

    /** Kop: logo kiri, judul tebal di tengah (beberapa baris), logo kanan, garis tebal, nomor (opsional). */
    public static function kopHtml(array $e): string
    {
        $m = self::all();
        $b = BrandService::all();
        $left  = self::logoImg($m['logo_left'] !== '' ? $m['logo_left'] : (string) $b['logo_school']);
        $right = self::logoImg($m['logo_right'] !== '' ? $m['logo_right'] : (string) $b['logo_app']);

        $c = '';
        foreach (self::titleLines($e) as $line) {
            $c .= '<div class="kt">' . e($line) . '</div>';
        }
        $h  = '<table class="kopt"><tr><td class="kopl">' . $left . '</td><td class="kopc">' . $c . '</td><td class="kopr">' . $right . '</td></tr></table>';
        $h .= '<div class="kopline"></div>';
        $num = trim($m['number']);
        if ($num !== '') {
            $h .= '<div class="nomor">Nomor : ' . e($num) . '</div>';
        }
        return $h;
    }

    /** Tempat/tanggal dan tanda tangan: dua per baris; jika ganjil, yang terakhir di tengah. */
    public static function signHtml(string $city): string
    {
        $on = array_values(array_filter(self::signers(), static fn($s) => (int) $s['on'] === 1));
        $h  = '';
        if ($city !== '') {
            $h .= '<div class="place">' . e($city) . ', ' . e(MinutesService::tanggal(date('Y-m-d'), false)) . '</div>';
        }
        if (!$on) {
            return $h;
        }
        $inner = static function (array $s): string {
            $x = ($s['pre'] !== '' ? e($s['pre']) : '&nbsp;') . '<br><b>' . e($s['role']) . '</b><br><br><br><br>'
                . ($s['name'] !== '' ? '<b><u>' . e($s['name']) . '</u></b>' : '(' . self::DOTS . ')');
            if ($s['idn'] !== '') {
                $x .= '<br>' . e($s['idt']) . '. ' . e($s['idn']);
            }
            return $x;
        };
        $h .= '<table class="sign">';
        foreach (array_chunk($on, 2) as $pair) {
            if (count($pair) === 2) {
                $h .= '<tr><td>' . $inner($pair[0]) . '</td><td>' . $inner($pair[1]) . '</td></tr>';
            } else {
                $h .= '<tr><td colspan="2" class="mid">' . $inner($pair[0]) . '</td></tr>';
            }
        }
        return $h . '</table>';
    }
}
'@

Save-File 'app\Services\MinutesService.php' @'
<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Services;

/**
 * Berita Acara pemilihan (PDF), gaya berita acara Pramuka (Fase 37).
 * Tersedia setelah pemilihan ditutup. Perolehan suara hanya dimuat jika hasil sudah dibuka Kepala Sekolah.
 */
final class MinutesService
{
    private const HARI  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
    private const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

    private const CSS = '@page{margin:40px 52px 56px 52px;}
body{font-family:"DejaVu Serif",serif;font-size:11px;color:#111;line-height:1.5;}
table{border-collapse:collapse;}
.kopt{width:100%;} .kopl,.kopr{width:95px;vertical-align:middle;} .kopl{text-align:left;} .kopr{text-align:right;} .kopc{text-align:center;vertical-align:middle;}
.kt{font-size:13px;font-weight:bold;line-height:1.6;}
.kopline{border-top:3px solid #111;border-bottom:1px solid #111;height:2px;margin:8px 0 12px;}
.nomor{text-align:center;margin:0 0 10px;}
p{margin:6px 0;text-align:justify;}
.cat{font-weight:bold;margin:12px 0 3px;}
.sub{font-weight:bold;margin:6px 0 2px 28px;}
table.list{margin-left:28px;} table.list td{padding:1px 6px 1px 0;vertical-align:top;}
table.list td.b{width:14px;} table.list td.v{padding-left:12px;}
table.kv{margin-left:28px;} table.kv td{padding:1px 10px 1px 0;vertical-align:top;}
.box{border:1px solid #555;padding:6px 10px;margin:8px 0;}
.place{text-align:right;margin-top:16px;}
table.sign{width:100%;margin-top:14px;} table.sign tr{page-break-inside:avoid;}
table.sign td{width:50%;text-align:center;vertical-align:top;padding-top:12px;} table.sign td.mid{width:100%;}
.seal{margin-top:16px;font-size:8.5px;color:#555;}';

    public static function tanggal(?string $dt, bool $withDay = true): string
    {
        if (!$dt) {
            return '-';
        }
        $t = (int) strtotime($dt);
        $s = date('j', $t) . ' ' . self::BULAN[(int) date('n', $t) - 1] . ' ' . date('Y', $t);
        return $withDay ? self::HARI[(int) date('w', $t)] . ', ' . $s : $s;
    }

    /** Angka menjadi kata: 27 -> "dua puluh tujuh". */
    public static function terbilang(int $n): string
    {
        $a = ['', 'satu', 'dua', 'tiga', 'empat', 'lima', 'enam', 'tujuh', 'delapan', 'sembilan', 'sepuluh', 'sebelas'];
        if ($n < 12) {
            return $a[max(0, $n)];
        }
        if ($n < 20) {
            return self::terbilang($n - 10) . ' belas';
        }
        if ($n < 100) {
            return trim(self::terbilang(intdiv($n, 10)) . ' puluh ' . self::terbilang($n % 10));
        }
        if ($n < 200) {
            return trim('seratus ' . self::terbilang($n - 100));
        }
        if ($n < 1000) {
            return trim(self::terbilang(intdiv($n, 100)) . ' ratus ' . self::terbilang($n % 100));
        }
        if ($n < 2000) {
            return trim('seribu ' . self::terbilang($n - 1000));
        }
        if ($n < 1000000) {
            return trim(self::terbilang(intdiv($n, 1000)) . ' ribu ' . self::terbilang($n % 1000));
        }
        return (string) $n;
    }

    /** "Jumat, tanggal dua puluh tujuh bulan November tahun dua ribu dua puluh enam" */
    public static function tanggalKata(string $dt): string
    {
        $t = (int) strtotime($dt);
        return self::HARI[(int) date('w', $t)] . ', tanggal ' . self::terbilang((int) date('j', $t))
            . ' bulan ' . self::BULAN[(int) date('n', $t) - 1] . ' tahun ' . self::terbilang((int) date('Y', $t));
    }

    private static function kv(array $rows): string
    {
        $h = '<table class="kv">';
        foreach ($rows as $r) {
            $h .= '<tr><td>' . e((string) $r[0]) . '</td><td>: ' . e((string) $r[1]) . '</td></tr>';
        }
        return $h . '</table>';
    }

    public static function pdf(array $e): string
    {
        $eid      = (int) $e['id'];
        $pub      = (string) $e['status'] === 'published';
        $ov       = MonitorService::overview($eid);
        $b        = BrandService::all();
        $t        = $pub ? ResultService::tally($eid) : null;
        $city     = trim((string) $b['school_city']);
        $total    = (int) $ov['total'];
        $voted    = (int) $ov['voted'];
        $notVoted = max(0, $total - $voted);

        // Kop dan kalimat pembuka (diatur di menu Atur Berita Acara)
        $h  = MinutesSettings::kopHtml($e);
        $h .= '<p>' . nl2br(e(MinutesSettings::opening($e))) . '</p>';

        // Perolehan suara per kategori
        $validTxt   = [];
        $invalidTxt = [];
        if ($t === null) {
            $h .= '<div class="box">Hasil pemungutan suara belum dibuka dan masih tersegel. '
                . 'Perolehan suara akan tercantum setelah Kepala Sekolah membuka hasil melalui aplikasi.</div>';
        } else {
            $multi = count($t['categories']) > 1;
            foreach ($t['categories'] as $c) {
                $valid   = (int) $c['total'];
                $invalid = max(0, $voted - $valid);
                $validTxt[]   = $valid . ($multi ? ' (' . $c['name'] . ')' : '');
                $invalidTxt[] = $invalid . ($multi ? ' (' . $c['name'] . ')' : '');

                $opts = $c['options'];
                usort($opts, static fn($x, $y) => $x['number'] <=> $y['number']);
                $h .= '<div class="cat">' . e((string) $c['name']) . '</div><table class="list">';
                foreach ($opts as $o) {
                    $h .= '<tr><td class="b">&#8226;</td><td>No. ' . (int) $o['number'] . ' &nbsp;' . e((string) $o['name'])
                        . '</td><td class="v">: ' . (int) $o['votes'] . '</td></tr>';
                }
                $h .= '</table>';
                $h .= self::kv([['Suara sah', $valid], ['Suara tidak sah', $invalid]]);
            }
        }

        // Rincian jumlah
        $rows = [
            ['Jumlah seluruh pemilih', $total . ' orang'],
            ['Menggunakan hak pilih', $voted . ' orang'],
        ];
        if ($t !== null) {
            $rows[] = ['Suara sah', implode(', ', $validTxt)];
            $rows[] = ['Suara tidak sah', implode(', ', $invalidTxt)];
        }
        $rows[] = ['Tidak memilih', $notVoted . ' orang'];
        $rows[] = ['Tingkat partisipasi', ($total > 0 ? round($voted / $total * 100, 1) : 0) . '%'];
        $h .= '<div class="cat">Rincian Jumlah</div>' . self::kv($rows);

        // Yang terpilih
        if ($t !== null) {
            $h .= '<div class="cat">Yang Terpilih</div>';
            foreach ($t['categories'] as $c) {
                if ((int) $c['total'] === 0) {
                    $w = 'Belum ada (tidak ada suara masuk)';
                } elseif ($c['tie']) {
                    $w = 'SERI: ' . mb_strtoupper(implode(' / ', $c['winner_names']));
                } else {
                    $w = mb_strtoupper((string) $c['winner_names'][0]);
                }
                $h .= '<div class="sub">' . e((string) $c['name']) . '</div>'
                    . '<table class="list"><tr><td class="b">&#8226;</td><td><b>' . e($w) . '</b></td></tr></table>';
            }
        }

        $h .= '<p style="margin-top:14px">Demikian Berita Acara ini dibuat dengan sebenarnya, atas perhatian dan kerja samanya kami ucapkan terima kasih.</p>';

        // Tanda tangan
        $h .= MinutesSettings::signHtml($city);

        // Kode verifikasi data
        $payload = [(string) $e['election_code'], $voted, (int) $ov['active']];
        if ($t !== null) {
            foreach ($t['categories'] as $c) {
                foreach ($c['options'] as $o) {
                    $payload[] = [(int) $o['id'], (int) $o['votes']];
                }
            }
        }
        $seal = strtoupper(substr(hash('sha256', (string) json_encode($payload)), 0, 16));
        $h .= '<div class="seal">Kode verifikasi data: ' . e(trim(chunk_split($seal, 4, '-'), '-'))
            . ' (dihasilkan otomatis dari jumlah pemilih dan suara yang tercatat).</div>';

        return self::render(self::wrap($h));
    }

    private static function wrap(string $body): string
    {
        return '<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . self::CSS . '</style></head><body>' . $body . '</body></html>';
    }

    private static function render(string $html): string
    {
        if (!class_exists(\Dompdf\Dompdf::class)) {
            throw new \RuntimeException('Library Dompdf belum terpasang. Jalankan: composer install');
        }
        @ini_set('memory_limit', '256M');
        @set_time_limit(120);

        $o = new \Dompdf\Options();
        $o->setIsRemoteEnabled(false);
        $o->setIsPhpEnabled(false);
        $o->setDefaultFont('DejaVu Serif');
        $o->setTempDir(base_path('storage/cache'));

        $d = new \Dompdf\Dompdf($o);
        $d->setPaper('A4', 'portrait');
        $d->loadHtml($html, 'UTF-8');
        $d->render();

        try {
            $font = $d->getFontMetrics()->getFont('DejaVu Sans');
            if ($font !== null) {
                $d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
                $d->getCanvas()->page_text(48, 822, "\u{00A9} " . BrandService::FOOTER, $font, 8, [0.4, 0.4, 0.4]);
            }
        } catch (\Throwable $e) {
            // footer bersifat tambahan; abaikan jika gagal
        }
        return (string) $d->output();
    }

    /** Uji cepat pembuatan PDF (dipakai installer). */
    public static function selfTest(): bool
    {
        try {
            return str_starts_with(self::render(self::wrap('<p>uji berita acara</p>')), '%PDF');
        } catch (\Throwable $e) {
            return false;
        }
    }
}
'@

Save-File 'app\Controllers\MinutesSettingController.php' @'
<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\CardAssetService;
use App\Services\MinutesSettings;

/** Pengaturan Berita Acara. Hanya Super Admin (diatur di routes/web.php). */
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
        $cur    = MinutesSettings::all();
        $text   = [];
        $errors = [];
        foreach (MinutesSettings::MAX as $k => $len) {
            $v = str_replace(["\r\n", "\r"], "\n", Input::str($k));
            $lines = array_map(static fn($l) => trim((string) preg_replace('/[ \t]+/u', ' ', $l)), explode("\n", $v));
            $v = trim(implode("\n", $lines));
            if ($k === 'number') {
                $v = str_replace("\n", ' ', $v);
            }
            if (mb_strlen($v) > $len) {
                $errors[] = MinutesSettings::LABEL[$k] . ' maksimal ' . $len . ' karakter.';
            }
            $text[$k] = $v;
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/minutes-setting');
        }

        $old   = [];
        $new   = [];
        $upErr = [];
        $logos = [];
        foreach (['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'] as $k => $label) {
            $file = (string) $cur[$k];
            if ($file !== '' && Input::flag('remove_' . $k)) {
                $old[] = $file;
                $file = '';
            }
            $err   = null;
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

Save-File 'app\Views\minutes\settings.php' @'
<?php // NESTA-FASE37
$S       = \App\Services\MinutesSettings::class;
$logos   = ['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'];
$contoh  = \App\Services\MinutesService::tanggalKata(date('Y-m-d'));
?>
<div class="row justify-content-center">
  <div class="col-lg-10">
    <div class="mb-3"><a class="small" href="<?= e(url('/reports')) ?>">&larr; Kembali ke Laporan</a></div>
    <h2 class="h3 mb-1">Atur Berita Acara</h2>
    <p class="text-secondary">
      Judul, kalimat pembuka, logo kiri dan kanan, serta penandatangan. Berlaku untuk PDF Berita Acara semua pemilihan.
      Setelah menyimpan, unduh Berita Acara di menu <a href="<?= e(url('/reports')) ?>">Laporan</a> untuk melihat hasilnya.
    </p>

    <form method="post" action="<?= e(url('/minutes-setting')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Judul pemilihan (tulisan tebal di tengah, di antara logo)</h3>
        <p class="small text-secondary mb-2">
          Satu baris di kotak ini = satu baris di kertas. Otomatis dicetak HURUF BESAR.
          Kata <code>{pemilihan}</code> diganti nama pemilihan, <code>{sekolah}</code> diganti nama sekolah (menu Tampilan).
          Kosongkan untuk memakai judul bawaan.
        </p>
        <textarea class="form-control mb-2" id="title" name="title" rows="5" maxlength="600" placeholder="<?= e($S::DEFAULT_TITLE) ?>"><?= e($m['title']) ?></textarea>
        <div class="form-text mb-3">
          Contoh: BERITA ACARA PEMILIHAN PRADANA PUTRA DAN PUTRI / DEWAN AMBALAN ... / GUGUS DEPAN ... / PANGKALAN ... / MASA BAKTI ...
          (tiap bagian ditulis di baris baru).
        </div>
        <label class="form-label" for="number">Nomor surat <span class="text-secondary">(boleh kosong)</span></label>
        <input type="text" class="form-control w-input-md" id="number" name="number" maxlength="60" value="<?= e($m['number']) ?>" placeholder="422/...../2026">
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Kalimat pembuka (deskripsi)</h3>
        <p class="small text-secondary mb-2">
          Kata kunci yang otomatis diganti: <code>{tanggal}</code> = "<?= e($contoh) ?>",
          <code>{tanggal_angka}</code> = "<?= e(\App\Services\MinutesService::tanggal(date('Y-m-d'))) ?>",
          <code>{pemilihan}</code>, <code>{sekolah}</code>. Kosongkan untuk memakai kalimat bawaan.
        </p>
        <textarea class="form-control" id="desc" name="desc" rows="4" maxlength="1500" placeholder="<?= e($S::DEFAULT_DESC) ?>"><?= e($m['desc']) ?></textarea>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Logo kiri dan kanan</h3>
        <p class="small text-secondary">JPG, PNG, atau WEBP maksimal 3 MB. Disarankan PNG berlatar transparan. Bila dikosongkan, logo dari menu Tampilan dipakai.</p>
        <div class="row g-3">
          <?php foreach ($logos as $k => $label): ?>
            <?php $u = $S::logoUrl((string) $m[$k]); ?>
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
        <h3 class="h5 mb-1">Penandatangan (maksimal 4)</h3>
        <p class="small text-secondary">
          Centang <strong>Aktifkan</strong> untuk penandatangan yang ikut dicetak, jadi Anda bisa memilih 1, 2, 3, atau 4.
          Dicetak dua per baris; bila jumlahnya ganjil, yang terakhir di tengah (cocok untuk "Mengetahui, Kepala Sekolah").
          Nama kosong dicetak sebagai titik-titik untuk diisi tangan. NIP/NTA boleh kosong.
        </p>
        <?php foreach ($signers as $i => $s): ?>
          <div class="sg-row">
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="sg_on_<?= $i ?>" name="sg_on[<?= $i ?>]" value="1"<?= (int) $s['on'] === 1 ? ' checked' : '' ?>>
              <label class="form-check-label fw-semibold" for="sg_on_<?= $i ?>">Aktifkan penandatangan <?= $i + 1 ?></label>
            </div>
            <div class="row g-2">
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_pre_<?= $i ?>">Teks di atas (opsional)</label>
                <input type="text" class="form-control form-control-sm" id="sg_pre_<?= $i ?>" name="sg_pre[<?= $i ?>]" maxlength="40" value="<?= e($s['pre']) ?>" placeholder="mis. Mengetahui,">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_role_<?= $i ?>">Sebagai (jabatan)</label>
                <input type="text" class="form-control form-control-sm" id="sg_role_<?= $i ?>" name="sg_role[<?= $i ?>]" maxlength="60" value="<?= e($s['role']) ?>" placeholder="mis. Ketua Panitia / Pembina">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_name_<?= $i ?>">Nama</label>
                <input type="text" class="form-control form-control-sm" id="sg_name_<?= $i ?>" name="sg_name[<?= $i ?>]" maxlength="100" value="<?= e($s['name']) ?>" placeholder="Nama lengkap dan gelar">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_idn_<?= $i ?>">NIP / NTA (opsional)</label>
                <div class="input-group input-group-sm">
                  <select class="form-select" name="sg_idt[<?= $i ?>]" aria-label="Jenis nomor">
                    <option value="NIP"<?= $s['idt'] === 'NIP' ? ' selected' : '' ?>>NIP</option>
                    <option value="NTA"<?= $s['idt'] === 'NTA' ? ' selected' : '' ?>>NTA</option>
                  </select>
                  <input type="text" class="form-control" id="sg_idn_<?= $i ?>" name="sg_idn[<?= $i ?>]" maxlength="40" value="<?= e($s['idn']) ?>" placeholder="Nomor">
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

# ---- Hak akses: pengaturan Berita Acara hanya Super Admin ----
Patch-File 'routes\web.php' @'
    ['GET',  '/minutes-setting',        'MinutesSettingController@index', ['auth', 'role:super_admin,admin']],
    ['POST', '/minutes-setting',        'MinutesSettingController@save',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/minutes-logo/{name}',    'MinutesSettingController@logo',  ['auth', 'role:super_admin,admin']],
'@ @'
    ['GET',  '/minutes-setting',        'MinutesSettingController@index', ['auth', 'role:super_admin']],          // NESTA-FASE37: hanya Super Admin
    ['POST', '/minutes-setting',        'MinutesSettingController@save',  ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/minutes-logo/{name}',    'MinutesSettingController@logo',  ['auth', 'role:super_admin']],
'@

Patch-File 'app\Views\reports\index.php' @'
  <?php if (in_array($role, ['super_admin', 'admin'], true)): ?>
    <a class="btn btn-sm btn-outline-light my-2" href="<?= e(url('/minutes-setting')) ?>">
'@ @'
  <?php if ($role === 'super_admin'): // NESTA-FASE37 ?>
    <a class="btn btn-sm btn-outline-light my-2" href="<?= e(url('/minutes-setting')) ?>">
'@

# ---- Menu atas Super Admin: Pengaturan > Berita Acara ----
Patch-File 'app\Views\layouts\main.php' @'
    ['/ekskul-tema',     'Tema Ekskul',          'palette',    ['super_admin']],
'@ @'
    ['/ekskul-tema',     'Tema Ekskul',          'palette',    ['super_admin']],
    ['/minutes-setting', 'Berita Acara',         'file',       ['super_admin']],   // NESTA-FASE37
'@

Patch-File 'app\Views\layouts\main.php' @'
            'Pengaturan' => ['/appearance', '/backgrounds', '/ekskul-tema', '/banners', '/system', '/backup'],
'@ @'
            'Pengaturan' => ['/appearance', '/backgrounds', '/ekskul-tema', '/minutes-setting', '/banners', '/system', '/backup'],
'@

# =====================================================================
# 3. Periksa sintaks PHP
# =====================================================================
if ($PhpPath -eq '') {
    $cmd = Get-Command php -ErrorAction SilentlyContinue
    if ($cmd) { $PhpPath = $cmd.Source }
}
if ($PhpPath -ne '' -and (Test-Path $PhpPath)) {
    Write-Host "3) Periksa sintaks PHP" -ForegroundColor Cyan
    foreach ($f in @('app\Services\MinutesSettings.php', 'app\Services\MinutesService.php', 'app\Controllers\MinutesSettingController.php',
                     'app\Views\minutes\settings.php', 'app\Views\layouts\main.php', 'app\Views\reports\index.php', 'routes\web.php', 'app\Views\arena\show.php')) {
        $out = & $PhpPath -l (Join-Path $Root $f) 2>&1
        if ($LASTEXITCODE -ne 0) { [void]$Warn.Add("Sintaks PHP salah: $f -> $out"); Write-Host "  [ERROR] $f" -ForegroundColor Red }
        else { Write-Host "  [OK] $f" -ForegroundColor Green }
    }
} else {
    Write-Host "3) Lewati periksa sintaks (php.exe tidak ditemukan; isi -PhpPath)" -ForegroundColor Yellow
}

Write-Host ""
if ($Warn.Count -gt 0) {
    Write-Host "SELESAI DENGAN PERINGATAN:" -ForegroundColor Yellow
    $Warn | ForEach-Object { Write-Host " - $_" -ForegroundColor Yellow }
} else {
    Write-Host "FASE 37 SELESAI tanpa masalah." -ForegroundColor Green
}
Write-Host "Cadangan file lama: storage\cache\backup-fase37"
Write-Host "Tekan Ctrl+F5 di browser agar CSS/JS baru terbaca."
