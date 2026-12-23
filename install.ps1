param([switch]$InstallOnly)
$ErrorActionPreference = 'Stop'
if (-not [Environment]::Is64BitOperatingSystem) { throw 'Нужна 64-битная Windows.' }

$version = '4.7.2-stable'
$repoUrl = 'https://codeload.github.com/allmz/toma-game/zip/refs/heads/main'
$root = if ($env:TOMA_INSTALL_DIR) { $env:TOMA_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA 'TomaGame' }
$root = [IO.Path]::GetFullPath($root)
$runtime = Join-Path $root "engine\$version"
$engine = Join-Path $runtime "Godot_v${version}_win64.exe"
$console = Join-Path $runtime "Godot_v${version}_win64_console.exe"
$versions = Join-Path $root 'versions'
$stage = Join-Path $root ("stage-" + [Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $stage, $versions, (Join-Path $root 'engine'))

try {
    if (-not (Test-Path -LiteralPath $engine)) {
        Write-Host "Загружаю Godot $version..."
        $engineZip = Join-Path $stage 'godot.zip'
        $url = "https://github.com/godotengine/godot-builds/releases/download/$version/Godot_v$version" + '_win64.exe.zip'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $engineZip
        $engineStage = Join-Path $stage 'engine'
        Expand-Archive -LiteralPath $engineZip -DestinationPath $engineStage
        $binary = Get-ChildItem -LiteralPath $engineStage -Recurse -Filter "Godot_v${version}_win64.exe" | Select-Object -First 1
        if (-not $binary) { throw 'Godot не найден в архиве.' }
        Move-Item -LiteralPath $binary.Directory.FullName -Destination $runtime
    }

    Write-Host 'Загружаю игру...'
    $gameZip = Join-Path $stage 'toma.zip'
    Invoke-WebRequest -UseBasicParsing -Uri $repoUrl -OutFile $gameZip
    $revision = (Get-FileHash -LiteralPath $gameZip -Algorithm SHA256).Hash.ToLowerInvariant()
    $gameDir = Join-Path $versions $revision
    if (-not (Test-Path -LiteralPath (Join-Path $gameDir '.toma-installed'))) {
        $projectStage = Join-Path $stage 'game'
        Expand-Archive -LiteralPath $gameZip -DestinationPath $projectStage
        $project = Get-ChildItem -LiteralPath $projectStage -Directory | Select-Object -First 1
        if (-not $project -or -not (Test-Path -LiteralPath (Join-Path $project.FullName 'project.godot'))) {
            throw 'Не найден проект Godot.'
        }
        Write-Host 'Импортирую модели, текстуры и звук...'
        & $console --headless --path $project.FullName --import
        if ($LASTEXITCODE -ne 0) { throw 'Godot не завершил импорт.' }
        [void](New-Item -ItemType File -Path (Join-Path $project.FullName '.toma-installed'))
        Move-Item -LiteralPath $project.FullName -Destination $gameDir
    }

    $launcher = Join-Path $root 'Toma.cmd'
    @(
        '@echo off'
        ('"{0}" --path "{1}" %*' -f $engine, $gameDir)
    ) | Set-Content -LiteralPath $launcher -Encoding Default
    Write-Host "Тома установлена. Повторный запуск: $launcher"
    if (-not $InstallOnly) {
        Start-Process -FilePath $engine -ArgumentList ('--path "{0}"' -f $gameDir)
    }
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Force -Recurse }
}
