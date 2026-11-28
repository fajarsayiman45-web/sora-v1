<#
.SYNOPSIS
    NESTA E-VOTING - Fase 04B: Kategori dalam satu pemilihan (contoh: Pratama dan Pratami)

.DESCRIPTION
    Perbaikan atas Fase 04. Satu pemilihan sekarang punya beberapa KATEGORI.
    Setiap kategori punya jenis sendiri (perorangan / pasangan), nomor urut sendiri, dan calon sendiri.

    Yang dilakukan skrip ini:
      1. Mencadangkan database (mysqldump) ke storage\backups
      2. Menambah tabel election_categories dan kolom ballot_options.category_id
         (data lama otomatis dimasukkan ke kategori bernama "Utama")
      3. Menulis 3 file baru, mengganti 2 file, dan menambal 5 file lama (dicadangkan dulu)
      4. Memeriksa sintaks PHP dan menguji rute lewat Apache

    Aman dijalankan berulang kali.
    PENTING: setelah ini JANGAN jalankan ulang setup-fase04-pemilihan.ps1 (akan menimpa perbaikan ini).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase04b-kategori.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 04B' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames    = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN
# =====================================================================
function Pause-Ms { param([int]$Ms) if (-not $NoAnimation) { Start-Sleep -Milliseconds $Ms } }
function Write-Typing { param([string]$Text,[ConsoleColor]$Color='White',[int]$Delay=12)
    foreach ($c in $Text.ToCharArray()) { Write-Host $c -NoNewline -ForegroundColor $Color; Pause-Ms $Delay }
    Write-Host ''
}
function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }

function Show-Banner {
    Clear-Host
    $rows = @(
        ' _   _  _____  ____   _____     _    ',
        '| \ | || ____|/ ___| |_   _|   / \   ',
        '|  \| ||  _|  \___ \   | |    / _ \  ',
        '| |\  || |___  ___) |  | |   / ___ \ ',
        '|_| \_||_____||____/   |_|  /_/   \_\'
    )
    $colors = @('Cyan','Cyan','Blue','Magenta','Magenta')
    Write-Host ''
    for ($i = 0; $i -lt $rows.Count; $i++) { Write-Host ('    ' + $rows[$i]) -ForegroundColor $colors[$i]; Pause-Ms 90 }
    Write-Host ''
    Write-Host '    ' -NoNewline
    Write-Typing 'FASE 04B  |  Kategori dalam satu pemilihan' 'White' 14
    Write-Host ('    ' + ('=' * 52)) -ForegroundColor DarkGray
    Write-Host ''
}
function Draw-Bar { param([int]$Percent,[string]$Label='')
    $w = 30; $f = [int][math]::Floor($w * $Percent / 100)
    Write-Host "`r  [" -NoNewline -ForegroundColor DarkGray
    Write-Host ($BLOCK * $f) -NoNewline -ForegroundColor Cyan
    Write-Host ($SHADE * ($w - $f)) -NoNewline -ForegroundColor DarkGray
    Write-Host ('] {0,3}%  {1}' -f $Percent, $Label.PadRight(40)) -NoNewline -ForegroundColor White
}
function Move-Bar { param([int]$From,[int]$To,[string]$Label='')
    for ($p = $From; $p -lt $To; $p += 2) { Draw-Bar $p $Label; Pause-Ms 10 }
    Draw-Bar $To $Label; Write-Host ''
}
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}
function Show-Spin { param([string]$Text,[int]$Ms=700)
    if ($NoAnimation) { return }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($sw.ElapsedMilliseconds -lt $Ms) {
        Write-Host ("`r  {0} {1}   " -f $script:Frames[$i % $script:Frames.Count], $Text) -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds 80; $i++
    }
    Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline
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
function Mysql-Scalar { param([string]$Sql)
    $r = Invoke-Native $mysql ($my + @('-N','-B','-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
    return $r.Output.Trim()
}
function Mysql-Run { param([string]$Sql)
    $r = Invoke-Native $mysql ($my + @('-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase04b-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
}

# Menulis file utuh (baru atau mengganti file Fase 04 lama).
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        if (($old -notmatch 'NESTA-FASE04') -and -not $Force) {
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
    Pause-Ms 18
}

# Menambal sebagian isi file lama. Syarat: bagian lama ditemukan tepat 1 kali.
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch 'NESTA-FASE04') -and -not $Force) {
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
    Pause-Ms 18
}

# =====================================================================
#  FILE BARU
# =====================================================================

$F_CategoryModel = @'
<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Models;

/** Kategori dalam satu pemilihan (contoh: Pratama, Pratami). Tiap kategori punya jenis calon sendiri. */
final class Category
{
    public const TYPE_LABELS = [
        'individual' => 'Perorangan',
        'pair'       => 'Pasangan (Ketua dan Wakil)',
    ];

    public static function typeLabel(string $t): string
    {
        return self::TYPE_LABELS[$t] ?? $t;
    }

    public static function forElection(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT c.*, (SELECT COUNT(*) FROM ballot_options b WHERE b.category_id = c.id) AS option_count
             FROM election_categories c WHERE c.election_id = :e ORDER BY c.sort_order, c.id'
        );
        $st->execute(['e' => $electionId]);
        return $st->fetchAll();
    }

    public static function find(int $electionId, int $id): ?array
    {
        foreach (self::forElection($electionId) as $c) {
            if ((int) $c['id'] === $id) {
                return $c;
            }
        }
        return null;
    }

    public static function nameTaken(int $electionId, string $name, ?int $exceptId): bool
    {
        $st = db()->prepare('SELECT id FROM election_categories WHERE election_id = :e AND category_name = :n LIMIT 1');
        $st->execute(['e' => $electionId, 'n' => $name]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptId;
    }

    public static function create(int $electionId, string $name, string $type): int
    {
        $st = db()->prepare('SELECT COALESCE(MAX(sort_order), 0) + 1 FROM election_categories WHERE election_id = :e');
        $st->execute(['e' => $electionId]);
        $order = (int) $st->fetchColumn();

        $st = db()->prepare(
            'INSERT INTO election_categories (election_id, category_name, category_type, sort_order) VALUES (:e, :n, :t, :o)'
        );
        $st->execute(['e' => $electionId, 'n' => $name, 't' => $type, 'o' => $order]);
        return (int) db()->lastInsertId();
    }

    public static function update(int $id, string $name, string $type): void
    {
        $st = db()->prepare('UPDATE election_categories SET category_name = :n, category_type = :t WHERE id = :id');
        $st->execute(['n' => $name, 't' => $type, 'id' => $id]);
    }

    /** @return string[] nama berkas foto yang harus dihapus dari disk */
    public static function delete(int $electionId, int $id): array
    {
        $photos = Candidate::photosOfCategory($id);
        $st = db()->prepare('DELETE FROM election_categories WHERE id = :id AND election_id = :e');
        $st->execute(['id' => $id, 'e' => $electionId]);
        return $st->rowCount() === 1 ? $photos : [];
    }
}
'@

$F_CategoryController = @'
<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Category;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\UploadService;

final class CategoryController
{
    public function create(string $id): void
    {
        $e = $this->draftElection($id);
        View::render('categories/form', [
            'title'  => 'Tambah Kategori',
            'e'      => $e,
            'cat'    => null,
            'action' => '/elections/' . (int) $e['id'] . '/categories',
        ], 'main');
    }

    public function store(string $id): void
    {
        $e    = $this->draftElection($id);
        $eid  = (int) $e['id'];
        $name = Input::str('category_name');
        $type = Input::str('category_type');
        $_SESSION['_old'] = ['category_name' => $name, 'category_type' => $type];

        $errors = self::validate($eid, $name, $type, null);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/' . $eid . '/categories/create');
        }

        try {
            $cid = Category::create($eid, $name, $type);
        } catch (\Throwable $ex) {
            error_log('[category] ' . $ex->getMessage());
            flash('error', 'Kategori gagal disimpan. Coba lagi.');
            redirect('/elections/' . $eid . '/categories/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('category_created', 'category', (string) $cid, 'Menambah kategori ' . $name . ' di ' . $e['election_code']);
        flash('success', 'Kategori "' . $name . '" ditambahkan. Sekarang tambahkan calon di kategori ini.');
        redirect('/elections/' . $eid);
    }

    public function edit(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        View::render('categories/form', [
            'title'  => 'Ubah Kategori',
            'e'      => $e,
            'cat'    => $cat,
            'action' => '/elections/' . (int) $e['id'] . '/categories/' . (int) $cat['id'] . '/update',
        ], 'main');
    }

    public function update(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $eid  = (int) $e['id'];
        $name = Input::str('category_name');
        // Jenis hanya boleh diubah selama kategori belum punya calon.
        $type = (int) $cat['option_count'] > 0 ? (string) $cat['category_type'] : Input::str('category_type');
        $_SESSION['_old'] = ['category_name' => $name, 'category_type' => $type];

        $errors = self::validate($eid, $name, $type, (int) $cat['id']);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/' . $eid . '/categories/' . (int) $cat['id'] . '/edit');
        }

        Category::update((int) $cat['id'], $name, $type);
        unset($_SESSION['_old']);
        AuditService::log('category_updated', 'category', (string) $cat['id'], 'Mengubah kategori ' . $name . ' di ' . $e['election_code']);
        flash('success', 'Kategori diperbarui.');
        redirect('/elections/' . $eid);
    }

    public function destroy(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $photos = Category::delete((int) $e['id'], (int) $cat['id']);
        foreach ($photos as $p) {
            UploadService::delete((string) $p);
        }
        AuditService::log('category_deleted', 'category', (string) $cat['id'], 'Menghapus kategori ' . $cat['category_name'] . ' di ' . $e['election_code']);
        flash('success', 'Kategori "' . $cat['category_name'] . '" dihapus beserta calonnya.');
        redirect('/elections/' . (int) $e['id']);
    }

    // ------------------------------------------------------------------

    /** Kategori hanya boleh diubah saat pemilihan masih Draf. */
    private function draftElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if ($e['status'] !== 'draft') {
            flash('error', 'Kategori hanya dapat diubah saat pemilihan berstatus Draf. Kembalikan ke Draf lebih dulu bila perlu.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    /** @return array{0:array,1:array} */
    private function context(string $id, string $cid): array
    {
        $e   = $this->draftElection($id);
        $cat = ctype_digit($cid) ? Category::find((int) $e['id'], (int) $cid) : null;
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return [$e, $cat];
    }

    private static function validate(int $electionId, string $name, string $type, ?int $exceptId): array
    {
        $errors = [];
        $len = mb_strlen($name);
        if ($len < 2 || $len > 80) {
            $errors[] = 'Nama kategori 2-80 karakter.';
        }
        if (!isset(Category::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis calon tidak valid.';
        }
        if (!$errors && Category::nameTaken($electionId, $name, $exceptId)) {
            $errors[] = 'Nama kategori sudah dipakai di pemilihan ini.';
        }
        return $errors;
    }
}
'@

$V_CategoryForm = @'
<?php // NESTA-FASE04B
$isEdit = $cat !== null;
$hasOld = !empty($_SESSION['_old']);
$nameVal    = $hasOld ? old('category_name') : (string) ($cat['category_name'] ?? '');
$typeVal    = $hasOld ? old('category_type') : (string) ($cat['category_type'] ?? 'individual');
$typeLocked = $isEdit && (int) $cat['option_count'] > 0;
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
    <h2 class="h3 mb-1"><?= $isEdit ? 'Ubah Kategori' : 'Tambah Kategori' ?></h2>
    <p class="text-secondary">
      Kategori adalah "bagian" dari satu pemilihan, misalnya <strong>Pratama</strong> dan <strong>Pratami</strong>.
      Pemilih memilih satu calon di setiap kategori.
    </p>

    <form method="post" action="<?= e(url($action)) ?>" novalidate>
      <?= csrf_field() ?>
      <div class="glass p-4 mb-3">
        <div class="mb-3">
          <label for="category_name" class="form-label">Nama kategori</label>
          <input type="text" class="form-control" id="category_name" name="category_name" maxlength="80"
                 value="<?= e($nameVal) ?>" required autofocus>
          <div class="form-text">Contoh: Ketua Dewan Penegak Pratama</div>
        </div>
        <div>
          <label for="category_type" class="form-label">Jenis calon</label>
          <select class="form-select" id="category_type" name="category_type"<?= $typeLocked ? ' disabled' : '' ?>>
            <?php foreach (\App\Models\Category::TYPE_LABELS as $code => $label): ?>
              <option value="<?= e($code) ?>"<?= $typeVal === $code ? ' selected' : '' ?>><?= e($label) ?></option>
            <?php endforeach; ?>
          </select>
          <?php if ($typeLocked): ?>
            <div class="form-text">Jenis tidak bisa diubah karena kategori ini sudah punya calon.</div>
          <?php endif; ?>
        </div>
      </div>
      <div class="d-flex gap-2">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Kategori</button>
        <a class="btn btn-outline-light" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">Batal</a>
      </div>
    </form>
  </div>
</div>
'@

# =====================================================================
#  FILE YANG DIGANTI UTUH
# =====================================================================

$F_CandidateModel = @'
<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Models;

/**
 * Pilihan di surat suara (ballot_options) beserta anggotanya (candidate_members).
 * Sejak Fase 04B setiap pilihan milik satu kategori (election_categories).
 */
final class Candidate
{
    public static function positionsFor(string $categoryType): array
    {
        return $categoryType === 'pair' ? ['ketua', 'wakil'] : ['calon_tunggal'];
    }

    public static function positionLabel(string $p): string
    {
        return ['ketua' => 'Ketua', 'wakil' => 'Wakil', 'calon_tunggal' => 'Calon'][$p] ?? $p;
    }

    /** Semua pilihan satu pemilihan (semua kategori), lengkap dengan anggota (members, kunci = posisi). */
    public static function options(int $electionId): array
    {
        $st = db()->prepare('SELECT * FROM ballot_options WHERE election_id = :e ORDER BY ballot_number, id');
        $st->execute(['e' => $electionId]);
        $opts = $st->fetchAll();

        $st = db()->prepare(
            'SELECT m.* FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e ORDER BY m.id'
        );
        $st->execute(['e' => $electionId]);
        $byOption = [];
        foreach ($st->fetchAll() as $m) {
            $byOption[(int) $m['ballot_option_id']][(string) $m['position']] = $m;
        }
        foreach ($opts as &$o) {
            $o['members'] = $byOption[(int) $o['id']] ?? [];
        }
        unset($o);
        return $opts;
    }

    public static function findOption(int $electionId, int $optionId): ?array
    {
        foreach (self::options($electionId) as $o) {
            if ((int) $o['id'] === $optionId) {
                return $o;
            }
        }
        return null;
    }

    /** Nomor urut berikutnya DI DALAM satu kategori. */
    public static function nextNumber(int $categoryId): int
    {
        $st = db()->prepare('SELECT COALESCE(MAX(ballot_number), 0) + 1 FROM ballot_options WHERE category_id = :c');
        $st->execute(['c' => $categoryId]);
        return (int) $st->fetchColumn();
    }

    public static function numberTaken(int $categoryId, int $number, ?int $exceptOptionId): bool
    {
        $st = db()->prepare('SELECT id FROM ballot_options WHERE category_id = :c AND ballot_number = :n LIMIT 1');
        $st->execute(['c' => $categoryId, 'n' => $number]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptOptionId;
    }

    /** Nama pilihan dibuat otomatis dari nama anggotanya. */
    public static function optionName(array $members): string
    {
        $names = [];
        foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
            if (!empty($members[$pos]['full_name'])) {
                $names[] = (string) $members[$pos]['full_name'];
            }
        }
        return mb_substr(implode(' & ', $names), 0, 150);
    }

    /** @param array<string,array{full_name:string,class_name:?string,biography:?string,photo:?string}> $members */
    public static function createOption(int $electionId, int $categoryId, int $number, ?string $vision, ?string $mission, array $members): int
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'INSERT INTO ballot_options (election_id, category_id, ballot_number, option_name, vision, mission, is_active)
                 VALUES (:e, :c, :n, :name, :v, :m, 1)'
            );
            $st->execute([
                'e' => $electionId, 'c' => $categoryId, 'n' => $number,
                'name' => self::optionName($members), 'v' => $vision, 'm' => $mission,
            ]);
            $optionId = (int) $pdo->lastInsertId();
            foreach ($members as $pos => $m) {
                self::insertMember($optionId, (string) $pos, $m);
            }
            $pdo->commit();
            return $optionId;
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function updateOption(int $optionId, int $number, ?string $vision, ?string $mission, array $members): void
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'UPDATE ballot_options SET ballot_number = :n, option_name = :name, vision = :v, mission = :m WHERE id = :id'
            );
            $st->execute(['n' => $number, 'name' => self::optionName($members), 'v' => $vision, 'm' => $mission, 'id' => $optionId]);

            foreach ($members as $pos => $m) {
                $q = $pdo->prepare('SELECT id FROM candidate_members WHERE ballot_option_id = :o AND position = :p LIMIT 1');
                $q->execute(['o' => $optionId, 'p' => $pos]);
                $mid = $q->fetchColumn();
                if ($mid === false) {
                    self::insertMember($optionId, (string) $pos, $m);
                } else {
                    $u = $pdo->prepare(
                        'UPDATE candidate_members SET full_name = :n, class_name = :c, biography = :b, photo = :ph WHERE id = :id'
                    );
                    $u->execute(['n' => $m['full_name'], 'c' => $m['class_name'], 'b' => $m['biography'], 'ph' => $m['photo'], 'id' => (int) $mid]);
                }
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    /** @return string[] nama berkas foto yang harus dihapus dari disk */
    public static function deleteOption(int $electionId, int $optionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.id = :o AND b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['o' => $optionId, 'e' => $electionId]);
        $photos = array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));

        $del = db()->prepare('DELETE FROM ballot_options WHERE id = :o AND election_id = :e');
        $del->execute(['o' => $optionId, 'e' => $electionId]);
        return $del->rowCount() === 1 ? $photos : [];
    }

    /** @return string[] semua foto calon dalam satu pemilihan */
    public static function photosOfElection(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['e' => $electionId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** @return string[] semua foto calon dalam satu kategori */
    public static function photosOfCategory(int $categoryId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.category_id = :c AND m.photo IS NOT NULL'
        );
        $st->execute(['c' => $categoryId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    private static function insertMember(int $optionId, string $pos, array $m): void
    {
        $st = db()->prepare(
            'INSERT INTO candidate_members (ballot_option_id, full_name, position, photo, class_name, biography)
             VALUES (:o, :n, :p, :ph, :c, :b)'
        );
        $st->execute(['o' => $optionId, 'n' => $m['full_name'], 'p' => $pos, 'ph' => $m['photo'], 'c' => $m['class_name'], 'b' => $m['biography']]);
    }
}
'@

$F_CandidateController = @'
<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Category;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\UploadService;

final class CandidateController
{
    public function create(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        View::render('candidates/form', [
            'title'     => 'Tambah Pilihan',
            'e'         => $e,
            'cat'       => $cat,
            'option'    => null,
            'positions' => Candidate::positionsFor((string) $cat['category_type']),
            'nextNo'    => Candidate::nextNumber((int) $cat['id']),
            'action'    => '/elections/' . (int) $e['id'] . '/categories/' . (int) $cat['id'] . '/options',
        ], 'main');
    }

    public function store(string $id, string $cid): void
    {
        [$e, $cat] = $this->context($id, $cid);
        $eid   = (int) $e['id'];
        $catId = (int) $cat['id'];
        $back  = '/elections/' . $eid . '/categories/' . $catId . '/options/create';
        $positions = Candidate::positionsFor((string) $cat['category_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $this->readNumber($catId, null, $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, [], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            $oid = Candidate::createOption($eid, $catId, $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Pilihan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        unset($_SESSION['_old']);
        AuditService::log('option_created', 'ballot_option', (string) $oid, 'Menambah pilihan no. ' . $number . ' (' . $cat['category_name'] . ') di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' ditambahkan di kategori ' . $cat['category_name'] . '.');
        redirect('/elections/' . $eid);
    }

    public function edit(string $id, string $oid): void
    {
        $e   = $this->draftElection($id);
        $o   = $this->option($e, $oid);
        $cat = $this->categoryOf($e, $o);
        View::render('candidates/form', [
            'title'     => 'Ubah Pilihan',
            'e'         => $e,
            'cat'       => $cat,
            'option'    => $o,
            'positions' => Candidate::positionsFor((string) $cat['category_type']),
            'nextNo'    => (int) $o['ballot_number'],
            'action'    => '/elections/' . (int) $e['id'] . '/options/' . (int) $o['id'] . '/update',
        ], 'main');
    }

    public function update(string $id, string $oid): void
    {
        $e    = $this->draftElection($id);
        $o    = $this->option($e, $oid);
        $cat  = $this->categoryOf($e, $o);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/options/' . (int) $o['id'] . '/edit';
        $positions = Candidate::positionsFor((string) $cat['category_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $this->readNumber((int) $cat['id'], (int) $o['id'], $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, $o['members'], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            Candidate::updateOption((int) $o['id'], $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Perubahan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        self::dropFiles($oldFiles);   // foto lama dihapus hanya setelah data baru tersimpan
        unset($_SESSION['_old']);
        AuditService::log('option_updated', 'ballot_option', (string) $o['id'], 'Mengubah pilihan no. ' . $number . ' (' . $cat['category_name'] . ') di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' diperbarui.');
        redirect('/elections/' . $eid);
    }

    public function destroy(string $id, string $oid): void
    {
        $e = $this->draftElection($id);
        $o = $this->option($e, $oid);
        $photos = Candidate::deleteOption((int) $e['id'], (int) $o['id']);
        self::dropFiles($photos);
        AuditService::log('option_deleted', 'ballot_option', (string) $o['id'], 'Menghapus pilihan no. ' . $o['ballot_number'] . ' di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $o['ballot_number'] . ' dihapus.');
        redirect('/elections/' . (int) $e['id']);
    }

    // ------------------------------------------------------------------

    /** Calon hanya boleh diubah saat pemilihan masih Draf. */
    private function draftElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if ($e['status'] !== 'draft') {
            flash('error', 'Calon hanya dapat diubah saat pemilihan berstatus Draf. Kembalikan ke Draf lebih dulu bila perlu.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    /** @return array{0:array,1:array} pemilihan dan kategorinya */
    private function context(string $id, string $cid): array
    {
        $e   = $this->draftElection($id);
        $cat = ctype_digit($cid) ? Category::find((int) $e['id'], (int) $cid) : null;
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return [$e, $cat];
    }

    private function option(array $e, string $oid): array
    {
        $o = ctype_digit($oid) ? Candidate::findOption((int) $e['id'], (int) $oid) : null;
        if (!$o) {
            abort(404, 'Pilihan tidak ditemukan.');
        }
        return $o;
    }

    private function categoryOf(array $e, array $o): array
    {
        $cat = Category::find((int) $e['id'], (int) $o['category_id']);
        if (!$cat) {
            abort(404, 'Kategori tidak ditemukan.');
        }
        return $cat;
    }

    /** Nomor urut hanya perlu unik di dalam satu kategori. */
    private function readNumber(int $categoryId, ?int $exceptId, array &$errors): int
    {
        $raw = Input::str('ballot_number');
        if ($raw === '' || !ctype_digit($raw) || (int) $raw < 1 || (int) $raw > 99) {
            $errors[] = 'Nomor urut harus angka 1-99.';
            return 0;
        }
        $n = (int) $raw;
        if (Candidate::numberTaken($categoryId, $n, $exceptId)) {
            $errors[] = 'Nomor urut ' . $n . ' sudah dipakai pilihan lain di kategori ini.';
        }
        return $n;
    }

    /** @return array{0:?string,1:?string} */
    private function readText(array &$errors): array
    {
        $vision  = Input::str('vision');
        $mission = Input::str('mission');
        if (mb_strlen($vision) > 2000 || mb_strlen($mission) > 2000) {
            $errors[] = 'Visi dan misi masing-masing maksimal 2000 karakter.';
        }
        return [$vision !== '' ? $vision : null, $mission !== '' ? $mission : null];
    }

    /**
     * @param string[] $positions
     * @param array<string,array> $existing anggota yang sudah tersimpan (kunci = posisi)
     * @param string[] $newFiles foto baru yang tersimpan (dihapus bila ada kegagalan)
     * @param string[] $oldFiles foto lama yang digantikan (dihapus setelah berhasil)
     */
    private function readMembers(array $positions, array $existing, array &$errors, array &$newFiles, array &$oldFiles): array
    {
        $members = [];
        foreach ($positions as $pos) {
            $label = Candidate::positionLabel($pos);
            $name  = Input::nested('m_name', $pos);
            $class = Input::nested('m_class', $pos);
            $bio   = Input::nested('m_bio', $pos);

            $len = mb_strlen($name);
            if ($len < 3 || $len > 120) {
                $errors[] = 'Nama ' . $label . ' 3-120 karakter.';
            }
            if (mb_strlen($class) > 30) {
                $errors[] = 'Kelas ' . $label . ' maksimal 30 karakter.';
            }
            if (mb_strlen($bio) > 1000) {
                $errors[] = 'Biografi ' . $label . ' maksimal 1000 karakter.';
            }

            $photo = isset($existing[$pos]['photo']) ? (string) $existing[$pos]['photo'] : null;
            if ($photo !== null && Input::nestedFlag('m_remove', $pos)) {
                $oldFiles[] = $photo;
                $photo = null;
            }

            $upErr = null;
            $saved = UploadService::savePhoto(Input::file('m_photo', $pos), $upErr);
            if ($upErr !== null) {
                $errors[] = 'Foto ' . $label . ': ' . $upErr;
            } elseif ($saved !== null) {
                $newFiles[] = $saved;
                if ($photo !== null) {
                    $oldFiles[] = $photo;
                }
                $photo = $saved;
            }

            $members[$pos] = [
                'full_name'  => $name,
                'class_name' => $class !== '' ? $class : null,
                'biography'  => $bio !== '' ? $bio : null,
                'photo'      => $photo,
            ];
        }
        return $members;
    }

    private static function oldInput(array $positions): array
    {
        $old = [
            'ballot_number' => Input::str('ballot_number'),
            'vision'        => Input::str('vision'),
            'mission'       => Input::str('mission'),
        ];
        foreach ($positions as $pos) {
            $old['name_' . $pos]  = Input::nested('m_name', $pos);
            $old['class_' . $pos] = Input::nested('m_class', $pos);
            $old['bio_' . $pos]   = Input::nested('m_bio', $pos);
        }
        return $old;
    }

    private static function dropFiles(array $files): void
    {
        foreach ($files as $f) {
            UploadService::delete((string) $f);
        }
    }
}
'@

# =====================================================================
#  TAMBALAN (potongan kecil pada file lama)
# =====================================================================

# Election.php: daftar periksa kini per kategori
$P_ReadinessRegex = '(?s)    public static function readiness\(array \$e, array \$options\): array\n    \{.*\n    \}\n\}\s*$'
$P_ReadinessNew = @'
    public static function readiness(array $e, array $options): array
    {
        $cats  = Category::forElection((int) $e['id']);
        $items = [['Minimal 1 kategori pemilihan', count($cats) >= 1, count($cats) . ' kategori']];

        foreach ($cats as $c) {
            $active = array_values(array_filter(
                $options,
                static fn($o) => (int) $o['category_id'] === (int) $c['id'] && (int) $o['is_active'] === 1
            ));
            $needed   = Candidate::positionsFor((string) $c['category_type']);
            $complete = count($active) > 0;
            foreach ($active as $o) {
                foreach ($needed as $pos) {
                    if (empty($o['members'][$pos]['full_name'])) {
                        $complete = false;
                    }
                }
            }
            $items[] = ['Kategori "' . $c['category_name'] . '": minimal 2 pilihan', count($active) >= 2, count($active) . ' pilihan'];
            $items[] = ['Kategori "' . $c['category_name'] . '": data calon lengkap', $complete, $complete ? 'lengkap' : 'ada yang kurang'];
        }

        $start   = strtotime((string) $e['start_at']);
        $end     = strtotime((string) $e['end_at']);
        $items[] = ['Waktu selesai setelah waktu mulai', $start !== false && $end !== false && $end > $start, ''];

        $ok = true;
        foreach ($items as $it) {
            $ok = $ok && $it[1];
        }
        return ['items' => $items, 'ok' => $ok];
    }
}
'@

# ElectionController.php
$P_CtrlOldA = "'options'  => `$options,"
$P_CtrlNewA = "'options'  => `$options,`n            'categories' => \App\Models\Category::forElection((int) `$row['id']),"
$P_CtrlOldB = "flash('success', 'Pemilihan dibuat. Sekarang tambahkan calon di surat suara.');"
$P_CtrlNewB = "flash('success', 'Pemilihan dibuat. Sekarang tambahkan kategori (misalnya Pratama dan Pratami), lalu calon di tiap kategori.');"

# elections/_form.php: pilihan "Jenis calon" pindah ke kategori
$P_FormRegex = '(?s)[ \t]*<div class="mb-3">\s*<label for="election_type".*?(?=[ \t]*<div class="mb-3">\s*<label for="description")'
$P_FormNew = @'
    <input type="hidden" name="election_type" value="individual">
    <div class="form-text mb-3">Jenis calon (perorangan / pasangan) diatur per kategori setelah pemilihan dibuat.</div>

'@

# elections/index.php
$P_IdxOldTh = '<th>Jenis</th>'
$P_IdxNewTh = '<th>Kategori</th>'
$P_IdxOldTd = "<td><?= e(\App\Models\Election::typeLabel(`$r['election_type'])) ?></td>"
$P_IdxNewTd = "<td><?= count(\App\Models\Category::forElection((int) `$r['id'])) ?> kategori</td>"

# elections/show.php
$P_ShowOldHead = "<?= e(\App\Models\Election::typeLabel(`$e['election_type'])) ?> &middot;"
$P_ShowNewHead = "<?= count(`$categories) ?> kategori &middot;"
$P_ShowBlockRegex = '(?s)<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">\s*<h3 class="h5 mb-0">Surat suara.*?(?=<div class="glass p-4">\s*<h3 class="h5 mb-3">Pengaturan pembukaan hasil)'
$P_ShowBlockNew = @'
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <h3 class="h5 mb-0">Kategori dan surat suara (<?= count($categories) ?> kategori, <?= count($options) ?> pilihan)</h3>
  <?php if ($isDraft): ?>
    <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/categories/create')) ?>">+ Tambah Kategori</a>
  <?php endif; ?>
</div>
<?php if (!$isDraft): ?>
  <p class="small text-secondary">Kategori dan calon terkunci. Kembalikan pemilihan ke Draf bila perlu mengubahnya (hanya bisa dari status Terjadwal).</p>
<?php endif; ?>

<?php if (!$categories): ?>
  <div class="glass p-4 text-center text-secondary mb-4">Belum ada kategori. Klik "Tambah Kategori", misalnya "Pratama" dan "Pratami".</div>
<?php endif; ?>

<?php foreach ($categories as $c): ?>
  <?php
  $cid = (int) $c['id'];
  $catOptions = array_values(array_filter($options, static fn($o) => (int) $o['category_id'] === $cid));
  ?>
  <div class="glass p-3 p-md-4 mb-4">
    <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
      <div>
        <h4 class="h5 mb-0"><?= e($c['category_name']) ?></h4>
        <div class="small text-secondary"><?= e(\App\Models\Category::typeLabel($c['category_type'])) ?> &middot; <?= count($catOptions) ?> pilihan</div>
      </div>
      <?php if ($isDraft): ?>
        <div class="d-flex flex-wrap gap-2">
          <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/options/create')) ?>">+ Tambah Pilihan</a>
          <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/edit')) ?>">Ubah Kategori</a>
          <form method="post" action="<?= e(url('/elections/' . $id . '/categories/' . $cid . '/delete')) ?>"
                data-confirm="Hapus kategori ini beserta semua calonnya? Tindakan ini tidak dapat dibatalkan." class="m-0">
            <?= csrf_field() ?>
            <button type="submit" class="btn btn-sm btn-outline-danger">Hapus Kategori</button>
          </form>
        </div>
      <?php endif; ?>
    </div>

    <?php if (!$catOptions): ?>
      <div class="text-center text-secondary small py-3">Belum ada calon di kategori ini.</div>
    <?php endif; ?>

    <div class="row g-3">
      <?php foreach ($catOptions as $o): ?>
        <div class="col-lg-6">
          <div class="glass option-card h-100">
            <div class="d-flex justify-content-between align-items-start mb-3">
              <div class="d-flex align-items-center gap-3">
                <div class="ballot-no"><?= (int) $o['ballot_number'] ?></div>
                <div class="fw-semibold"><?= e($o['option_name']) ?></div>
              </div>
              <?php if ($isDraft): ?>
                <div class="d-flex gap-2">
                  <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/edit')) ?>">Ubah</a>
                  <form method="post" action="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/delete')) ?>"
                        data-confirm="Hapus pilihan nomor <?= (int) $o['ballot_number'] ?>?" class="m-0">
                    <?= csrf_field() ?>
                    <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
                  </form>
                </div>
              <?php endif; ?>
            </div>

            <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
              <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
              <div class="d-flex align-items-center gap-3 mb-2">
                <?php if (!empty($m['photo'])): ?>
                  <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" width="56" height="56">
                <?php else: ?>
                  <div class="avatar avatar-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
                <?php endif; ?>
                <div>
                  <div><?= e($m['full_name']) ?></div>
                  <div class="small text-secondary">
                    <?= e(\App\Models\Candidate::positionLabel($pos)) ?><?= !empty($m['class_name']) ? ' &middot; ' . e($m['class_name']) : '' ?>
                  </div>
                </div>
              </div>
            <?php endforeach; ?>

            <?php if (!empty($o['vision'])): ?>
              <div class="small mt-3"><span class="text-secondary">Visi:</span> <?= e(mb_strimwidth((string) $o['vision'], 0, 160, '...')) ?></div>
            <?php endif; ?>
            <?php if (!empty($o['mission'])): ?>
              <div class="small mt-1"><span class="text-secondary">Misi:</span> <?= e(mb_strimwidth((string) $o['mission'], 0, 160, '...')) ?></div>
            <?php endif; ?>
          </div>
        </div>
      <?php endforeach; ?>
    </div>
  </div>
<?php endforeach; ?>

'@

# candidates/form.php
$P_CfOldPair = "`$isPair = `$e['election_type'] === 'pair';"
$P_CfNewPair = "`$isPair = `$cat['category_type'] === 'pair';"
$P_CfOldH2   = "<?= `$isEdit ? 'Ubah Pilihan' : 'Tambah Pilihan' ?></h2>"
$P_CfNewH2   = "<?= `$isEdit ? 'Ubah Pilihan' : 'Tambah Pilihan' ?> <span class=`"text-secondary`">&middot; <?= e(`$cat['category_name']) ?></span></h2>"

# routes/web.php
$P_RouteRegexA = "\['GET',\s+'/elections/\{id\}/options/create'[^\n]*\n"
$P_RouteNewA = @'
['GET',  '/elections/{id}/categories/create',                'CategoryController@create',  ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/categories',                       'CategoryController@store',   ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/categories/{cid}/edit',            'CategoryController@edit',    ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/categories/{cid}/update',          'CategoryController@update',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/categories/{cid}/delete',          'CategoryController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/categories/{cid}/options/create',  'CandidateController@create', ['auth', 'role:super_admin,admin']],

'@
$P_RouteRegexB = "\['POST',\s+'/elections/\{id\}/options',[^\n]*\n"
$P_RouteNewB = @'
['POST', '/elections/{id}/categories/{cid}/options',         'CandidateController@store',  ['auth', 'role:super_admin,admin', 'csrf']],

'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 04'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 04...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Models\Election.php','app\Models\Candidate.php','app\Controllers\ElectionController.php','app\Controllers\CandidateController.php','app\Views\elections\show.php','app\Views\elections\_form.php','app\Views\elections\index.php','app\Views\candidates\form.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 04 belum lengkap.'); throw ('File Fase 04 hilang: ' + $need) }
    }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan. Skrip ini wajib mengubah database.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT COUNT(*) FROM nesta_evoting.elections;'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok ('Database terhubung. Jumlah pemilihan saat ini: ' + $t.Output.Trim())
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Cadangkan dan ubah database'
    # -------------------------------------------------------------
    $dump = Join-Path (Split-Path $mysql -Parent) 'mysqldump.exe'
    if (Test-Path $dump) {
        $bdir = Join-Path $ProjectRoot 'storage\backups'
        if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Path $bdir -Force | Out-Null }
        $bfile = Join-Path $bdir ('sebelum-fase04b-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.sql')
        $dargs = @('-u', $DbUser)
        if ($DbPass -ne '') { $dargs += ('-p' + $DbPass) }
        $dargs += @('--default-character-set=utf8mb4', '--routines', ('--result-file=' + $bfile), 'nesta_evoting')
        $d = Invoke-Native $dump $dargs
        if ($d.Code -eq 0 -and (Test-Path $bfile)) { Say-Ok ('Cadangan database: ' + $bfile) }
        else { Say-Warn 'Cadangan otomatis gagal. Sebaiknya export manual lewat phpMyAdmin sebelum lanjut.' }
    }
    else { Say-Warn 'mysqldump tidak ditemukan, cadangan otomatis dilewati. Sebaiknya export manual lewat phpMyAdmin.' }

    $db = "table_schema='nesta_evoting' AND table_name='ballot_options'"

    Mysql-Run "CREATE TABLE IF NOT EXISTS nesta_evoting.election_categories (id INT UNSIGNED NOT NULL AUTO_INCREMENT, election_id INT UNSIGNED NOT NULL, category_name VARCHAR(80) NOT NULL, category_type ENUM('individual','pair') NOT NULL DEFAULT 'individual', sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 1, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (id), UNIQUE KEY uq_category_name (election_id, category_name), CONSTRAINT fk_category_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
    Say-Ok 'Tabel election_categories siap'

    if ((Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE $db AND column_name='category_id';") -eq '0') {
        Mysql-Run 'ALTER TABLE nesta_evoting.ballot_options ADD COLUMN category_id INT UNSIGNED NULL AFTER election_id;'
        Say-Ok 'Kolom ballot_options.category_id ditambahkan'
    } else { Say-Info 'Kolom category_id sudah ada.' }

    Mysql-Run "INSERT INTO nesta_evoting.election_categories (election_id, category_name, category_type, sort_order) SELECT e.id, 'Utama', e.election_type, 1 FROM nesta_evoting.elections e WHERE EXISTS (SELECT 1 FROM nesta_evoting.ballot_options b WHERE b.election_id = e.id) AND NOT EXISTS (SELECT 1 FROM nesta_evoting.election_categories c WHERE c.election_id = e.id);"
    Mysql-Run 'UPDATE nesta_evoting.ballot_options b JOIN nesta_evoting.election_categories c ON c.election_id = b.election_id SET b.category_id = c.id WHERE b.category_id IS NULL;'
    $orphans = Mysql-Scalar 'SELECT COUNT(*) FROM nesta_evoting.ballot_options WHERE category_id IS NULL;'
    if ($orphans -ne '0') { throw ('Ada ' + $orphans + ' pilihan tanpa kategori setelah penyalinan data. Berhenti agar data aman.') }
    Say-Ok 'Pilihan lama dimasukkan ke kategori "Utama" (jika ada)'

    if ((Mysql-Scalar "SELECT COUNT(*) FROM information_schema.table_constraints WHERE $db AND constraint_name='fk_ballot_category';") -eq '0') {
        Mysql-Run 'ALTER TABLE nesta_evoting.ballot_options MODIFY category_id INT UNSIGNED NOT NULL, ADD CONSTRAINT fk_ballot_category FOREIGN KEY (category_id) REFERENCES election_categories (id) ON DELETE CASCADE;'
        Say-Ok 'Relasi ballot_options -> election_categories dipasang'
    } else { Say-Info 'Relasi category sudah ada.' }

    if ((Mysql-Scalar "SELECT COUNT(*) FROM information_schema.statistics WHERE $db AND index_name='uq_ballot_category_number';") -eq '0') {
        Mysql-Run 'ALTER TABLE nesta_evoting.ballot_options ADD UNIQUE KEY uq_ballot_category_number (category_id, ballot_number);'
    }
    if ((Mysql-Scalar "SELECT COUNT(*) FROM information_schema.statistics WHERE $db AND index_name='idx_ballot_election';") -eq '0') {
        Mysql-Run 'ALTER TABLE nesta_evoting.ballot_options ADD KEY idx_ballot_election (election_id);'
    }
    if ((Mysql-Scalar "SELECT COUNT(*) FROM information_schema.statistics WHERE $db AND index_name='uq_ballot_number';") -ne '0') {
        Mysql-Run 'ALTER TABLE nesta_evoting.ballot_options DROP INDEX uq_ballot_number;'
        Say-Ok 'Nomor urut kini unik per kategori (bukan per pemilihan)'
    } else { Say-Info 'Aturan nomor urut sudah per kategori.' }
    Move-Bar $pct 35 'Database selesai'; $pct = 35

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    foreach ($d in @('app/Views/categories')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
    }

    Write-Full 'app/Models/Category.php'                    $F_CategoryModel       'Model kategori (daftar, tambah, ubah, hapus)'
    Write-Full 'app/Controllers/CategoryController.php'     $F_CategoryController  'Halaman tambah/ubah/hapus kategori'
    Write-Full 'app/Views/categories/form.php'              $V_CategoryForm        'Formulir kategori'

    Write-Full 'app/Models/Candidate.php'                   $F_CandidateModel      'Pilihan kini milik kategori: nomor urut dan penyimpanan per kategori'
    Write-Full 'app/Controllers/CandidateController.php'    $F_CandidateController 'Tambah/ubah pilihan kini lewat kategori; alamat tambah pilihan berubah'

    Patch-File 'app/Models/Election.php' $P_ReadinessRegex $P_ReadinessNew 'Daftar periksa kesiapan kini memeriksa tiap kategori (method readiness)' -Regex
    Patch-File 'app/Controllers/ElectionController.php' $P_CtrlOldA $P_CtrlNewA 'Method show() mengirim daftar kategori ke tampilan'
    Patch-File 'app/Controllers/ElectionController.php' $P_CtrlOldB $P_CtrlNewB 'Pesan sukses setelah membuat pemilihan menyebut kategori'
    Patch-File 'app/Views/elections/_form.php' $P_FormRegex $P_FormNew 'Pilihan "Jenis calon" dihapus dari formulir pemilihan (pindah ke kategori)' -Regex
    Patch-File 'app/Views/elections/index.php' $P_IdxOldTh $P_IdxNewTh 'Judul kolom Jenis menjadi Kategori'
    Patch-File 'app/Views/elections/index.php' $P_IdxOldTd $P_IdxNewTd 'Isi kolom menampilkan jumlah kategori'
    Patch-File 'app/Views/elections/show.php' $P_ShowOldHead $P_ShowNewHead 'Judul atas menampilkan jumlah kategori'
    Patch-File 'app/Views/elections/show.php' $P_ShowBlockRegex $P_ShowBlockNew 'Bagian Surat suara dibagi per kategori, dengan tombol kelola kategori' -Regex
    Patch-File 'app/Views/candidates/form.php' $P_CfOldPair $P_CfNewPair 'Pasangan/perorangan ditentukan oleh kategori'
    Patch-File 'app/Views/candidates/form.php' $P_CfOldH2 $P_CfNewH2 'Judul formulir menampilkan nama kategori'
    Patch-File 'routes/web.php' $P_RouteRegexA $P_RouteNewA 'Rute kategori ditambah; rute "tambah pilihan" lama diganti rute per kategori' -Regex
    Patch-File 'routes/web.php' $P_RouteRegexB $P_RouteNewB 'Rute simpan pilihan kini per kategori' -Regex

    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }
    Move-Bar $pct 60 'Penulisan file selesai'; $pct = 60

    # -------------------------------------------------------------
    Show-Step 4 'Memeriksa sintaks kode PHP'
    # -------------------------------------------------------------
    $lintFail = 0
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $phpFiles = @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)
        Show-Spin ('Memeriksa ' + $phpFiles.Count + ' file PHP...') 700
        foreach ($f in $phpFiles) {
            $r = Invoke-Native $php @('-l', $f)
            $short = $f.Substring($ProjectRoot.Length + 1)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $short) -ForegroundColor Green; Pause-Ms 10 }
            else { $lintFail++; Say-Fail ($short); Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($lintFail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' }
        else { Say-Warn ("$lintFail file PHP memiliki kesalahan sintaks. Kirim pesan di atas ke saya.") }
    }
    Move-Bar $pct 80 'Pemeriksaan sintaks selesai'; $pct = 80

    # -------------------------------------------------------------
    Show-Step 5 'Uji cepat lewat Apache'
    # -------------------------------------------------------------
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/elections','/elections/1/categories/create','/elections/1/categories/1/edit','/elections/1/categories/1/options/create')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $code = Get-HttpStatus ($baseUrl + '/elections/1/options/create')
        if ($code -eq 404) { Say-Ok 'Alamat lama /options/create sudah tidak ada (404), memang diganti rute per kategori' }
        else { Say-Warn ('/elections/1/options/create memberi kode ' + $code + ' (harapannya 404).') }
        Say-Info 'Uji di balik login dilakukan manual, lihat daftar uji di chat.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }
    Move-Bar $pct 90 'Uji cepat selesai'; $pct = 90

    # -------------------------------------------------------------
    Show-Step 6 'Ringkasan perubahan'
    # -------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 500
    Move-Bar $pct 100 'Fase 04B selesai'; $pct = 100
    Write-Host ''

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
        'FASE 04B SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Alur baru: Buat pemilihan > Tambah Kategori (Pratama, Pratami)',
        '           > Tambah Pilihan di tiap kategori > Jadwalkan > Mulai > Tutup',
        '',
        'JANGAN jalankan ulang setup-fase04-pemilihan.ps1 (akan menimpa perbaikan ini).'
    ) 'Green'

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    Write-Host ''
    $ans = Read-Host '  Buka halaman login di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process ($baseUrl + '/login') }
    Write-Host ''
    Write-Typing '  Berikutnya: Fase 05 - Pemilih dan QR Code.' 'Cyan' 14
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
