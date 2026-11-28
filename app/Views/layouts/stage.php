<?php // NESTA-FASE07 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Pembukaan Hasil') ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/ceremony.css')) ?>?v=39" rel="stylesheet">
<?= \App\Services\BrandService::head(false) ?>
</head>
<body class="stage-body">
<?= $content ?>
<?= \App\Services\BrandService::footer('fixed') ?>
<script src="<?= e(url('/assets/js/ceremony.js')) ?>?v=33"></script>
</body>
</html>