<#
.SYNOPSIS
    NESTA E-VOTING - Fase 33: Pilihan Arena setelah scan jari, perbaikan Arena, dan menu Kelola Pemilihan

.DESCRIPTION
    A. Kepala Sekolah: setelah PIN, scan jari, dan countdown, muncul layar PILIH TAMPILAN HASIL:
       "Arena Perhitungan" atau "Perhitungan Klasik" (yang lama).
    B. Perbaikan Arena:
       1. Kotak "Perubahan Peringkat" tidak lagi tertutup grafik suara.
       2. Kandidat 2 orang  : langsung ke Juara 1 (tanpa Juara 2).
       3. Kandidat > 3 orang: hanya peringkat 3, 2, lalu Juara 1.
       4. winner.mp3 diputar sebelum pemenang diumumkan, dengan kata-kata yang ditampilkan
          bertahap dan dibagi pas mengikuti DURASI winner.mp3 (kata-kata berbeda dari layar klasik).
    C. Menu baru Super Admin "Kelola Pemilihan": Ubah, Lanjutkan (dari Ditutup), dan Hapus
       pemilihan yang sedang berlangsung atau sudah selesai.

    TIDAK ADA perubahan struktur database.
    File lama yang diubah dicadangkan, dan dibuatkan RESTORE-FASE33.ps1 untuk mengembalikannya.
    Aman dijalankan berulang kali. Syarat: Fase 02 sampai 32 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 33' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 5
$MARK_RE     = 'NESTA-FASE(0[2-9]|[123][0-9])'
$Stamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase33-' + $Stamp)
$script:Written  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:NewFiles = New-Object System.Collections.ArrayList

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
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop).StatusCode }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    $r = ($Rel -replace '/', '\')
    $dest = Join-Path $script:BackupDir $r
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
    [void]$script:Backed.Add($r)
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
        [void]$script:NewFiles.Add(($Rel -replace '/', '\'))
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
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Dibuat otomatis oleh setup-fase33-arena-kelola.ps1 - mengembalikan file ke kondisi SEBELUM Fase 33')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($f in ($script:Backed | Select-Object -Unique)) {
        [void]$L.Add('Copy-Item -LiteralPath (Join-Path $bak ''' + $f + ''') -Destination (Join-Path $root ''' + $f + ''') -Force')
        [void]$L.Add('Write-Host ''  dikembalikan: ' + $f + '''')
    }
    foreach ($f in ($script:NewFiles | Select-Object -Unique)) {
        [void]$L.Add('Remove-Item -LiteralPath (Join-Path $root ''' + $f + ''') -Force -ErrorAction SilentlyContinue')
        [void]$L.Add('Write-Host ''  dihapus     : ' + $f + '''')
    }
    [void]$L.Add('Write-Host ''SELESAI. Tekan Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE33.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# =====================================================================
#  BAGIAN C: KELOLA PEMILIHAN (file baru)
# =====================================================================
$F_Service = @'
<?php
// NESTA-FASE33
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\CardDesign;

/** Ubah, lanjutkan, dan hapus pemilihan (khusus Super Admin; hak akses diatur di routes/web.php). */
final class ElectionAdminService
{
    public static function all(): array
    {
        $sql = "SELECT e.id, e.election_code, e.election_name, e.status, e.start_at, e.end_at,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count,
                  (SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id
                    WHERE ev.election_id = e.id) AS voted
                FROM elections e ORDER BY e.created_at DESC, e.id DESC";
        return db()->query($sql)->fetchAll();
    }

    /** Memperpanjang masa berlaku QR bila waktu selesai diundur (QR tidak pernah dipendekkan). */
    private static function extendQr(int $eid, string $end): void
    {
        $exp = date('Y-m-d H:i:s', (int) strtotime($end . ' +1 day'));
        $st = db()->prepare(
            'UPDATE qr_tokens SET expires_at = :x WHERE revoked_at IS NULL AND expires_at < :x2
             AND election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)'
        );
        $st->execute(['x' => $exp, 'x2' => $exp, 'e' => $eid]);
    }

    /** Ubah nama, deskripsi, dan jadwal. Status, suara, dan calon TIDAK berubah. */
    public static function updateInfo(array $e, string $name, ?string $desc, string $start, string $end): bool
    {
        $eid = (int) $e['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare('UPDATE elections SET election_name = :n, description = :d, start_at = :s, end_at = :en WHERE id = :id');
            $st->execute(['n' => $name, 'd' => $desc, 's' => $start, 'en' => $end, 'id' => $eid]);
            self::extendQr($eid, $end);
            $pdo->commit();
            return true;
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-update] ' . $ex->getMessage());
            return false;
        }
    }

    /** Melanjutkan pemilihan yang sudah DITUTUP menjadi Berlangsung lagi dengan waktu selesai baru. @return string|null pesan galat */
    public static function resume(array $e, string $newEnd): ?string
    {
        if ((string) $e['status'] !== 'closed') {
            return 'Hanya pemilihan berstatus Ditutup yang bisa dilanjutkan. Untuk yang hasilnya sudah dibuka, pakai menu Reset Pemilihan.';
        }
        $eid = (int) $e['id'];
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("UPDATE elections SET status = 'active', end_at = :en WHERE id = :id AND status = 'closed'");
            $st->execute(['en' => $newEnd, 'id' => $eid]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Status pemilihan sudah berubah. Muat ulang halaman.';
            }
            self::extendQr($eid, $newEnd);
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-resume] ' . $ex->getMessage());
            return 'Gagal melanjutkan pemilihan. Tidak ada data yang berubah.';
        }
        CeremonySafe::disarm();
        return null;
    }

    /** Menghapus pemilihan BESERTA suara, calon, daftar pemilih, QR, dan desain kartunya. Data master pemilih tidak ikut terhapus. */
    public static function delete(array $e): ?string
    {
        $eid    = (int) $e['id'];
        $photos = Candidate::photosOfElection($eid);
        $cards  = CardDesign::files($eid);
        $pdo    = db();
        $pdo->beginTransaction();
        try {
            $pdo->prepare('DELETE FROM votes WHERE election_id = :e')->execute(['e' => $eid]);
            $pdo->prepare('DELETE FROM voter_participation WHERE election_voter_id IN (SELECT id FROM election_voters WHERE election_id = :e)')->execute(['e' => $eid]);
            $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $eid]);
            $st = $pdo->prepare('DELETE FROM elections WHERE id = :e');
            $st->execute(['e' => $eid]);
            if ($st->rowCount() !== 1) {
                $pdo->rollBack();
                return 'Pemilihan tidak ditemukan.';
            }
            $pdo->prepare('DELETE FROM system_settings WHERE setting_key = :k')->execute(['k' => 'arena_live_' . $eid]);
            $pdo->commit();
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            error_log('[kelola-delete] ' . $ex->getMessage());
            return 'Penghapusan gagal dan dibatalkan seluruhnya. Tidak ada data yang berubah.';
        }
        foreach ($photos as $p) {
            UploadService::delete((string) $p);
        }
        CardAssetService::deleteMany($cards);
        return null;
    }
}

