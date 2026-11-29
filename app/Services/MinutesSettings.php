<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Services;

/**
 * Pengaturan Berita Acara (Fase 37):
 *  - judul di tengah kop (boleh beberapa baris) dan nomor surat (opsional)
 *  - kalimat pembuka / deskripsi
 *  - logo kiri dan kanan
 *  - hingga 6 penandatangan
 */
final class MinutesSettings
{
    private static ?array $cache = null;

    public const TEXT = [
        'title'  => 'minutes_title',
        'desc'   => 'minutes_desc',
        'number' => 'minutes_number',
        'org' => 'minutes_org',
        'school' => 'minutes_school',
        'period' => 'minutes_period',
        'address' => 'minutes_address',
        'extra' => 'minutes_extra',
        'align' => 'minutes_align',
        'border' => 'minutes_border',
        'font_size' => 'minutes_font_size',
        'line_gap' => 'minutes_line_gap',
        'margin' => 'minutes_margin',
        'doc_title' => 'minutes_doc_title',
        'closing' => 'minutes_closing',
        'place' => 'minutes_place',
        'document_date' => 'minutes_document_date',
        'note' => 'minutes_note',
    ];
    public const MAX = [
        'title' => 160, 'desc' => 1500, 'number' => 60, 'org' => 160, 'school' => 160,
        'period' => 100, 'address' => 240, 'extra' => 240, 'align' => 10, 'border' => 10,
        'font_size' => 2, 'line_gap' => 2, 'margin' => 2, 'doc_title' => 160,
        'closing' => 500, 'place' => 120, 'document_date' => 10, 'note' => 1000,
    ];
    public const LABEL = [
        'title' => 'Judul kegiatan / pemilihan', 'desc' => 'Paragraf pembuka', 'number' => 'Nomor surat',
        'org' => 'Nama organisasi / lembaga', 'school' => 'Nama sekolah / instansi',
        'period' => 'Periode / tahun', 'address' => 'Alamat / sekretariat',
        'extra' => 'Baris informasi tambahan', 'align' => 'Rata teks kop',
        'border' => 'Garis pembatas', 'font_size' => 'Ukuran huruf kop',
        'line_gap' => 'Jarak antarbaris kop', 'margin' => 'Margin halaman',
        'doc_title' => 'Judul dokumen', 'closing' => 'Kalimat penutup',
        'place' => 'Tempat', 'document_date' => 'Tanggal dokumen', 'note' => 'Catatan tambahan',
    ];
    public const LOGO  = ['logo_left' => 'minutes_logo_left', 'logo_right' => 'minutes_logo_right'];
    public const MAX_SIGNERS = 6;

    public const DEFAULT_TITLE = 'CALON PRATAMA PUTRA DAN PRATAMA PUTRI';
    public const DEFAULT_DOC_TITLE = 'BERITA ACARA HASIL PEMILIHAN';
    public const DEFAULT_DESC = 'Pada hari ini, {hari} tanggal {tanggal}, bertempat di {tempat}, telah dilaksanakan {judul} menggunakan sistem pemilihan digital ' . BrandService::APP_NAME . '. Berdasarkan data sistem, tercatat {jumlah_pemilih} pemilih terdaftar dan {jumlah_suara} pemilih telah menggunakan hak pilihnya ({partisipasi}%).';
    public const DEFAULT_CLOSING = 'Demikian Berita Acara ini dibuat dengan sebenar-benarnya untuk dipergunakan sebagaimana mestinya.';
    private const DOTS = '................................';

