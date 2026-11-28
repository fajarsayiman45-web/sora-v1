<?php
declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

$autoload = base_path('vendor/autoload.php');
if (is_file($autoload)) {
    require_once $autoload;
}

// Baca file .env
if (class_exists('Dotenv\Dotenv')) {
    Dotenv\Dotenv::createImmutable(base_path())->safeLoad();
} elseif (is_file(base_path('.env'))) {
    foreach (parse_ini_file(base_path('.env'), false, INI_SCANNER_RAW) ?: [] as $k => $v) {
        $_ENV[$k] = $v;
    }
}

date_default_timezone_set(config('app.timezone', 'Asia/Jakarta'));

if (config('app.debug')) {
    ini_set('display_errors', '1');
    error_reporting(E_ALL);
} else {
    ini_set('display_errors', '0');
}

if (PHP_SAPI !== 'cli' && session_status() === PHP_SESSION_NONE) {
    ini_set('session.use_strict_mode', '1');
    session_name(config('security.session_name', 'NESTA_SESSION'));
    session_set_cookie_params([
        'lifetime' => 0,
        'path'     => '/',
        'secure'   => (bool) config('security.session_secure', false),
        'httponly' => true,
        'samesite' => 'Strict',
    ]);
    session_start();
}