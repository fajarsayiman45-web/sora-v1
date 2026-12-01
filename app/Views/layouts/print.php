<?php // NESTA-FASE04C ?>
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Cetak') ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link rel="icon" type="image/png" href="<?= e(url('/assets/images/sora.png')) ?>">
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/card.css')) ?>?v=39" rel="stylesheet">
<?php if (!empty($designCss)): ?>
<link href="<?= e($designCss) ?>" rel="stylesheet">
<?php endif; ?>
</head>
<body class="print-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/card.js')) ?>?v=3"></script>
</body>
</html>