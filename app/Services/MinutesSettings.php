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
    public const DEFAULT_DESC  = 'Pada hari ini {tanggal} telah dilaksanakan {pemilihan} di {sekolah} secara elektronik melalui aplikasi ' . BrandService::APP_NAME . ', dengan hasil perhitungan suara sebagai berikut :';
    private const DOTS = '................................';

    public static function all(): array
    {
        $o = [];
        foreach (self::TEXT as $k => $key) {
            $o[$k] = SettingService::get($key, '');
        }
        $o['desc'] = str_ireplace('NESTA E-VOTING', BrandService::APP_NAME, $o['desc']);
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