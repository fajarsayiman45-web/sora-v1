<?php // NESTA-FASE02 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? \App\Services\BrandService::APP_NAME) ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
<link href="<?= e(url('/assets/css/mobile-fix.css')) ?>?v=1" rel="stylesheet">
</head>
<body class="auth-body">
<div class="bg-orb orb-1"></div>
<div class="bg-orb orb-2"></div>
<div class="bg-orb orb-3"></div>
<main class="auth-wrap">
<?= $content ?>
<?= \App\Services\BrandService::footer('card') ?>
</main>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/app.js')) ?>"></script>
</body>
</html>