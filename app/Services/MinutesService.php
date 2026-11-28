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