/** Pembantu kecil agar ElectionAdminService tidak bergantung langsung pada sesi. */
final class CeremonySafe
{
    public static function disarm(): void
    {
        unset($_SESSION['_ceremony']);
    }
}
'@

$F_Controller = @'
<?php
// NESTA-FASE33
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\ElectionAdminService;

/** Kelola Pemilihan: ubah, lanjutkan, hapus. Hanya Super Admin (diatur di routes/web.php). */
final class ElectionAdminController
{
    public function index(): void
    {
        View::render('kelola/index', ['title' => 'Kelola Pemilihan', 'rows' => ElectionAdminService::all()], 'main');
    }

    public function edit(string $id): void
    {
        View::render('kelola/edit', ['title' => 'Ubah Pemilihan', 'e' => $this->election($id)], 'main');
    }

    public function update(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/kelola-pemilihan/' . $eid . '/edit';
        $name = (string) preg_replace('/\s+/u', ' ', Input::str('election_name'));
        $desc = Input::str('description');
        $s    = Election::parseInput(Input::str('start_at'));
        $en   = Election::parseInput(Input::str('end_at'));

        $errors = [];
        $len = mb_strlen($name);
        if ($len < 3 || $len > 150) {
            $errors[] = 'Nama pemilihan 3-150 karakter.';
        }
        if (mb_strlen($desc) > 1000) {
            $errors[] = 'Deskripsi maksimal 1000 karakter.';
        }
        if ($s === null || $en === null) {
            $errors[] = 'Waktu mulai dan selesai wajib diisi dengan benar.';
        } elseif ($en <= $s) {
            $errors[] = 'Waktu selesai harus setelah waktu mulai.';
        } elseif ((string) $e['status'] === 'active' && $en->getTimestamp() <= time()) {
            $errors[] = 'Untuk pemilihan yang sedang berlangsung, waktu selesai harus di masa depan.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }
        if (!ElectionAdminService::updateInfo($e, $name, $desc !== '' ? $desc : null, $s->format('Y-m-d H:i:s'), $en->format('Y-m-d H:i:s'))) {
            flash('error', 'Perubahan gagal disimpan. Coba lagi.');
            redirect($back);
        }
        AuditService::log('election_edited_admin', 'election', (string) $eid, 'Super Admin mengubah data pemilihan ' . $e['election_code']);
        flash('success', 'Data pemilihan disimpan.');
        redirect('/kelola-pemilihan');
    }

    public function resume(string $id): void
    {
        $e  = $this->election($id);
        $en = Election::parseInput(Input::str('end_at'));
        if ($en === null || $en->getTimestamp() <= time()) {
            flash('error', 'Waktu selesai yang baru harus di masa depan.');
            redirect('/kelola-pemilihan');
        }
        $err = ElectionAdminService::resume($e, $en->format('Y-m-d H:i:s'));
        if ($err !== null) {
            flash('error', $err);
            redirect('/kelola-pemilihan');
        }
        AuditService::log('election_resumed', 'election', (string) $e['id'], 'Pemilihan DILANJUTKAN ' . $e['election_code'] . ' sampai ' . $en->format('d/m/Y H:i'));
        flash('success', $e['election_name'] . ' berlangsung lagi sampai ' . $en->format('d/m/Y H:i') . '. Pemilih yang belum memilih bisa memilih.');
        redirect('/kelola-pemilihan');
    }

    public function destroy(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $row = User::findById((int) auth_user()['id']);
        if (!$row || !password_verify((string) ($_POST['password'] ?? ''), (string) $row['password_hash'])) {
            AuditService::log('election_delete_denied', 'election', (string) $eid, 'Hapus ditolak: password salah (' . $e['election_code'] . ')');
            flash('error', 'Password salah. Pemilihan tidak dihapus.');
            redirect('/kelola-pemilihan');
        }
        if (strtoupper(Input::str('confirm')) !== 'HAPUS') {
            flash('error', 'Ketik kata HAPUS (huruf besar) pada kolom konfirmasi.');
            redirect('/kelola-pemilihan');
        }
        $err = ElectionAdminService::delete($e);
        if ($err !== null) {
            AuditService::log('election_delete_failed', 'election', (string) $eid, 'Hapus gagal: ' . $err);
            flash('error', $err);
            redirect('/kelola-pemilihan');
        }
        AuditService::log('election_deleted_admin', 'election', (string) $eid, 'PEMILIHAN DIHAPUS PERMANEN: ' . $e['election_code'] . ' (' . $e['election_name'] . ', status ' . $e['status'] . ')');
        flash('success', 'Pemilihan "' . $e['election_name'] . '" dihapus beserta suara, calon, dan daftar pemilihnya.');
        redirect('/kelola-pemilihan');
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }
}
'@

$V_Index = @'
<?php // NESTA-FASE33
$defEnd = date('Y-m-d\TH:i', strtotime('+1 day'));
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Kelola Pemilihan</h2>
  <p class="text-secondary mb-0">
    Ubah data pemilihan, lanjutkan pemilihan yang sudah ditutup, atau hapus pemilihan (yang sedang berlangsung maupun sudah selesai).
  </p>
</div>

<div class="alert alert-warning" role="alert">
  <strong>Hati-hati:</strong> <u>Hapus</u> menghapus PERMANEN semua suara, calon, daftar pemilih, QR, dan desain kartu pemilihan itu.
  Data master siswa tidak ikut terhapus. Buat <a class="alert-link" href="<?= e(url('/backup')) ?>">cadangan</a> lebih dulu bila ragu.
  <u>Lanjutkan</u> hanya untuk pemilihan berstatus Ditutup. Semua tindakan tercatat di Audit.
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead><tr><th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th><th>Jadwal</th><th>Tindakan</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <?php $id = (int) $r['id']; ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?> / <?= (int) $r['voter_count'] ?></td>
          <td class="small text-secondary text-nowrap"><?= e(date('d/m/Y H:i', strtotime((string) $r['start_at']))) ?><br>s/d <?= e(date('d/m/Y H:i', strtotime((string) $r['end_at']))) ?></td>
          <td>
            <div class="d-flex flex-column gap-2">
              <div><a class="btn btn-sm btn-outline-light" href="<?= e(url('/kelola-pemilihan/' . $id . '/edit')) ?>">Ubah</a></div>

