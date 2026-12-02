<?php
// NESTA-FASE04
// Format: [metode, alamat, 'Controller@method', [middleware]]
// Middleware: auth, guest, csrf, role:nama_peran1,nama_peran2
return [
    // ---- Fase 02: login dan hak akses ----
    ['GET',  '/',                 'AuthController@home',               []],
    ['GET',  '/login',            'AuthController@showLogin',          ['guest']],
    ['POST', '/login',            'AuthController@login',              ['guest', 'csrf']],
    ['POST', '/logout',           'AuthController@logout',             ['auth', 'csrf']],
    ['GET',  '/password/change',  'AuthController@showChangePassword', ['auth']],
    ['POST', '/password/change',  'AuthController@changePassword',     ['auth', 'csrf']],
    ['GET',  '/dashboard',        'DashboardController@index',         ['auth', 'role:super_admin,admin,kepala_sekolah']],

    // ---- Fase 03: kelola akun (hanya Super Admin) ----
    ['GET',  '/users',                      'UserController@index',         ['auth', 'role:super_admin']],
    ['GET',  '/users/create',               'UserController@create',        ['auth', 'role:super_admin']],
    ['POST', '/users',                      'UserController@store',         ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/users/{id}/edit',            'UserController@edit',          ['auth', 'role:super_admin']],
    ['POST', '/users/{id}/update',          'UserController@update',        ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/toggle',          'UserController@toggle',        ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/reset-password',  'UserController@resetPassword', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/clear-pin',       'UserController@clearPin',      ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 03: riwayat aktivitas (hanya Super Admin) ----
    ['GET',  '/audit',            'AuditController@index',             ['auth', 'role:super_admin']],

    // ---- Fase 03: PIN rahasia (hanya Kepala Sekolah) ----
    ['GET',  '/pin',              'PinController@show',                ['auth', 'role:kepala_sekolah']],
    ['POST', '/pin',              'PinController@save',                ['auth', 'role:kepala_sekolah', 'csrf']],

    // ---- Fase 04: pemilihan (Super Admin dan Admin/Panitia) ----
    ['GET',  '/active-election',             'ElectionController@active',  ['auth', 'role:admin']],
    ['GET',  '/elections',                   'ElectionController@index',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/create',            'ElectionController@create',  ['auth', 'role:super_admin,admin']],
    ['POST', '/elections',                   'ElectionController@store',   ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/copy',         'ElectionController@copy',   ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/elections/{id}/demo-election/randomize', 'ElectionController@randomizeDemoElection', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/elections/{id}/pramuka-demo/reset', 'ElectionController@resetPramukaDemo', ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/elections/{id}',              'ElectionController@show',    ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/edit',         'ElectionController@edit',    ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/update',       'ElectionController@update',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/status',       'ElectionController@status',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/delete',       'ElectionController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 04: pilihan di surat suara dan calonnya ----
    ['GET',  '/elections/{id}/categories/create',                'CategoryController@create',  ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/categories',                       'CategoryController@store',   ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/categories/{cid}/edit',            'CategoryController@edit',    ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/categories/{cid}/update',          'CategoryController@update',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/categories/{cid}/delete',          'CategoryController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/categories/{cid}/options/create',  'CandidateController@create', ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/categories/{cid}/options',         'CandidateController@store',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/options/{oid}/edit',        'CandidateController@edit',    ['auth', 'role:super_admin']],
    ['POST', '/elections/{id}/options/{oid}/update',      'CandidateController@update',  ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/elections/{id}/options/{oid}/delete',      'CandidateController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 04: menampilkan foto calon (file ada di storage, tidak bisa dibuka langsung) ----
    ['GET',  '/media/{name}',     'MediaController@show',              []],

    // ---- Fase 04C: desain kartu login (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections/{id}/card',         'CardController@edit',        ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/card',         'CardController@save',        ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/card/copy',    'CardController@copy',        ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/card/reset',   'CardController@reset',       ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/card/print',   'CardController@printSample', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/card.css',     'CardController@css',         ['auth', 'role:super_admin,admin']],
    ['GET',  '/cards/media/{name}',          'CardController@media',       ['auth', 'role:super_admin,admin']],

    // ---- Fase 05: data pemilih (Super Admin dan Admin/Panitia) ----
    ['GET',  '/voters',                 'VoterController@index',      ['auth', 'role:super_admin,admin']],
    ['GET',  '/voters/create',          'VoterController@create',     ['auth', 'role:super_admin,admin']],
    ['POST', '/voters',                 'VoterController@store',      ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/voters/delete-all',      'VoterController@deleteAll',  ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/voters/import',          'VoterController@importForm', ['auth', 'role:super_admin,admin']],
    ['POST', '/voters/import',          'VoterController@import',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/voters/template.csv',    'VoterController@template',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/voters/{id}/edit',       'VoterController@edit',       ['auth', 'role:super_admin,admin']],
    ['POST', '/voters/{id}/update',     'VoterController@update',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/voters/{id}/toggle',     'VoterController@toggle',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/voters/{id}/delete',     'VoterController@destroy',    ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 05: pemilih per pemilihan dan QR Code ----
    ['GET',  '/elections/{id}/voters',               'ElectionVoterController@index',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/voters/add',           'ElectionVoterController@addForm', ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/voters/add',           'ElectionVoterController@add',     ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/voters/{evid}/remove', 'ElectionVoterController@remove',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/qr/generate',          'ElectionVoterController@generate', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 05: pemeriksaan QR (PUBLIK, tanpa login). Fase 06 mengubahnya menjadi halaman memilih ----
    ['GET',  '/v/{token}',              'QrController@landing',       []],

    // ---- Fase 06: halaman memilih (PUBLIK, dijaga sesi pemilih dari QR yang valid) ----
    ['GET',  '/vote',        'VotingController@ballot', []],
    ['POST', '/vote',        'VotingController@store',  ['csrf']],
    ['GET',  '/vote/done',   'VotingController@done',   []],

    // ---- Fase 06: monitoring partisipasi (Super Admin dan Admin/Panitia) ----
    ['GET',  '/monitoring',                    'MonitorController@active', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/monitor',       'MonitorController@show', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/monitor.json',  'MonitorController@data', ['auth', 'role:super_admin,admin']],

    // ---- Fase 07: pembukaan hasil (HANYA Kepala Sekolah) ----
    ['GET',  '/ceremony',                  'CeremonyController@index',     ['auth', 'role:kepala_sekolah']],
    ['GET',  '/ceremony/{id}',             'CeremonyController@stage',     ['auth', 'role:kepala_sekolah']],
    ['POST', '/ceremony/{id}/authorize',   'CeremonyController@authorize', ['auth', 'role:kepala_sekolah', 'csrf']],
    ['POST', '/ceremony/{id}/open',        'CeremonyController@open',      ['auth', 'role:kepala_sekolah', 'csrf']],

    // ---- Fase 07: halaman hasil (publik bila pemilihan sudah dibuka dan diatur publik) ----
    ['GET',  '/results/{id}',              'ResultController@show',        []],

    // ---- Fase 08: laporan PDF dan Excel ----
    ['GET',  '/reports',                          'ReportController@index',             ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/reports/{id}/participation.pdf',   'ReportController@participationPdf',  ['auth', 'role:super_admin,admin']],
    ['GET',  '/reports/{id}/participation.xlsx',  'ReportController@participationXlsx', ['auth', 'role:super_admin,admin']],
    // ---- Fase 41: daftar hadir (cetak) dan rekap hasil ----
    ['GET',  '/elections/{id}/attendance', 'AttendanceController@sheet',    ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/recap',      'AttendanceController@recap',    ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/elections/{id}/recap.pdf',  'AttendanceController@recapPdf', ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/reports/{id}/results.pdf',         'ReportController@resultsPdf',        ['auth', 'role:super_admin,admin,kepala_sekolah']],
    ['GET',  '/reports/{id}/results.xlsx',        'ReportController@resultsXlsx',       ['auth', 'role:super_admin,admin,kepala_sekolah']],

    // ---- Fase 08: backup dan sistem (HANYA Super Admin) ----
    ['GET',  '/backup',                  'BackupController@index',    ['auth', 'role:super_admin']],
    ['POST', '/backup/create',           'BackupController@create',   ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/backup/download/{name}',  'BackupController@download', ['auth', 'role:super_admin']],
    ['POST', '/backup/delete/{name}',    'BackupController@delete',   ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/system',                  'SystemController@index',    ['auth', 'role:super_admin']],
    ['POST', '/system/school',           'SystemController@saveSchool', ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 09: tampilan, latar, logo, berita acara ----
    ['GET',  '/theme.css',                'AppearanceController@theme',  []],
    ['GET',  '/brand/{name}',             'AppearanceController@media',  []],
    ['GET',  '/appearance',               'AppearanceController@index',  ['auth', 'role:super_admin']],
    ['POST', '/appearance',               'AppearanceController@save',   ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/appearance/reset',         'AppearanceController@reset',  ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/reports/{id}/minutes.pdf', 'MinutesController@pdf',       ['auth', 'role:super_admin,admin,kepala_sekolah']],

    // ---- Fase 10: latar per halaman ----
    ['GET',  '/area.css',          'BackgroundController@css',    []],
    ['GET',  '/bg/{name}',         'BackgroundController@media',  []],
    ['GET',  '/backgrounds',       'BackgroundController@index',  ['auth', 'role:super_admin']],
    ['POST', '/backgrounds',       'BackgroundController@save',   ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/backgrounds/reset', 'BackgroundController@reset',  ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 12: pantau yang belum memilih (Super Admin dan Admin/Panitia) ----
    ['GET',  '/pending',                     'PendingController@index', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/pending',      'PendingController@show',  ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/pending.csv',  'PendingController@csv',   ['auth', 'role:super_admin,admin']],

    // ---- Fase 12: dashboard pemilihan layar penuh (HANYA Kepala Sekolah) ----
    ['GET',  '/board',                       'BoardController@index',   ['auth', 'role:kepala_sekolah']],
    ['GET',  '/board/{id}',                  'BoardController@show',    ['auth', 'role:kepala_sekolah']],
    ['GET',  '/board/{id}/data',             'BoardController@data',    ['auth', 'role:kepala_sekolah']],

    // ---- Fase 15: daftar pemilih dari halaman Monitoring (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections/{id}/participants',  'ParticipantController@show', ['auth', 'role:super_admin,admin']],

    // ---- Fase 19: reset pemilihan untuk uji coba (HANYA Super Admin) ----
    ['GET',  '/reset',        'ResetController@index', ['auth', 'role:super_admin']],
    ['POST', '/reset/{id}',   'ResetController@run',   ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 22: putar ulang pembukaan hasil (HANYA Kepala Sekolah) ----
    ['GET',  '/ceremony/{id}/replay',  'CeremonyController@replay', ['auth', 'role:kepala_sekolah']],

    // ---- Fase 30: reset login Panitia dan Kepala Sekolah (HANYA Super Admin) ----
    ['GET',  '/login-reset',        'LoginResetController@index',    ['auth', 'role:super_admin']],
    ['POST', '/login-reset/{id}',   'LoginResetController@reset',    ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/login-reset-all',    'LoginResetController@resetAll', ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 31: tema ekstrakurikuler ----
    ['GET',  '/tema.css',            'ThemeController@css',   []],
    ['GET',  '/ekskul-tema',         'ThemeController@index', ['auth', 'role:super_admin']],
    ['POST', '/ekskul-tema',         'ThemeController@save',  ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/ekskul-tema/reset',   'ThemeController@reset', ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 32: Dramatic Election Arena ----
    ['GET',  '/arena-pengaturan',      'ArenaController@index',      ['auth', 'role:super_admin']],
    ['POST', '/arena-pengaturan',      'ArenaController@save',       ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/arena-live/{id}',       'ArenaController@liveToggle', ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/arena-demo',            'ArenaController@demo',       ['auth', 'role:super_admin']],
    ['GET',  '/arena/{id}',            'ArenaController@show',       []],
    ['GET',  '/arena/{id}/live',       'ArenaController@live',       ['auth', 'role:super_admin,kepala_sekolah']],
    ['GET',  '/arena/{id}/live.json',  'ArenaController@liveData',   ['auth', 'role:super_admin,kepala_sekolah']],

    // ---- Fase 33: kelola pemilihan (HANYA Super Admin) ----
    ['GET',  '/kelola-pemilihan',                'ElectionAdminController@index',   ['auth', 'role:super_admin']],
    ['GET',  '/kelola-pemilihan/{id}/edit',      'ElectionAdminController@edit',    ['auth', 'role:super_admin']],
    ['POST', '/kelola-pemilihan/{id}/update',    'ElectionAdminController@update',  ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/kelola-pemilihan/{id}/resume',    'ElectionAdminController@resume',  ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/kelola-pemilihan/{id}/delete',    'ElectionAdminController@destroy', ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 32: banner dashboard pemilihan dan pengaturan berita acara ----
    ['GET',  '/banners',                'BannerController@index',  ['auth', 'role:super_admin']],
    ['GET',  '/banners/{id}',           'BannerController@manage', ['auth', 'role:super_admin']],
    ['POST', '/banners/{id}',           'BannerController@upload', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/banners/{id}/remove',    'BannerController@remove', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/banners/{id}/move',      'BannerController@move',   ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/banner/{name}',          'BannerController@media',  ['auth']],
    ['GET',  '/minutes-setting',        'MinutesSettingController@index', ['auth', 'role:super_admin']],          // NESTA-FASE37: hanya Super Admin
    ['POST', '/minutes-setting',        'MinutesSettingController@save',  ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/minutes-setting/template', 'MinutesSettingController@saveTemplate', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/minutes-setting/template/apply', 'MinutesSettingController@applyTemplate', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/minutes-setting/reset',   'MinutesSettingController@reset', ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/minutes-logo/{name}',    'MinutesSettingController@logo',  ['auth', 'role:super_admin']],
    ['GET',  '/minutes-signature/{name}', 'MinutesSettingController@signature', ['auth', 'role:super_admin']],
    ['GET',  '/minutes-setting/preview', 'MinutesSettingController@preview', ['auth', 'role:super_admin,admin']],
];
