$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$compiler = $env:DAOMAI
if (-not $compiler) { $compiler = 'daomai' }
$tests = @(
    'test_font_slots',
    'test_font_family',
    'test_font_packed',
    'test_font_pixel',
    'test_text_width_cache',
    'test_thai_shape',
    'test_text_hint',
    'test_family_style'
)

Push-Location $repo
try {
    foreach ($name in $tests) {
        $output = @(& $compiler run --native --mem-stats --path . "tests/$name.tg" 2>&1)
        $code = $LASTEXITCODE
        $output | ForEach-Object { Write-Host $_ }
        if ($code -ne 0) { throw "$name failed (exit $code)" }
        $memory = @($output | Where-Object { $_ -match '^mem: alloc=' })
        if ($memory.Count -eq 0 -or $memory[-1] -notmatch '\blive=0\b') {
            throw "$name did not report live=0"
        }
    }
} finally {
    Pop-Location
}
