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
        $sql = "SELECT e.id, e.election_code, e.election_name, e.is_demo, e.status, e.start_at, e.end_at,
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
        $h = '<div class="kop">' . \App\Services\BrandService::pdfLogos();
        if ($school !== '') {
            $h .= '<div class="school">' . e(mb_strtoupper($school)) . '</div>';
        }
        $h .= '<div class="title">' . e($title) . '</div>';
        $h .= '<div>' . e(\App\Models\Election::displayName($e)) . ' <span class="muted">(' . e((string) $e['election_code']) . ')</span></div>';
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
                $d->getCanvas()->page_text(40, 822, "\u{00A9} " . \App\Services\BrandService::FOOTER, $font, 8, [0.4, 0.4, 0.4]);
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

        $h .= '<h2>Daftar pemilih</h2><table class="t"><thead><tr><th class="c" width="6%">No.</th><th width="18%">NISN/NIP</th><th>Nama</th><th width="16%">Kelas</th><th width="18%">Status</th></tr></thead><tbody>';
        $n = 0;
        foreach (self::voterRows($eid) as $r) {
            $n++;
            $h .= '<tr><td class="c">' . $n . '</td><td>' . e((string) ($r['student_number'] ?? '-')) . '</td><td>' . e((string) $r['full_name'])
                . '</td><td>' . e((string) ($r['class_name'] ?? '')) . '</td><td>' . e(self::voterStatus($r)) . '</td></tr>';
        }
        $h .= '</tbody></table>';
        $h .= '<div class="note">' . ((int) ($e['is_demo'] ?? 0) === 1
            ? 'Partisipasi pada pemilihan DEMO dihasilkan oleh sistem acak; tidak ada suara nyata yang diberikan melalui QR.'
            : 'Laporan ini hanya mencatat apakah seseorang sudah menggunakan hak pilihnya. Sistem tidak menyimpan dan tidak menampilkan siapa memilih siapa.') . '</div>';

        return self::pdf(self::wrap($h));
    }

    public static function resultsPdf(array $e): string
    {
        $eid    = (int) $e['id'];
        $t      = ResultService::tally($eid);
        $ov     = MonitorService::overview($eid);
        $opened = ResultService::openedAt($eid);

        $h  = self::kop((int) ($e['is_demo'] ?? 0) === 1 ? 'LAPORAN HASIL PEMILIHAN DEMO' : 'LAPORAN HASIL PEMILIHAN', $e);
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
        $h .= '<div class="note">' . ((int) ($e['is_demo'] ?? 0) === 1
            ? 'Laporan ini berisi suara acak DEMO, bukan hasil pemungutan suara sebenarnya.'
            : 'Suara bersifat rahasia. Sistem tidak menyimpan identitas pemilih pada data suara.') . '</div>';

        return self::pdf(self::wrap($h));
    }

    /** NESTA-FASE41 - Rekap kehadiran + hasil (hasil hanya jika sudah "published"). */
    public static function recapPdf(array $e): string
    {
        $recap  = AttendanceService::recap($e);
        $school = AttendanceService::school();
        $ov     = $recap['overview'];
        $t      = $recap['tally'];
        $demo   = (int) ($e['is_demo'] ?? 0) === 1;

        $logo = '';
        $lf   = base_path('public/assets/images/sora.png');
        if (is_file($lf)) {
            $logo = '<img src="data:image/png;base64,' . base64_encode((string) file_get_contents($lf)) . '" width="52" height="52">';
        }
        $bar = static function (float $pct, bool $win = false): string {
            $w = max(0.5, min(100.0, $pct));
            return '<div class="barbg"><div class="' . ($win ? 'bar win' : 'bar') . '" style="width:' . $w . '%"></div></div>';
        };

        $h  = '<table width="100%" class="kop2"><tr><td width="60">' . $logo . '</td><td>';
        if ($school['name'] !== '') {
            $h .= '<div class="school">' . e(mb_strtoupper($school['name'])) . '</div>';
        }
        $h .= '<div class="title">REKAPITULASI ' . ($demo ? 'HASIL PEMILIHAN DEMO' : 'HASIL PEMILIHAN') . '</div>'
            . '<div><b>' . e(\App\Models\Election::displayName($e)) . '</b> <span class="muted">(' . e((string) $e['election_code']) . ')</span></div>'
            . '<div class="muted">Jadwal: ' . e(AttendanceService::dateId((string) $e['start_at'])) . ' s/d ' . e(AttendanceService::dateId((string) $e['end_at']))
            . ' &middot; Status: ' . e((string) $ov['status_label']) . '</div></td></tr></table>';

        $h .= '<h2>I. Rekapitulasi Kehadiran Pemilih</h2><table class="t u"><thead><tr><th class="c" width="8%">NO</th><th class="c">URAIAN</th><th class="c" width="22%">JUMLAH</th></tr></thead><tbody>'
            . '<tr><td class="c">1</td><td>Jumlah seluruh pemilih terdaftar (aktif)</td><td class="c"><b>' . (int) $ov['active'] . '</b></td></tr>'
            . '<tr><td class="c">2</td><td>Jumlah pemilih yang hadir dan menggunakan hak pilih</td><td class="c"><b>' . (int) $ov['voted'] . '</b></td></tr>'
            . '<tr><td class="c">3</td><td>Jumlah pemilih yang tidak hadir</td><td class="c"><b>' . (int) $ov['not_voted'] . '</b></td></tr>'
            . '<tr><td class="c">4</td><td>Persentase kehadiran</td><td class="c"><b>' . e((string) $ov['pct']) . '%</b></td></tr></tbody></table>';

        $h .= '<h2>Kehadiran per Kelas / Status</h2><table class="t"><thead><tr><th>Kelas / Status</th><th class="r">Terdaftar</th><th class="r">Hadir</th><th class="r">Tidak hadir</th><th class="r">%</th><th width="30%">Grafik</th></tr></thead><tbody>';
        foreach ($ov['classes'] as $c) {
            $h .= '<tr><td>' . e((string) $c['name']) . '</td><td class="r">' . (int) $c['total'] . '</td><td class="r">' . (int) $c['voted']
                . '</td><td class="r">' . ((int) $c['total'] - (int) $c['voted']) . '</td><td class="r">' . e((string) $c['pct']) . '</td><td>' . $bar((float) $c['pct']) . '</td></tr>';
        }
        $h .= '</tbody></table>';

        $h .= '<h2>II. Rekapitulasi Hasil Pemilihan</h2>';
        if (!$recap['published'] || $t === null) {
            $h .= '<div class="box">Hasil pemilihan belum dibuka oleh Kepala Sekolah, sehingga perolehan suara belum ditampilkan.</div>';
        } else {
            $h .= '<div class="box">Hasil dibuka: <b>' . e(AttendanceService::dateId($recap['opened_at'])) . '</b> &middot; Pemilih yang memilih: <b>' . (int) $t['voted']
                . '</b> dari <b>' . (int) $t['active'] . '</b> pemilih aktif (<b>' . e((string) $t['pct']) . '%</b>)</div>';
            foreach ($t['categories'] as $c) {
                $h .= '<h2>' . e((string) $c['name']) . ' <span class="muted">(' . (int) $c['total'] . ' suara sah)</span></h2>';
                if ((int) $c['total'] === 0) {
                    $h .= '<div class="box">Belum ada suara masuk di kategori ini.</div>';
                } elseif ($c['tie']) {
                    $h .= '<div class="box"><b>SERI:</b> ' . e(implode(' / ', $c['winner_names'])) . '</div>';
                } else {
                    $h .= '<div class="box"><b>PEMENANG:</b> ' . e((string) $c['winner_names'][0]) . '</div>';
                }
                $h .= '<table class="t"><thead><tr><th class="c" width="8%">No.</th><th>Calon</th><th class="r" width="10%">Suara</th><th class="r" width="9%">%</th><th width="30%">Grafik</th></tr></thead><tbody>';
                foreach ($c['options'] as $o) {
                    $h .= '<tr class="' . ($o['winner'] ? 'win' : '') . '"><td class="c">' . (int) $o['number'] . '</td><td>' . e((string) $o['name'])
                        . '</td><td class="r">' . (int) $o['votes'] . '</td><td class="r">' . e((string) $o['pct']) . '</td><td>' . $bar((float) $o['pct'], (bool) $o['winner']) . '</td></tr>';
                }
                $h .= '</tbody></table>';
            }
        }

        $city = $school['city'] !== '' ? $school['city'] : '................................';
        $h .= '<table class="sign" width="100%"><tr>'
            . '<td>Mengetahui,<br>Kepala Sekolah<br><br><br><br><b>' . ($school['principal'] !== '' ? e($school['principal']) : '(................................)') . '</b></td>'
            . '<td>' . e($city) . ', ' . e(AttendanceService::dateId(date('Y-m-d'))) . '<br>Ketua Panitia Pemilihan<br><br><br><br><b>'
            . ($school['chair'] !== '' ? e($school['chair']) : '(................................)') . '</b></td></tr></table>';
        $h .= '<div class="note">' . ($demo
            ? 'Pemilihan DEMO: suara dihasilkan acak oleh sistem, bukan hasil pemungutan suara sebenarnya.'
            : 'Suara bersifat rahasia. Sistem tidak menyimpan identitas pemilih pada data suara.') . '</div>';

        $css = self::CSS . '.kop2{border-bottom:2px solid #1f4e94;margin-bottom:10px;} .kop2 .school{font-size:11px;font-weight:bold;letter-spacing:1px;color:#1f4e94;}'
            . '.kop2 .title{font-size:15px;font-weight:bold;margin-top:2px;} table.u td,table.u th{border:1px solid #444;} table.u th{background:#d9d9d9;color:#000;text-align:center;}'
            . '.bar.win{background:#16a34a;} tr.win td{background:#f4fbf7;font-weight:bold;} h2{page-break-after:avoid;}';
        return self::pdf('<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . $css . '</style></head><body>' . $h . '</body></html>');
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
        $ss->getProperties()->setCreator(BrandService::APP_NAME)->setTitle($title);
        $ss->getActiveSheet()->setTitle('Ringkasan');
        return $ss;
    }

    private static function infoRows(Worksheet $ws, array $e, array $pairs): int
    {
        $r = 1;
        self::cell($ws, 1, $r, \App\Models\Election::displayName($e), true);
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
            $rows[] = [$n, (string) ($r['student_number'] ?? '-'), (string) $r['full_name'], (string) ($r['class_name'] ?? ''), self::voterStatus($r)];
        }
        self::table($w3, 1, ['No.', 'NISN/NIP', 'Nama', 'Kelas', 'Status'], $rows);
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