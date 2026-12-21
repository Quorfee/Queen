param(
    [Parameter(Mandatory = $true)]
    [string]$ExePath,

    [Parameter(Mandatory = $true)]
    [string]$Tag,

    [string]$OutputDir = "dist",

    [string]$Publisher = $(if ($env:MSIX_PUBLISHER) { $env:MSIX_PUBLISHER } else { "CN=Quorfee" })
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "Windows executable not found at: $ExePath"
}

$repoRoot = Split-Path -Parent $PSScriptRoot

# Normalize tag (e.g. v0.4.0 or v0.4.0-rc1 -> 0.4.0.0) into strict MSIX 4-part numeric version;
# fall back to config/version in project.godot for non-semver tags like "ci".
$cleanVer = $Tag.TrimStart('v', 'V').Split('-')[0]
if ($cleanVer -notmatch '^\d+(\.\d+){1,3}$') {
    $projText = Get-Content -LiteralPath (Join-Path $repoRoot "project.godot") -Raw -Encoding UTF8
    if ($projText -match 'config/version="([^"]+)"') {
        $cleanVer = $Matches[1].Split('-')[0]
    } else {
        $cleanVer = "0.1.0"
    }
}
$parts = @($cleanVer.Split('.'))
while ($parts.Count -lt 4) { $parts += '0' }
$msixVersion = ($parts[0..3] -join '.')

$kitsRoot = "C:\Program Files (x86)\Windows Kits\10\bin"
$makeAppx = Get-ChildItem -Path $kitsRoot -Filter "makeappx.exe" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match "\\x64\\makeappx\.exe$" } |
    Sort-Object FullName -Descending |
    Select-Object -First 1

if (-not $makeAppx) {
    throw "makeappx.exe not found under $kitsRoot. Install the Windows 10/11 SDK."
}

$stageDir = Join-Path $repoRoot "build\msix-stage"
if (Test-Path -LiteralPath $stageDir) {
    Remove-Item -LiteralPath $stageDir -Recurse -Force
}
New-Item -ItemType Directory -Path (Join-Path $stageDir "Assets") -Force | Out-Null
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

Copy-Item -LiteralPath $ExePath -Destination (Join-Path $stageDir "QueenOfTheNile.exe")
Copy-Item -LiteralPath (Join-Path $repoRoot "README.md") -Destination (Join-Path $stageDir "README.md")
Copy-Item -LiteralPath (Join-Path $repoRoot "PRIVACY.md") -Destination (Join-Path $stageDir "PRIVACY.md")
Copy-Item -LiteralPath (Join-Path $repoRoot "assets\fonts\OFL-Cinzel.txt") -Destination (Join-Path $stageDir "OFL-Cinzel.txt")
Copy-Item -LiteralPath (Join-Path $repoRoot "assets\fonts\OFL-Inter.txt") -Destination (Join-Path $stageDir "OFL-Inter.txt")
Copy-Item -Path (Join-Path $repoRoot "packaging\msix\Assets\*.png") -Destination (Join-Path $stageDir "Assets")

$manifestTpl = Get-Content -LiteralPath (Join-Path $repoRoot "packaging\msix\AppxManifest.xml") -Raw -Encoding UTF8
$manifestOut = $manifestTpl.Replace("__VERSION__", $msixVersion).Replace("__PUBLISHER__", $Publisher)
[System.IO.File]::WriteAllText(
    (Join-Path $stageDir "AppxManifest.xml"),
    $manifestOut,
    (New-Object System.Text.UTF8Encoding($false))
)

$outMsix = Join-Path $OutputDir "QueenOfTheNile-$Tag-windows-x64.msix"
Write-Host "Packing MSIX ($msixVersion, Publisher=$Publisher) using $($makeAppx.FullName)..."
& $makeAppx.FullName pack /o /d $stageDir /p $outMsix
if ($LASTEXITCODE -ne 0) {
    throw "makeappx.exe failed with exit code $LASTEXITCODE"
}

if ($env:MSIX_PFX_BASE64 -and $env:MSIX_PFX_PASSWORD) {
    $signTool = Get-ChildItem -Path $kitsRoot -Filter "signtool.exe" -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match "\\x64\\signtool\.exe$" } |
        Sort-Object FullName -Descending |
        Select-Object -First 1
    if ($signTool) {
        $pfxPath = Join-Path $env:TEMP "queen-msix-sign.pfx"
        try {
            [System.IO.File]::WriteAllBytes($pfxPath, [Convert]::FromBase64String($env:MSIX_PFX_BASE64))
            & $signTool.FullName sign /fd SHA256 /a /f $pfxPath /p $env:MSIX_PFX_PASSWORD $outMsix
            if ($LASTEXITCODE -ne 0) {
                throw "signtool.exe failed with exit code $LASTEXITCODE"
            }
            Write-Host "Signed MSIX package successfully."
        } finally {
            Remove-Item -LiteralPath $pfxPath -Force -ErrorAction SilentlyContinue
        }
    }
} else {
    Write-Host "MSIX_PFX_BASE64 not configured; created unsigned MSIX (ready for Microsoft Store upload)."
}

Get-Item -LiteralPath $outMsix | Select-Object Name, Length
