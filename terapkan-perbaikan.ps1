$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path 'app\Services\MinutesService.php')) {
    Write-Host 'Jalankan skrip ini di folder project SORA (yang berisi folder app dan public).' -ForegroundColor Red
    exit 1
}

# Ganti teks persis. $pairs = daftar pasangan @(lama, baru)
function Edit-File([string]$rel, $pairs) {
    if (-not (Test-Path $rel)) { Write-Host "GAGAL  $rel (file tidak ada)" -ForegroundColor Red; return }
    $text = [System.IO.File]::ReadAllText((Resolve-Path $rel), [System.Text.Encoding]::UTF8)
    $crlf = $text.Contains("`r`n")
    $changed = $false
    foreach ($p in $pairs) {
        $old = $p[0] -replace "`r`n", "`n"
        $new = $p[1] -replace "`r`n", "`n"
        if ($crlf) { $old = $old -replace "`n", "`r`n"; $new = $new -replace "`n", "`r`n" }
        if ($text.Contains($old)) {
            $text = $text.Replace($old, $new); $changed = $true
            Write-Host "  OK     $rel : $($p[0].Substring(0, [Math]::Min(50, $p[0].Length)).Trim())..." -ForegroundColor Green
        } else {
            Write-Host "  LEWAT  $rel : tidak ditemukan / sudah diubah: $($p[0].Substring(0, [Math]::Min(50, $p[0].Length)).Trim())..." -ForegroundColor Yellow
        }
    }
    if ($changed) {
        if (-not (Test-Path "$rel.bak-sora")) { Copy-Item $rel "$rel.bak-sora" }
        [System.IO.File]::WriteAllText((Resolve-Path $rel), $text, $utf8)
    }
}

# Sisipkan teks setelah baris/blok yang cocok dengan pola regex (grup 1)
function Insert-After([string]$rel, [string]$pattern, [string]$add, [string]$marker) {
    $text = [System.IO.File]::ReadAllText((Resolve-Path $rel), [System.Text.Encoding]::UTF8)
    if ($text.Contains($marker)) { Write-Host "  LEWAT  $rel : sudah ada ($marker)" -ForegroundColor Yellow; return }
    $crlf = $text.Contains("`r`n")
    $add = $add -replace "`r`n", "`n"
    if ($crlf) { $add = $add -replace "`n", "`r`n" }
    $rx = New-Object System.Text.RegularExpressions.Regex($pattern)
    if (-not $rx.IsMatch($text)) { Write-Host "  GAGAL  $rel : pola tidak ditemukan ($marker)" -ForegroundColor Red; return }
    $text = $rx.Replace($text, { param($m) $m.Groups[1].Value + $add }, 1)
    if (-not (Test-Path "$rel.bak-sora")) { Copy-Item $rel "$rel.bak-sora" }
    [System.IO.File]::WriteAllText((Resolve-Path $rel), $text, $utf8)
    Write-Host "  OK     $rel : disisipkan ($marker)" -ForegroundColor Green
}

# ---------------------------------------------------------------
# 1. BrandService.php : nama versi huruf biasa untuk PDF
# ---------------------------------------------------------------
Write-Host '1. BrandService.php'
$add1 = @'


    // SORA: versi huruf biasa khusus PDF (Dompdf tidak punya huruf langka)
    public const PDF_NAME   = 'SORA';
    public const PDF_FOOTER = 'SORA Developed by FS';
'@
Insert-After 'app\Services\BrandService.php' '(public const FOOTER = [^\r\n]*;)' $add1 'PDF_FOOTER'

# ---------------------------------------------------------------
# 2. MinutesSettings.php : ganti nama langka jadi SORA di teks PDF
# ---------------------------------------------------------------
Write-Host '2. MinutesSettings.php'
$old2 = @'
        return (string) preg_replace('/[ \t]{2,}/u', ' ', $out);
'@
$new2 = @'
        // SORA: ganti nama bergaya langka dengan huruf biasa agar tidak kotak-kotak di PDF
        $out = str_replace(BrandService::APP_NAME, BrandService::PDF_NAME, $out);
        return (string) preg_replace('/[ \t]{2,}/u', ' ', $out);
'@
Edit-File 'app\Services\MinutesSettings.php' @(,@($old2, $new2))

