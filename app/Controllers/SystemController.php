<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\SettingService;
use App\Services\SystemCheckService;

final class SystemController
{
    public function index(): void
    {
        View::render('system/check', [
            'title'  => 'Sistem',
            'check'  => SystemCheckService::run(),
            'school' => SettingService::get('school_name', ''),
        ], 'main');
    }

    public function saveSchool(): void
    {
        $name = (string) preg_replace('/\s+/u', ' ', Input::str('school_name'));
        if (mb_strlen($name) > 100) {
            flash('error', 'Nama sekolah maksimal 100 karakter.');
            redirect('/system');
        }
        SettingService::set('school_name', $name);
        AuditService::log('school_name_saved', 'setting', null, 'Mengubah nama sekolah untuk kop laporan');
        flash('success', 'Nama sekolah disimpan.');
        redirect('/system');
    }
}