              <?php if ($r['status'] === 'closed'): ?>
                <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/resume')) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                      data-confirm="Lanjutkan pemilihan ini? Pemilih yang belum memilih bisa memilih lagi sampai waktu selesai yang baru.">
                  <?= csrf_field() ?>
                  <label class="small text-secondary" for="end<?= $id ?>">Lanjut sampai</label>
                  <input type="datetime-local" class="form-control form-control-sm w-input-md" id="end<?= $id ?>" name="end_at" value="<?= e($defEnd) ?>" required>
                  <button type="submit" class="btn btn-sm btn-success">Lanjutkan</button>
                </form>
              <?php endif; ?>

              <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/delete')) ?>" class="d-flex flex-wrap gap-2 align-items-center"
                    data-confirm="HAPUS PERMANEN pemilihan ini beserta semua suaranya? Tindakan ini tidak dapat dibatalkan.">
                <?= csrf_field() ?>
                <input type="password" class="form-control form-control-sm w-input-md" name="password" placeholder="Password Anda" autocomplete="current-password" required>
                <input type="text" class="form-control form-control-sm w-input-sm" name="confirm" placeholder="ketik HAPUS" autocomplete="off" required>
                <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
              </form>
            </div>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_Edit = @'
<?php // NESTA-FASE33
$id = (int) $e['id'];
$st = date('Y-m-d\TH:i', strtotime((string) $e['start_at']));
$en = date('Y-m-d\TH:i', strtotime((string) $e['end_at']));
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/kelola-pemilihan')) ?>">&larr; Kembali ke Kelola Pemilihan</a></div>
    <div class="glass p-4">
      <h2 class="h4 mb-1">Ubah Pemilihan</h2>
      <p class="text-secondary">
        <code><?= e($e['election_code']) ?></code> &middot;
        <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>.
        Status, suara, dan calon tidak berubah dari halaman ini.
      </p>
      <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/update')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label class="form-label" for="election_name">Nama pemilihan</label>
          <input type="text" class="form-control" id="election_name" name="election_name" maxlength="150" value="<?= e($e['election_name']) ?>" required>
        </div>
        <div class="mb-3">
          <label class="form-label" for="description">Deskripsi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="description" name="description" rows="3" maxlength="1000"><?= e((string) ($e['description'] ?? '')) ?></textarea>
        </div>
        <div class="row g-3 mb-4">
          <div class="col-md-6">
            <label class="form-label" for="start_at">Waktu mulai</label>
            <input type="datetime-local" class="form-control" id="start_at" name="start_at" value="<?= e($st) ?>" required>
          </div>
          <div class="col-md-6">
            <label class="form-label" for="end_at">Waktu selesai</label>
            <input type="datetime-local" class="form-control" id="end_at" name="end_at" value="<?= e($en) ?>" required>
          </div>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Perubahan</button>
          <a class="btn btn-outline-light" href="<?= e(url('/kelola-pemilihan')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>
'@

# =====================================================================
#  BAGIAN B: CSS Arena (file baru)
# =====================================================================
$A_ArenaFixCss = @'
/* NESTA-FASE33 - perbaikan Arena. Dimuat SETELAH arena.css. */

/* 1. Kotak "PERUBAHAN PERINGKAT" selalu berada DI ATAS grafik (tidak tertutup) */
.ar-over {
  position: fixed; z-index: 500; top: 66px; right: 16px; width: min(340px, 88vw);
  background: rgba(8, 12, 28, .98);
}

/* 4. Kata-kata yang tampil bergantian mengikuti winner.mp3 */
.ar-w-words {
  min-height: 3.4em; max-width: 920px; display: flex; align-items: center; justify-content: center; text-align: center;
  font-weight: 900; color: #fff; line-height: 1.15; overflow-wrap: anywhere;
  font-size: clamp(1.4rem, 5vh, 3.2rem); font-family: var(--nt-hf, Georgia, serif);
  text-shadow: 0 0 34px rgba(242, 210, 139, .55);
}
.ar-w-words.say { animation: arsay .6s cubic-bezier(.2, .9, .3, 1.2) both; }
@keyframes arsay {
  0%   { opacity: 0; transform: scale(.6); filter: blur(8px); }
  60%  { opacity: 1; transform: scale(1.06); filter: blur(0); }
  100% { opacity: 1; transform: scale(1); }
}
@media (max-width: 767.98px) { .ar-over { top: 58px; right: 8px; } }
@media (prefers-reduced-motion: reduce) { .ar-w-words.say { animation: none; } }
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# ---- ceremony.js: tampil pilihan Arena / Klasik ----
$P_CerRegex = '(?s)setTimeout\(function \(\) \{(?:(?!setTimeout).)*?window\.location\.href = res\.data\.url;\s*\}, 2400\);'
$P_CerNew = @'
setTimeout(function () {   // NESTA-FASE33: setelah hasil dibuka, Kepala Sekolah memilih tampilan
          try { if (document.fullscreenElement) { sessionStorage.setItem('nesta_fs', '1'); } } catch (e) { /* abaikan */ }
          chooseMode(res.data.url);
        }, 2400);
'@
$P_CerNew = $P_CerNew.TrimEnd("`r","`n")

$P_CerFnOld = 'function openResult() {'
$P_CerFnNew = @'
function chooseMode(classicUrl) {   // NESTA-FASE33
    var a = document.getElementById('choose-classic');
    if (!panels.choose) { window.location.href = classicUrl; return; }
    if (a) { a.setAttribute('href', classicUrl); }
    show('choose');
  }