# ---------------------------------------------------------------
# 3. MinutesService.php : footer + favicon, font, pengaman status
# ---------------------------------------------------------------
Write-Host '3. MinutesService.php'
$oldFoot = '$d->getCanvas()->page_text(48, 822, "\u{00A9} " . BrandService::FOOTER, $font, 8, [0.4, 0.4, 0.4]);'
$newFoot = @'
$d->getCanvas()->page_text(62, 822, "\u{00A9} " . BrandService::PDF_FOOTER, $font, 8, [0.4, 0.4, 0.4]);
                // SORA: favicon di kiri tanda (c), dipasang di setiap halaman
                $icon = base_path('public/assets/images/sora.png');
                if (is_file($icon)) {
                    $d->getCanvas()->page_script(function ($pageNumber, $pageCount, $canvas) use ($icon) {
                        $canvas->image($icon, 48, 812, 11, 11);
                    });
                }
'@
Edit-File 'app\Services\MinutesService.php' @(
    ,@($oldFoot, $newFoot.TrimEnd())
    ,@('body{font-family:"DejaVu Serif",serif;font-size:11px;', 'body{font-family:"Times New Roman",Times,serif;font-size:11pt;')
    ,@('.doc-title{text-align:center;font-size:14px;', '.doc-title{text-align:center;font-size:14pt;')
    ,@('.seal{margin-top:16px;font-size:8.5px;', '.seal{margin-top:16px;font-size:8pt;')
    ,@("`$o->setDefaultFont('DejaVu Serif');", "`$o->setDefaultFont('Times');")
)
$guard = @'


        // SORA: berita acara hanya dibuat jika hasil sudah dibuka Kepala Sekolah
        if ((string) $e['status'] !== 'published') {
            throw new \RuntimeException('Berita acara hanya tersedia setelah hasil dibuka Kepala Sekolah.');
        }
'@
Insert-After 'app\Services\MinutesService.php' '(public static function pdf\(array \$e\): string\s*\{)' $guard 'hanya tersedia setelah hasil dibuka Kepala Sekolah'

# ---------------------------------------------------------------
# 4. MinutesController.php : unduh hanya jika published
# ---------------------------------------------------------------
Write-Host '4. MinutesController.php'
Edit-File 'app\Controllers\MinutesController.php' @(
    ,@("if (!in_array((string) `$e['status'], ['closed', 'published'], true)) {", "if ((string) `$e['status'] !== 'published') {")
    ,@("'Berita acara tersedia setelah pemilihan ditutup.'", "'Berita acara tersedia setelah hasil dibuka oleh Kepala Sekolah.'")
)

# ---------------------------------------------------------------
# 5. MinutesSettingController.php : daftar dan pratinjau hanya published
# ---------------------------------------------------------------
Write-Host '5. MinutesSettingController.php'
Edit-File 'app\Controllers\MinutesSettingController.php' @(
    ,@("if (!in_array((string) `$e['status'], ['closed', 'published'], true)) {", "if ((string) `$e['status'] !== 'published') {")
    ,@("'PDF Berita Acara tersedia setelah pemilihan ditutup.'", "'PDF Berita Acara tersedia setelah hasil dibuka oleh Kepala Sekolah.'")
    ,@("in_array((string) `$e['status'], ['closed', 'published'], true)", "(string) `$e['status'] === 'published'")
)

# ---------------------------------------------------------------
# 6. Tampilan (view)
# ---------------------------------------------------------------
Write-Host '6. reports\index.php'
Edit-File 'app\Views\reports\index.php' @(
    ,@("<?php if (in_array(`$r['status'], ['closed', 'published'], true)): ?>", "<?php if (`$r['status'] === 'published'): ?>")
    ,@('Setelah ditutup', 'Belum dibuka')
    ,@('Berita acara tersedia setelah pemilihan ditutup.', 'Berita acara juga tersedia setelah hasil dibuka oleh Kepala Sekolah.')
    ,@('Berita acara sebelum hasil dibuka hanya memuat pelaksanaan dan partisipasi (tanpa perolehan suara).', '')
)
Write-Host '7. minutes\settings.php'
Edit-File 'app\Views\minutes\settings.php' @(
    ,@('Belum ada pemilihan yang ditutup.', 'Belum ada pemilihan yang hasilnya dibuka.')
)

Write-Host ''
Write-Host 'Selesai. Cadangan file asli: *.bak-sora' -ForegroundColor Cyan