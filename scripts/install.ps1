# Install or remove Floyy Trainer in an existing VODKA installation.
param([switch]$Remove, [string]$Vodka = "$env:LOCALAPPDATA\VODKA")
$ErrorActionPreference = 'Stop'
$dest = Join-Path $Vodka 'scripts'
if (-not (Test-Path -LiteralPath $dest -PathType Container)) {
    throw "VODKA scripts folder not found: $dest (pass -Vodka <path>)"
}

$src = Join-Path $PSScriptRoot '..\src'
if (-not (Test-Path -LiteralPath "$src\floyy_trainer.luau" -PathType Leaf)) {
    throw 'Missing src\floyy_trainer.luau. Extract the full ZIP before running this script.'
}
$files = Get-ChildItem -LiteralPath $src -Filter *.luau -File
$font = 'floyy_bahnschrift.ttf'
if ($Remove) {
    foreach ($name in (@($files.Name) + $font)) {
        $target = Join-Path $dest $name
        if (Test-Path -LiteralPath $target -PathType Leaf) {
            Remove-Item -LiteralPath $target
            "Removed $name"
        }
    }
    return
}

foreach ($file in $files) {
    Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
    "Installed $($file.Name)"
}
$winFont = Join-Path $env:WINDIR 'Fonts\bahnschrift.ttf'
if (Test-Path -LiteralPath $winFont -PathType Leaf) {
    Copy-Item -LiteralPath $winFont -Destination (Join-Path $dest $font) -Force
    "Installed $font"
} else {
    'Bahnschrift not found. The menu can use the built-in font.'
}