  function openResult() {
'@
$P_CerFnNew = $P_CerFnNew.TrimEnd("`r","`n")

# ---- stage.php: panel pilihan ----
$P_StgOld = '<section class="panel" data-panel="fail" hidden>'
$P_StgNew = @'
<section class="panel" data-panel="choose" hidden>
      <div class="stage-state open">PILIH TAMPILAN HASIL</div>
      <p class="stage-sub">Hasil sudah dibuka. Pilih cara menampilkannya.</p>
      <a class="btn btn-nesta btn-lg" href="<?= e(url('/arena/' . $id)) ?>">Arena Perhitungan (klasemen dan grand reveal)</a>
      <a id="choose-classic" class="btn btn-outline-light btn-lg" href="<?= e(url('/results/' . $id)) ?>?c=1">Perhitungan Klasik (per kategori)</a>
    </section>

    <section class="panel" data-panel="fail" hidden>
'@
$P_StgNew = $P_StgNew.TrimEnd("`r","`n")

$P_LayRegex = 'ceremony\.js''\)\) \?>(\?v=\d+)?'
$P_LayNew   = 'ceremony.js'')) ?>?v=33'

# ---- show.php (arena) ----
$P_ShDataOld = 'data-champ-src="<?= e(url(''/assets/sounds/champions.mp3'')) ?>">'
$P_ShDataNew = 'data-champ-src="<?= e(url(''/assets/sounds/champions.mp3'')) ?>"' + "`n     " + 'data-win-src="<?= e(url(''/assets/sounds/winner.mp3'')) ?>">'
$P_ShCssOld  = '<link rel="stylesheet" href="<?= e(url(''/assets/css/arena.css'')) ?>?v=32">'
$P_ShCssNew  = $P_ShCssOld + "`n" + '<link rel="stylesheet" href="<?= e(url(''/assets/css/arena-fix.css'')) ?>?v=33">'
$P_ShJsOld   = '<script src="<?= e(url(''/assets/js/arena.js'')) ?>?v=32"></script>'
$P_ShJsNew   = '<script src="<?= e(url(''/assets/js/arena.js'')) ?>?v=33"></script>'

# ---- arena.js ----
$P_VarOld = 'var muted = false, bgm = null, champ = null;'
$P_VarNew = 'var muted = false, bgm = null, champ = null, winA = null;'

$P_SeqOld = 'var seq = []; for (var p = n; p >= 2; p--) { seq.push(p); }'
$P_SeqNew = @'
var seq = []; for (var p = Math.min(n, 3); p >= 2; p--) { seq.push(p); }   // NESTA-FASE33: maksimal peringkat 3, 2, lalu juara 1
    if (n <= 2) { seq = []; }   // 2 kandidat: langsung ke juara 1
'@
$P_SeqNew = $P_SeqNew.TrimEnd("`r","`n")

$P_FinRegex = '(?s)    function finale\(\) \{.*?\n    \}\n    function winner\(\) \{'
$P_FinNew = @'
    function finale() {   // NESTA-FASE33: winner.mp3 + kata-kata yang pas dengan durasinya
      card.textContent = '';
      stopA(bgm);
      card.appendChild(el('div', 'ar-w-label', 'JUARA 1'));
      var wt = el('div', 'ar-w-words', '\u00A0'); card.appendChild(wt);
      var lines = [
        [0,    'Seluruh perjuangan berujung di sini...'],
        [0.20, 'Satu nama akan tercatat dalam sejarah sekolah...'],
        [0.42, 'Sorak sorai sudah menanti pemiliknya...'],
        [0.64, 'Jantung berdegup semakin kencang...'],
        [0.82, 'Inilah juara kita!']
      ];
      var timers = [], moved = false, safety = 0;
      function say(t, last) {
        wt.textContent = t;
        wt.classList.remove('say'); void wt.offsetWidth; wt.classList.add('say');
        thump(last ? 0.55 : 0.3);
        if (last) { flash(); }
      }
      function clearAll() { timers.forEach(function (x) { window.clearTimeout(x); }); timers = []; }
      function schedule(ms) {
        lines.forEach(function (l, i) {
          timers.push(wait(Math.round(ms * l[0]), function () { say(l[1], i === lines.length - 1); }));
        });
      }
      function go() { if (moved) { return; } moved = true; clearAll(); window.clearTimeout(safety); winner(); }
      function synth() {   // cadangan bila winner.mp3 tidak ada
        if (moved) { return; }
        clearAll(); roll(3400); schedule(3400);
        window.clearTimeout(safety); safety = wait(3500, go);
      }
      if (winA && !winA.error && !muted) {
        try { winA.currentTime = 0; } catch (e) { /* abaikan */ }
        winA.volume = 1; winA.onended = go; winA.onerror = synth;
        var pr = winA.play(); if (pr && pr.catch) { pr.catch(synth); }
        var len = (isFinite(winA.duration) && winA.duration > 0) ? winA.duration * 1000 : 10000;
        schedule(len);
        safety = wait(len + 2500, go);
      } else { synth(); }
    }
    function winner() {
'@
$P_FinNew = $P_FinNew.TrimEnd("`r","`n")

$P_PodOld = "        putCard('PEMENANG', sorted[0], false);`n        fillPod(1, sorted[0].name);"
$P_PodNew = $P_PodOld + "`n        if (n === 2) { fillPod(2, sorted[1].name); }"

$P_StartOld = "    audio();`n    champ = mk(d.champSrc, true, 0.9);"
$P_StartNew = @'
    audio();
    try { if (!document.fullscreenElement && sessionStorage.getItem('nesta_fs') === '1' && document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); } } catch (e) { /* abaikan */ }   // NESTA-FASE33
    champ = mk(d.champSrc, true, 0.9);
    winA = mk(d.winSrc, false, 1);
'@
$P_StartNew = $P_StartNew.TrimEnd("`r","`n")

$P_MuteOld = '[bgm, champ].forEach(function (a) { if (a) { a.muted = muted; } });'
$P_MuteNew = '[bgm, champ, winA].forEach(function (a) { if (a) { a.muted = muted; } });'
$P_HideOld = 'stopA(bgm); stopA(champ); window.clearInterval(liveTimer);'
$P_HideNew = 'stopA(bgm); stopA(champ); stopA(winA); window.clearInterval(liveTimer);'

# ---- routes dan menu ----
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = "`n`n    // ---- Fase 33: kelola pemilihan (HANYA Super Admin) ----`n" +
    "    ['GET',  '/kelola-pemilihan',                'ElectionAdminController@index',   ['auth', 'role:super_admin']],`n" +
    "    ['GET',  '/kelola-pemilihan/{id}/edit',      'ElectionAdminController@edit',    ['auth', 'role:super_admin']],`n" +
    "    ['POST', '/kelola-pemilihan/{id}/update',    'ElectionAdminController@update',  ['auth', 'role:super_admin', 'csrf']],`n" +
    "    ['POST', '/kelola-pemilihan/{id}/resume',    'ElectionAdminController@resume',  ['auth', 'role:super_admin', 'csrf']],`n" +
    "    ['POST', '/kelola-pemilihan/{id}/delete',    'ElectionAdminController@destroy', ['auth', 'role:super_admin', 'csrf']],`n" +
    "];`n"

$P_NavRegex = "\['/reset',\s+'Reset Pemilihan',\s+'alert',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/reset',           'Reset Pemilihan',      'alert',      ['super_admin']],
    ['/kelola-pemilihan', 'Kelola Pemilihan',    'refresh',    ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

$T_Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $r = App\Services\ElectionAdminService::all();
    echo 'KELOLA_OK ' . count($r);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 33  |  Pilihan Arena, perbaikan Arena, Kelola Pemilihan' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 70)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 32'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Services\ArenaService.php','app\Views\arena\show.php','public\assets\js\arena.js','public\assets\css\arena.css','public\assets\js\ceremony.js','app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\layouts\main.php','app\Models\Election.php','app\Models\Candidate.php','app\Models\CardDesign.php','app\Services\UploadService.php','app\Services\CardAssetService.php','routes\web.php')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need + '. Pastikan Fase 32 (Arena) sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    Say-Info 'Fase ini TIDAK mengubah struktur database.'
    Say-Info 'Saran: buat cadangan database dulu lewat menu Backup (karena ada fitur Hapus).'

    Show-Step 2 'Menulis file baru'
    New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null
    foreach ($d in @('app/Services','app/Controllers','app/Views/kelola','public/assets/css','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'app/Services/ElectionAdminService.php'       $F_Service     'logika ubah, lanjutkan, hapus pemilihan'
    Write-Full 'app/Controllers/ElectionAdminController.php' $F_Controller  'halaman Kelola Pemilihan (Super Admin)'
    Write-Full 'app/Views/kelola/index.php'                  $V_Index       'daftar pemilihan + tombol Ubah / Lanjutkan / Hapus'
    Write-Full 'app/Views/kelola/edit.php'                   $V_Edit        'formulir ubah nama, deskripsi, jadwal'
    Write-Full 'public/assets/css/arena-fix.css'             $A_ArenaFixCss 'perbaikan kotak peringkat dan kata-kata pemenang'

    Show-Step 3 'Menambal file yang sudah ada'
    # A. pilihan Arena setelah scan
    Patch-File 'public/assets/js/ceremony.js'  $P_CerRegex $P_CerNew 'setelah hasil dibuka tampil pilihan Arena / Klasik' -Regex -Guard 'chooseMode(res.data.url)'
    Patch-File 'public/assets/js/ceremony.js'  $P_CerFnOld $P_CerFnNew 'fungsi chooseMode' -Guard 'function chooseMode'
    Patch-File 'app/Views/ceremony/stage.php'  $P_StgOld   $P_StgNew  'panel PILIH TAMPILAN HASIL' -Guard 'data-panel="choose"'
    Patch-File 'app/Views/layouts/stage.php'   $P_LayRegex $P_LayNew  'ceremony.js versi 33' -Regex -Guard "ceremony.js')) ?>?v=33"
    # B. perbaikan Arena
    Patch-File 'app/Views/arena/show.php' $P_ShDataOld $P_ShDataNew 'alamat winner.mp3' -Guard 'data-win-src'
    Patch-File 'app/Views/arena/show.php' $P_ShCssOld  $P_ShCssNew  'memuat arena-fix.css' -Guard 'arena-fix.css'
    Patch-File 'app/Views/arena/show.php' $P_ShJsOld   $P_ShJsNew   'arena.js versi 33' -Guard "arena.js')) ?>?v=33"
    Patch-File 'public/assets/js/arena.js' $P_VarOld   $P_VarNew    'variabel winA' -Guard 'champ = null, winA = null'
    Patch-File 'public/assets/js/arena.js' $P_SeqOld   $P_SeqNew    'peringkat maksimal 3, 2 kandidat langsung juara' -Guard 'NESTA-FASE33: maksimal peringkat'
    Patch-File 'public/assets/js/arena.js' $P_FinRegex $P_FinNew    'winner.mp3 + kata-kata pas durasi sebelum juara 1' -Regex -Guard 'NESTA-FASE33: winner.mp3'
    Patch-File 'public/assets/js/arena.js' $P_PodOld   $P_PodNew    'podium juara 2 terisi saat 2 kandidat' -Guard 'if (n === 2) { fillPod(2'
    Patch-File 'public/assets/js/arena.js' $P_StartOld $P_StartNew  'muat winner.mp3 dan layar penuh dilanjutkan' -Guard 'winA = mk(d.winSrc'
    Patch-File 'public/assets/js/arena.js' $P_MuteOld  $P_MuteNew   'tombol Suara juga mematikan winner.mp3' -Guard '[bgm, champ, winA]'
    Patch-File 'public/assets/js/arena.js' $P_HideOld  $P_HideNew   'winner.mp3 berhenti saat halaman ditutup' -Guard 'stopA(winA)'
    # C. Kelola Pemilihan
    Patch-File 'routes/web.php'             $P_RoutesRegex $P_RoutesNew '5 rute /kelola-pemilihan' -Regex -Guard 'ElectionAdminController@index'
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex    $P_NavNew    'menu "Kelola Pemilihan" (Super Admin)' -Regex -Guard "'/kelola-pemilihan'"

    Show-Step 4 'Memeriksa sintaks dan hasil'
    if ($php) {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $r = Invoke-Native $php @('-l', $f)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Say-Fail $f; Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase33test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'KELOLA_OK') { Say-Ok 'Uji layanan Kelola Pemilihan berhasil' } else { Say-Warn ('Uji layanan belum lolos: ' + $r.Output.Trim()) }
    }
    $node = Find-Tool 'node' @()
    if ($node) {
        foreach ($js in @('arena.js','ceremony.js')) {
            $r = Invoke-Native $node @('--check', (Join-Path $ProjectRoot ('public\assets\js\' + $js)))
            if ($r.Code -eq 0) { Say-Ok ($js + ' bebas kesalahan sintaks') } else { Say-Warn ($js + ' bermasalah: ' + $r.Output.Trim()) }
        }
    }
    $checks = @(
        @('public/assets/js/ceremony.js',  'chooseMode(res.data.url)',        'ceremony.js menampilkan pilihan Arena / Klasik'),
        @('app/Views/ceremony/stage.php',  'data-panel="choose"',             'stage.php punya panel pilihan'),
        @('public/assets/js/arena.js',     'NESTA-FASE33: maksimal peringkat','arena.js: peringkat maksimal 3, 2 kandidat langsung juara'),
        @('public/assets/js/arena.js',     'NESTA-FASE33: winner.mp3',        'arena.js: winner.mp3 sebelum juara 1'),
        @('app/Views/arena/show.php',      'data-win-src',                    'show.php meneruskan alamat winner.mp3'),
        @('routes/web.php',                'ElectionAdminController@index',   'rute Kelola Pemilihan terpasang'),
        @('app/Views/layouts/main.php',    "'/kelola-pemilihan'",             'menu Kelola Pemilihan terpasang')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }

    Show-Step 5 'Uji Apache dan skrip pemulihan'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        foreach ($pth in @('/kelola-pemilihan','/kelola-pemilihan/1/edit')) {
            $c = Get-HttpStatus ($baseUrl + $pth)
            if ($c -eq 302 -or $c -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') } else { Say-Warn ($pth + ' memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($a in @('/assets/css/arena-fix.css','/assets/js/arena.js','/assets/js/ceremony.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.'; $baseUrl = $candidates[0] }

    if (-not (Test-Path (Join-Path $ProjectRoot 'public\assets\sounds\winner.mp3'))) {
        Say-Warn 'winner.mp3 belum ada di public\assets\sounds. Arena memakai drumroll buatan (3,4 detik) sampai berkas itu ditaruh.'
    } else { Say-Ok 'winner.mp3 ditemukan' }

    $rs = New-RestoreScript
    Say-Ok ('Skrip pemulihan: ' + $rs)
    Write-Host ''
    Write-Host '  FASE 33 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Menu baru Super Admin: ikon panah melingkar "Kelola Pemilihan".' -ForegroundColor Green
    Write-Host ('  Jika tidak cocok, jalankan: ' + $rs) -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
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
