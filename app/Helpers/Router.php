<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Helpers;

use App\Middleware\AuthMiddleware;
use App\Middleware\CsrfMiddleware;
use App\Middleware\RoleMiddleware;

final class Router
{
    public static string $currentPath = '/';

    public function __construct(private array $routes)
    {
    }

    public function dispatch(string $method, string $uri): void
    {
        $path = rawurldecode((string) parse_url($uri, PHP_URL_PATH));
        $base = base_url();
        if ($base !== '' && strncmp($path, $base, strlen($base)) === 0) {
            $path = substr($path, strlen($base));
        }
        $path = '/' . trim($path, '/');
        self::$currentPath = $path;

        $method      = strtoupper($method);
        $pathMatched = false;

        foreach ($this->routes as $route) {
            [$verb, $pattern, $action] = $route;
            $middleware = $route[3] ?? [];
            $regex = '#^' . preg_replace('#\{[a-zA-Z_]+\}#', '([^/]+)', $pattern) . '$#';

            if (!preg_match($regex, $path, $m)) {
                continue;
            }
            $pathMatched = true;
            if ($verb !== $method) {
                continue;
            }
            array_shift($m);
            $this->runMiddleware($middleware);

            [$controller, $fn] = explode('@', $action, 2);
            $class = 'App\\Controllers\\' . $controller;
            (new $class())->$fn(...$m);
            return;
        }

        if ($pathMatched) {
            abort(405, 'Metode permintaan tidak diizinkan.');
        }
        abort(404, 'Halaman yang Anda cari tidak ditemukan.');
    }

    private function runMiddleware(array $list): void
    {
        foreach ($list as $name) {
            [$key, $arg] = array_pad(explode(':', $name, 2), 2, '');
            match ($key) {
                'auth'  => AuthMiddleware::requireLogin(),
                'guest' => AuthMiddleware::requireGuest(),
                'csrf'  => CsrfMiddleware::verify(),
                'role'  => RoleMiddleware::allow(array_filter(explode(',', $arg))),
                default => throw new \RuntimeException('Middleware tidak dikenal: ' . $key),
            };
        }
    }
}