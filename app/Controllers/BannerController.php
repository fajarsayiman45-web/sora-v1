<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\BannerService;
use App\Services\CardAssetService;

/** Banner Dashboard Pemilihan. Mengelola: Super Admin. Menampilkan gambar: semua pengguna panel yang login. */
final class BannerController
{
    public function index(): void
    {
        $rows = [];
        foreach (Election::all() as $r) {
            $r['bn'] = BannerService::count((int) $r['id']);
            $rows[] = $r;
        }
        View::render('banners/index', ['title' => 'Banner Pemilihan', 'rows' => $rows], 'main');
    }

    public function manage(string $id): void
    {
        $e = $this->election($id);
        View::render('banners/manage', [
            'title' => 'Banner Pemilihan',
            'e'     => $e,
            'items' => BannerService::list((int) $e['id']),
        ], 'main');
    }

    public function upload(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = Input::str('back') === 'election' ? '/elections/' . $eid : '/banners/' . $eid;
        $kind = Input::str('kind');
        if (!isset(BannerService::KINDS[$kind])) {
            $kind = 'banner';
        }
        $cap   = mb_substr((string) preg_replace('/\s+/u', ' ', Input::str('caption')), 0, 80);
        $files = self::files('banner');
        if (!$files) {
            flash('error', 'Pilih minimal satu gambar.');
            redirect($back);
        }

        $room = BannerService::MAX - BannerService::count($eid);
        $ok   = 0;
        $errs = [];
        foreach ($files as $f) {
            if ($ok >= $room) {
                $errs[] = 'Batas ' . BannerService::MAX . ' gambar per pemilihan tercapai.';
                break;
            }
            $err   = null;
            $saved = CardAssetService::save($f, 'background', $err);
            if ($err !== null) {
                $errs[] = ($f['name'] !== '' ? $f['name'] : 'Gambar') . ': ' . $err;
                continue;
            }
            if ($saved !== null) {
                BannerService::add($eid, $saved, $kind, $cap);
                $ok++;
            }
        }
        if ($ok > 0) {
            AuditService::log('banner_uploaded', 'election', (string) $eid, $ok . ' banner diunggah untuk ' . $e['election_code']);
            flash('success', $ok . ' gambar ditambahkan.');
        }
        if ($errs) {
            flash('error', implode("\n", $errs));
        }
        redirect($back);
    }

    public function remove(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $file = Input::str('file');
        if (BannerService::remove($eid, $file)) {
            CardAssetService::delete($file);
            AuditService::log('banner_removed', 'election', (string) $eid, 'Banner dihapus dari ' . $e['election_code']);
            flash('success', 'Gambar dihapus.');
        }
        redirect('/banners/' . $eid);
    }

    public function move(string $id): void
    {
        $e   = $this->election($id);
        $dir = Input::str('dir') === 'up' ? 'up' : 'down';
        BannerService::move((int) $e['id'], Input::str('file'), $dir);
        redirect('/banners/' . (int) $e['id']);
    }

    public function media(string $name): void
    {
        if (!BannerService::isUsed($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    /** @return array<int,array{name:string,tmp_name:string,error:int,size:int}> */
    private static function files(string $key): array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error'])) {
            return [];
        }
        $out = [];
        if (is_array($f['error'])) {
            foreach ($f['error'] as $i => $er) {
                if ((int) $er === UPLOAD_ERR_NO_FILE) {
                    continue;
                }
                $out[] = [
                    'name'     => (string) ($f['name'][$i] ?? ''),
                    'tmp_name' => (string) ($f['tmp_name'][$i] ?? ''),
                    'error'    => (int) $er,
                    'size'     => (int) ($f['size'][$i] ?? 0),
                ];
            }
        } elseif ((int) $f['error'] !== UPLOAD_ERR_NO_FILE) {
            $out[] = ['name' => (string) $f['name'], 'tmp_name' => (string) $f['tmp_name'], 'error' => (int) $f['error'], 'size' => (int) $f['size']];
        }
        return $out;
    }
}