    public static function all(): array
    {
        if (self::$cache !== null) {
            return self::$cache;
        }
        $o = [];
        foreach (self::TEXT as $k => $key) {
            $o[$k] = SettingService::get($key, '');
        }
        if ($o['title'] === "BERITA ACARA PEMILIHAN\n{pemilihan}\n{sekolah}") {
            $o['title'] = self::DEFAULT_TITLE;
        }
        if ($o['desc'] === 'Pada hari ini {tanggal} telah dilaksanakan {pemilihan} di {sekolah} secara elektronik melalui aplikasi ' . BrandService::APP_NAME . ', dengan hasil perhitungan suara sebagai berikut :') {
            $o['desc'] = self::DEFAULT_DESC;
        }
        $o['desc'] = str_ireplace('NESTA E-VOTING', BrandService::APP_NAME, $o['desc']);
        foreach (self::LOGO as $k => $key) {
            $v = SettingService::get($key, '');
            $o[$k] = CardAssetService::isValidName($v) ? $v : '';
        }
        $defaults = [
            'title' => self::DEFAULT_TITLE, 'desc' => self::DEFAULT_DESC, 'number' => '',
            'org' => '', 'school' => '', 'period' => '', 'address' => '', 'extra' => '',
            'align' => 'center', 'border' => 'double', 'font_size' => '12', 'line_gap' => '2',
            'margin' => '20', 'doc_title' => self::DEFAULT_DOC_TITLE, 'closing' => self::DEFAULT_CLOSING,
            'place' => '', 'document_date' => date('Y-m-d'), 'note' => '',
        ];
        foreach ($defaults as $k => $default) {
            if ($o[$k] === '') {
                $o[$k] = $default;
            }
        }
        $o['logo_left_show'] = SettingService::get('minutes_logo_left_show', '1') === '1';
        $o['logo_right_show'] = SettingService::get('minutes_logo_right_show', '1') === '1';
        $o['logo_left_width'] = self::boundedInt(SettingService::get('minutes_logo_left_width', '80'), 30, 200, 80);
        $o['logo_right_width'] = self::boundedInt(SettingService::get('minutes_logo_right_width', '80'), 30, 200, 80);
        foreach (['include_participation', 'include_categories', 'include_candidates', 'include_percentages', 'include_status', 'include_note'] as $key) {
            $o[$key] = SettingService::get('minutes_' . $key, '1') === '1';
        }
        foreach (['align' => ['center', 'left', 'right'], 'border' => ['double', 'single', 'none']] as $key => $allowed) {
            if (!in_array($o[$key], $allowed, true)) {
                $o[$key] = $defaults[$key];
            }
        }
        $o['font_size'] = (string) self::boundedInt($o['font_size'], 9, 20, 12);
        $o['line_gap'] = (string) self::boundedInt($o['line_gap'], 0, 20, 2);
        $o['margin'] = (string) self::boundedInt($o['margin'], 5, 40, 20);
        return self::$cache = $o;
    }

    public static function save(array $text, array $logos): void
    {
        foreach (self::TEXT as $k => $key) {
            SettingService::set($key, (string) ($text[$k] ?? ''));
        }
        foreach (self::LOGO as $k => $key) {
            SettingService::set($key, (string) ($logos[$k] ?? ''));
        }
        foreach (['logo_left_show', 'logo_right_show', 'logo_left_width', 'logo_right_width',
            'include_participation', 'include_categories', 'include_candidates', 'include_percentages',
            'include_status', 'include_note'] as $k) {
            $value = $text[$k] ?? null;
            if (str_ends_with($k, '_show') || str_starts_with($k, 'include_')) {
                SettingService::set('minutes_' . $k, !empty($value) ? '1' : '0');
            } else {
                SettingService::set('minutes_' . $k, (string) self::boundedInt((string) $value, 30, 200, 80));
            }
        }
        self::$cache = null;
    }

    public static function fill(string $s, array $e, array $data = []): string
    {
        $b   = BrandService::all();
        $m = self::all();
        $date = (string) ($data['date'] ?? $m['document_date']);
        $vars = [
            '{judul}' => $m['title'],
            '{hari}' => MinutesService::dayName($date),
            '{tanggal}' => MinutesService::tanggal($date, false),
            '{tempat}' => $m['place'],
            '{jumlah_pemilih}' => (string) ($data['total'] ?? 0),
            '{jumlah_suara}' => (string) ($data['voted'] ?? 0),
            '{partisipasi}' => (string) ($data['pct'] ?? 0),
        ];
        $out = strtr($s, [
            '{pemilihan}'     => \App\Models\Election::displayName($e),
            '{sekolah}'       => trim((string) $b['school_name']),
            '{kode}'          => (string) $e['election_code'],
            '{tanggal_angka}' => MinutesService::tanggal($date),
        ] + $vars);
        // SORA: ganti nama bergaya langka dengan huruf biasa agar tidak kotak-kotak di PDF
        $out = str_replace(BrandService::APP_NAME, BrandService::PDF_NAME, $out);
        return (string) preg_replace('/[ \t]{2,}/u', ' ', $out);
    }

