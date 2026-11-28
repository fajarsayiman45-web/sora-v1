<?php
// NESTA-FASE02
declare(strict_types=1);

// Autoloader cadangan untuk namespace App\ (jika vendor/ belum lengkap)
spl_autoload_register(static function (string $class): void {
    $prefix = 'App\\';
    if (strncmp($class, $prefix, strlen($prefix)) !== 0) {
        return;
    }
    $file = base_path('app/' . str_replace('\\', '/', substr($class, strlen($prefix))) . '.php');
    if (is_file($file)) {
        require_once $file;
    }
});

function base_url(): string
{
    $dir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/index.php'));
    return rtrim($dir, '/');
}

function url(string $path = '/'): string
{
    return base_url() . '/' . ltrim($path, '/');
}

function redirect(string $path): never
{
    header('Location: ' . url($path));
    exit;
}

function flash(string $key, ?string $value = null): ?string
{
    if ($value !== null) {
        $_SESSION['_flash'][$key] = $value;
        return null;
    }
    $v = $_SESSION['_flash'][$key] ?? null;
    unset($_SESSION['_flash'][$key]);
    return $v;
}

function old(string $key): string
{
    return (string) ($_SESSION['_old'][$key] ?? '');
}

function csrf_token(): string
{
    if (empty($_SESSION['_csrf'])) {
        $_SESSION['_csrf'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['_csrf'];
}

function csrf_field(): string
{
    return '<input type="hidden" name="_token" value="' . e(csrf_token()) . '">';
}

function auth_user(): ?array
{
    return $_SESSION['auth'] ?? null;
}

// Hanya REMOTE_ADDR. Header X-Forwarded-For mudah dipalsukan, jangan dipercaya.
function client_ip(): string
{
    return substr((string) ($_SERVER['REMOTE_ADDR'] ?? ''), 0, 45);
}

function abort(int $code, string $message = ''): never
{
    \App\Helpers\View::error($code, $message);
    exit;
}

/** Visi/Misi: tiap butir bernomor (1. 2. 3.) tampil satu baris sendiri. NESTA-FASE37 */
function vm_lines(?string $text): string
{
    $text = trim((string) $text);
    if ($text === '') {
        return '';
    }
    $parts = preg_split('/\R+|\s+(?=\d{1,2}[.)]\s)/u', $text) ?: [$text];
    $out = '';
    foreach ($parts as $p) {
        $p = trim($p);
        if ($p === '') {
            continue;
        }
        if (preg_match('/^(\d{1,2})[.)]\s*(.+)$/us', $p, $m)) {
            $out .= '<div class="vm-li"><span class="vm-n">' . e($m[1]) . '</span><span class="vm-t">' . e($m[2]) . '</span></div>';
        } else {
            $out .= '<div class="vm-p">' . e($p) . '</div>';
        }
    }
    return $out;
}