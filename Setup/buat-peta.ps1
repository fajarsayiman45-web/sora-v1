param(
    [string]$Root      = 'C:\laragon\www\nesta-evoting',
    [string]$MysqlPath = '',
    [string]$DbUser    = 'root',
    [string]$DbPass    = ''
)
$ErrorActionPreference = 'Stop'
$Out = Join-Path $Root 'PROJECT-MAP.txt'
$sb  = New-Object System.Text.StringBuilder
function Add-Line([string]$t) { [void]$sb.AppendLine($t) }

Add-Line ('NESTA E-VOTING - PETA PROJECT (' + (Get-Date -Format 'yyyy-MM-dd HH:mm') + ')')

# 1. Daftar file: path | ukuran KB | fase tertinggi yang menandai file itu
Add-Line ''
Add-Line '== FILE (path | KB | fase terakhir) =='
foreach ($d in 'app','bootstrap','config','database','public\assets','routes','bin') {
    $p = Join-Path $Root $d
    if (-not (Test-Path $p)) { continue }
    Get-ChildItem $p -Recurse -File |
      Where-Object { $_.Extension -in '.php','.js','.css','.sql','.md' } |
      ForEach-Object {
        $rel  = $_.FullName.Substring($Root.Length + 1)
        $txt  = [IO.File]::ReadAllText($_.FullName)
        $max  = 0
        foreach ($m in [regex]::Matches($txt, 'NESTA-FASE(\d+)')) {
            $n = [int]$m.Groups[1].Value
            if ($n -gt $max) { $max = $n }
        }
        $kb = [math]::Round($_.Length / 1KB, 1)
        Add-Line ("{0} | {1} | fase {2}" -f $rel, $kb, $max)
      }
}

# 2. Daftar rute
Add-Line ''
Add-Line '== RUTE (metode alamat -> controller) =='
$rt = Join-Path $Root 'routes\web.php'
if (Test-Path $rt) {
    $raw = [IO.File]::ReadAllText($rt)
    foreach ($m in [regex]::Matches($raw, "\[\s*'(GET|POST)',\s*'([^']+)',\s*'([^']+)'")) {
        Add-Line ("{0} {1} -> {2}" -f $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value)
    }
}

# 3. Struktur database (opsional)
if ($MysqlPath -and (Test-Path $MysqlPath)) {
    Add-Line ''
    Add-Line '== DATABASE (tabel: kolom) =='
    $args = @('-u', $DbUser)
    if ($DbPass -ne '') { $args += ('-p' + $DbPass) }
    $args += @('-N','-B','-e',"SELECT table_name, GROUP_CONCAT(column_name ORDER BY ordinal_position SEPARATOR ',') FROM information_schema.columns WHERE table_schema='nesta_evoting' GROUP BY table_name;")
    & $MysqlPath @args 2>&1 | ForEach-Object { Add-Line ([string]$_ -replace "`t", ': ') }
}

[IO.File]::WriteAllText($Out, $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
Write-Host ('Selesai: ' + $Out) -ForegroundColor Green