    public static function titleLines(array $e): array
    {
        $m = self::all();
        $raw = implode("\n", array_filter([$m['org'], $m['school'], $m['title'], $m['period'], $m['address'], $m['extra']], static fn($v) => trim((string) $v) !== ''));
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
    public static function opening(array $e, array $data = []): string
    {
        return self::fill(self::all()['desc'], $e, $data);
    }

    public static function defaultSigners(): array
    {
        $b = BrandService::all();
        $r = static fn(int $on, string $role, string $name = '', string $pre = ''): array => [
            'on' => $on, 'pre' => $pre, 'role' => $role, 'name' => $name, 'idt' => 'NIP', 'idn' => '',
        ];
        return [
            $r(1, 'Ketua Panitia', (string) $b['committee_chair']) + ['org' => '', 'position' => 'left', 'signature' => ''],
            $r(1, 'Kepala Sekolah', (string) $b['principal_name']) + ['org' => '', 'position' => 'right', 'signature' => ''],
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
            'org' => $t($s['org'] ?? '', 120),
            'position' => in_array(($s['position'] ?? ''), ['left', 'center', 'right'], true) ? (string) $s['position'] : 'left',
            'signature' => CardAssetService::isValidName((string) ($s['signature'] ?? '')) ? (string) $s['signature'] : '',
        ];
    }

    public static function signers(): array
    {
        $raw = SettingService::get('minutes_signers', '');
        $a = json_decode($raw, true);
        if (!is_array($a)) {
            return self::defaultSigners();
        }
        if (!$a && trim($raw) === '') {
            return self::defaultSigners();
        }
        $out = [];
        foreach (array_slice($a, 0, self::MAX_SIGNERS) as $s) {
            if (is_array($s)) {
                $out[] = self::cleanSigner($s);
            }
        }
        return $out;
    }

    public static function saveSigners(array $rows): void
    {
        $out = [];
        foreach (array_slice($rows, 0, self::MAX_SIGNERS) as $s) {
            $c = self::cleanSigner($s);
            if ($c['role'] !== '' || $c['name'] !== '' || $c['on'] === 1 || $c['signature'] !== '') {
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

    public static function isSignature(string $name): bool
    {
        foreach (self::signers() as $s) {
            if ($s['signature'] === $name) {
                return true;
            }
        }
        return false;
    }

    public static function templates(): array
    {
        $data = json_decode(SettingService::get('minutes_templates', '[]'), true);
        return is_array($data) ? $data : [];
    }

    public static function saveTemplate(string $name): void
    {
        $templates = self::templates();
        $m = self::all();
        unset($m['title'], $m['document_date'], $m['place']);
        $templates[$name] = ['settings' => $m, 'signers' => self::signers()];
        SettingService::set('minutes_templates', (string) json_encode($templates, JSON_UNESCAPED_UNICODE));
    }

    public static function applyTemplate(string $name): bool
    {
        $template = self::templates()[$name] ?? null;
        if (!is_array($template) || !is_array($template['settings'] ?? null)) {
            return false;
        }
        $current = self::all();
        $text = $template['settings'];
        $text['title'] = $current['title'];
        $text['document_date'] = $current['document_date'];
        $text['place'] = $current['place'];
        self::save($text, [
            'logo_left' => $text['logo_left'] ?? '',
            'logo_right' => $text['logo_right'] ?? '',
        ]);
        if (is_array($template['signers'] ?? null)) {
            self::saveSigners($template['signers']);
        }
        return true;
    }

    private static function boundedInt(string $value, int $min, int $max, int $default): int
    {
        if (!preg_match('/^-?\d+$/', $value)) {
            return $default;
        }
        return max($min, min($max, (int) $value));
    }

    public static function logoUrl(string $name): ?string
    {
        if ($name === '' || !is_file(CardAssetService::path($name))) {
            return null;
        }
        return url('/minutes-logo/' . $name);
    }

    private static function embeddedImage(string $path, string $mime, int $maxWidth, int $maxHeight): string
    {
        $size = @getimagesize($path);
        if ($size === false || $size[0] < 1 || $size[1] < 1) {
            return '';
        }
        $scale = min($maxWidth / $size[0], $maxHeight / $size[1]);
        $width = max(1, (int) round($size[0] * $scale));
        $height = max(1, (int) round($size[1] * $scale));
        $bin = @file_get_contents($path);
        if ($bin === false) {
            return '';
        }
        return '<img src="data:' . $mime . ';base64,' . base64_encode($bin) . '" width="' . $width . '" height="' . $height
            . '" style="width:' . $width . 'px;height:' . $height . 'px;">';
    }

    private static function logoImg(string $name, int $width): string
    {
        if ($name === '' || !CardAssetService::isValidName($name)) {
            return '';
        }
        $p = CardAssetService::path($name);
        if (!is_file($p)) {
            return '';
        }
        $mime = str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg';
        return self::embeddedImage($p, $mime, max(30, min(200, $width)), 100);
    }

    /** Kop surat dengan isi dan tata letak sesuai pengaturan. */
    public static function kopHtml(array $e): string
    {
        $m = self::all();
        $b = BrandService::all();
        $leftName = $m['logo_left'] !== '' ? $m['logo_left'] : (string) $b['logo_school'];
        $rightName = $m['logo_right'] !== '' ? $m['logo_right'] : (string) $b['logo_app'];
        $left = $m['logo_left_show'] ? self::logoImg($leftName, (int) $m['logo_left_width']) : '';
        $right = $m['logo_right_show'] ? self::logoImg($rightName, (int) $m['logo_right_width']) : '';
        $sideWidth = max(
            $m['logo_left_show'] ? max(30, min(200, (int) $m['logo_left_width'])) : 0,
            $m['logo_right_show'] ? max(30, min(200, (int) $m['logo_right_width'])) : 0
        );

        $c = '';
        foreach (self::titleLines($e) as $line) {
            $c .= '<div class="kt">' . e($line) . '</div>';
        }
        $h = '<table class="kopt"><tr><td class="kopl" style="width:' . $sideWidth . 'px">' . $left
            . '</td><td class="kopc">' . $c . '</td><td class="kopr" style="width:' . $sideWidth . 'px">' . $right . '</td></tr></table>';
        $h .= match ($m['border']) {
            'single' => '<div class="kopline" style="border-top:1px solid #111;border-bottom:0;height:0"></div>',
            'none' => '<div style="height:10px"></div>',
            default => '<div class="kopline"></div>',
        };
        return $h;
    }

    public static function signHtml(string $city, string $date): string
    {
        $on = array_values(array_filter(self::signers(), static fn($s) => (int) $s['on'] === 1));
        $h  = '';
        if ($city !== '') {
            // Tempat dan tanggal: rata kanan. Kelas "place" (CSS di MinutesService) + gaya langsung sebagai pengaman.
            $h .= '<div class="place" style="text-align:right;">' . e($city) . ', ' . e(MinutesService::tanggal($date, false)) . '</div>';
        }
        if (!$on) {
            return $h;
        }
        $inner = static function (array $s): string {
            $x = '&nbsp;<br><b>' . e($s['role']) . '</b>';
            if ($s['org'] !== '') {
                $x .= '<br>' . e($s['org']);
            }
            if ($s['signature'] !== '' && is_file(CardAssetService::path($s['signature']))) {
                $x .= '<br>' . self::embeddedImage(CardAssetService::path($s['signature']), 'image/png', 140, 48);
            } else {
                $x .= '<br><br><br>';
            }
            $x .= '<br>'
                . ($s['name'] !== '' ? '<b><u>' . e($s['name']) . '</u></b>' : '(' . self::DOTS . ')');
            if ($s['idn'] !== '') {
                $x .= '<br>' . e($s['idt']) . '. ' . e($s['idn']);
            }
            return $x;
        };
        $h .= '<table class="sign">';
        $rows = [];
        foreach ($on as $signer) {
            $column = ['left' => 0, 'center' => 1, 'right' => 2][$signer['position']] ?? 0;
            $row = 0;
            while (isset($rows[$row][$column])) {
                $row++;
            }
            $rows[$row][$column] = $signer;
        }
        foreach ($rows as $row) {
            $h .= '<tr>';
            for ($column = 0; $column < 3; $column++) {
                $h .= '<td>' . (isset($row[$column]) ? $inner($row[$column]) : '&nbsp;') . '</td>';
            }
            $h .= '</tr>';
        }
        return $h . '</table>';
    }
}