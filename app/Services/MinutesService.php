<?php
// NESTA-FASE37
declare(strict_types=1);

namespace App\Services;

use App\Models\Election;

/**
 * Berita Acara pemilihan (PDF), gaya berita acara Pramuka (Fase 37).
 * Tersedia setelah pemilihan ditutup. Perolehan suara hanya dimuat jika hasil sudah dibuka Kepala Sekolah.
 */
final class MinutesService
{
    private const HARI  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
    private const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

    private const CSS = '@page{margin:40px 52px 56px 52px;}
body{font-family:"Times New Roman",Times,serif;font-size:11pt;color:#111;line-height:1.5;}
table{border-collapse:collapse;}
.kopt{width:100%;page-break-inside:avoid;} .kopl,.kopr{white-space:nowrap;vertical-align:middle;} .kopl{text-align:left;} .kopr{text-align:right;} .kopc{text-align:center;vertical-align:middle;}
.kt{font-size:12pt;font-weight:bold;line-height:16pt;}
.doc-title{text-align:center;font-size:14pt;font-weight:bold;margin:8px 0;}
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
table.sign td{width:33.333%;text-align:center;vertical-align:top;padding-top:12px;}
.seal{margin-top:16px;font-size:8pt;color:#555;}';

    public static function tanggal(?string $dt, bool $withDay = true): string
    {
        if (!$dt) {
            return '-';
        }
        $t = (int) strtotime($dt);
        $s = date('j', $t) . ' ' . self::BULAN[(int) date('n', $t) - 1] . ' ' . date('Y', $t);
        return $withDay ? self::HARI[(int) date('w', $t)] . ', ' . $s : $s;
    }

    public static function dayName(string $dt): string
    {
        $t = strtotime($dt);
        return $t === false ? '-' : self::HARI[(int) date('w', $t)];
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

        // SORA: berita acara hanya dibuat jika hasil sudah dibuka Kepala Sekolah
        if ((string) $e['status'] !== 'published') {
            throw new \RuntimeException('Berita acara hanya tersedia setelah hasil dibuka Kepala Sekolah.');
        }
        $eid      = (int) $e['id'];
        $pub      = (string) $e['status'] === 'published';
        $ov       = MonitorService::overview($eid);
        $b        = BrandService::all();
        $m        = MinutesSettings::all();
        $t        = $pub ? ResultService::tally($eid) : null;
        $city     = trim($m['place'] !== '' ? $m['place'] : (string) $b['school_city']);
        $date     = $m['document_date'];
        $total    = (int) $ov['total'];
        $voted    = (int) $ov['voted'];
        $notVoted = max(0, $total - $voted);
        $data = ['date' => $date, 'total' => $total, 'voted' => $voted, 'pct' => $total > 0 ? round($voted / $total * 100, 1) : 0];

        // Kop dan kalimat pembuka (diatur di menu Atur Berita Acara)
        $h  = MinutesSettings::kopHtml($e);
        $h .= '<div class="doc-title">' . e(mb_strtoupper($m['doc_title'])) . '</div>';
        if ($m['number'] !== '') {
            $h .= '<div class="nomor">Nomor: ' . e($m['number']) . '</div>';
        }
        $h .= '<p>' . nl2br(e(MinutesSettings::opening($e, $data))) . '</p>';

        // Perolehan suara per kategori
        $validTxt   = [];
        $invalidTxt = [];
        $adaSeri    = false;
        if ($t === null) {
            if ($m['include_status']) {
                $h .= '<div class="box">Status pemilihan: ' . e(Election::statusLabel((string) $e['status'])) . '. Hasil pemungutan suara belum dibuka dan masih tersegel.</div>';
            }
        } else {
            $multi = count($t['categories']) > 1;
            foreach ($t['categories'] as $c) {
                $valid   = (int) $c['total'];
                if (!empty($c['tie']) && $valid > 0) {
                    $adaSeri = true;
                }
                $invalid = max(0, $voted - $valid);
                $validTxt[]   = $valid . ($multi ? ' (' . $c['name'] . ')' : '');
                $invalidTxt[] = $invalid . ($multi ? ' (' . $c['name'] . ')' : '');

                $opts = $c['options'];
                usort($opts, static fn($x, $y) => $x['number'] <=> $y['number']);
                if ($m['include_categories']) {
                    $h .= '<div class="cat">' . e((string) $c['name']) . '</div>' . self::kv([['Jumlah suara kategori', $valid]]);
                }
                if ($m['include_candidates']) {
                    if (!$m['include_categories']) {   // judul kategori sudah tercetak di blok atas bila opsi itu aktif
                        $h .= '<div class="cat">' . e((string) $c['name']) . '</div>';
                    }
                    $h .= '<table class="list">';
                    foreach ($opts as $o) {
                        $h .= '<tr><td class="b">&#8226;</td><td>No. ' . (int) $o['number'] . ' &nbsp;' . e((string) $o['name'])
                            . '</td><td class="v">: ' . (int) $o['votes'] . '</td>';
                        if ($m['include_percentages']) {
                            $h .= '<td class="v">' . number_format((float) $o['pct'], 1) . '%</td>';
                        }
                        $h .= '</tr>';
                    }
                    $h .= '</table>';
                }
            }
        }

        // Rincian jumlah
        if ($m['include_participation']) {
            $rows = [
                ['Jumlah seluruh pemilih', $total . ' orang'],
                ['Menggunakan hak pilih', $voted . ' orang'],
            ];
            if ($t !== null && $m['include_categories']) {
                $rows[] = ['Suara sah', implode(', ', $validTxt)];
                $rows[] = ['Suara tidak sah', implode(', ', $invalidTxt)];
            }
            $rows[] = ['Tidak memilih', $notVoted . ' orang'];
            $rows[] = ['Tingkat partisipasi', number_format((float) $data['pct'], 1) . '%'];
            $h .= '<div class="cat">Jumlah pemilih dan partisipasi</div>' . self::kv($rows);
        }

        // Yang terpilih
        if ($t !== null && $m['include_candidates']) {
            $h .= '<div class="cat">Yang Terpilih</div>';
            foreach ($t['categories'] as $c) {
                if ((int) $c['total'] === 0) {
                    $w = 'Belum ada (tidak ada suara masuk)';
                } elseif ($c['tie']) {
                    $w = 'SERI: ' . mb_strtoupper(implode(' / ', $c['winner_names']));
                } else {
                    $w = mb_strtoupper((string) ($c['winner_names'][0] ?? '-'));
                }
                $h .= '<div class="sub">' . e((string) $c['name']) . '</div>'
                    . '<table class="list"><tr><td class="b">&#8226;</td><td><b>' . e($w) . '</b></td></tr></table>';
            }
        }

        if ($m['include_status'] && $pub) {
            $h .= '<div class="box">Status pemilihan: ' . e(Election::statusLabel((string) $e['status'])) . '. Pemeriksaan data: '
                . ($ov['consistent'] ? 'sesuai' : 'perlu diperiksa') . '.'
                . ($adaSeri ? ' Terdapat hasil SERI, pemenang belum ditetapkan dan menunggu keputusan panitia.' : '') . '</div>';
        }
        if ($m['include_note'] && trim($m['note']) !== '') {
            $h .= '<div class="cat">Catatan tambahan</div><p>' . nl2br(e($m['note'])) . '</p>';
        }
        $h .= '<p style="margin-top:14px">' . e($m['closing']) . '</p>';

        // Tanda tangan
        $h .= MinutesSettings::signHtml($city, $date);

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

        return self::render(self::wrap($h, $m));
    }

    private static function wrap(string $body, ?array $settings = null): string
    {
        $m = $settings ?? MinutesSettings::all();
        $align = ['center' => 'center', 'left' => 'left', 'right' => 'right'][$m['align']] ?? 'center';
        $margin = (int) $m['margin'];
        $font = (int) $m['font_size'];
        if ($font < 6) {
            $font = 12;   // jaga-jaga bila pengaturan kosong/0
        }
        $gap = (int) $m['line_gap'];
        $lineH = round($font + $gap * 0.75, 1);   // jarak antarbaris dalam pt (1px = 0,75pt)
        $css = '@page{margin:' . $margin . 'mm;} .kt{text-align:' . $align . ';font-size:' . $font . 'pt;line-height:' . $lineH . 'pt;}';
        return '<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . self::CSS . $css . '</style></head><body>' . $body . '</body></html>';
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
        $o->setDefaultFont('Times');
        $o->setTempDir(base_path('storage/cache'));

        $d = new \Dompdf\Dompdf($o);
        $d->setPaper('A4', 'portrait');
        $d->loadHtml($html, 'UTF-8');
        $d->render();

        try {
            $font = $d->getFontMetrics()->getFont('DejaVu Sans');
            if ($font !== null) {
                $d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
                $d->getCanvas()->page_text(62, 822, "\u{00A9} " . BrandService::PDF_FOOTER, $font, 8, [0.4, 0.4, 0.4]);
                // SORA: favicon di kiri tanda (c), dipasang di setiap halaman
                $icon = base_path('public/assets/images/sora.png');
                if (is_file($icon)) {
                    $d->getCanvas()->page_script(function ($pageNumber, $pageCount, $canvas) use ($icon) {
                        $canvas->image($icon, 48, 812, 11, 11);
                    });
                }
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