<?php // NESTA-FASE41 - layout dokumen cetak (daftar hadir, rekap). CSS dari berkas, tanpa gaya sebaris (aman dari CSP). ?>
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Dokumen') ?></title>
<link rel="icon" type="image/png" href="<?= e(url('/assets/images/sora.png')) ?>">
<link href="<?= e(url('/assets/css/doc.css')) ?>?v=41" rel="stylesheet">
<link href="<?= e(url('/assets/css/' . ($css ?? 'doc-port.css'))) ?>?v=41" rel="stylesheet">
</head>
<body class="doc-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/doc.js')) ?>?v=41"></script>
</body>
</html>
