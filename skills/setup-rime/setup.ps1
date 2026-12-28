[CmdletBinding()]
param(
    [string]$RimeUserDir,
    [switch]$SkipDeploy
)

$ErrorActionPreference = 'Stop'
$weaselVersion = '0.18.0.0'
$iceCommit = '1b6b7d8f02889df9a7fb17e6597bcb4b3835c8f9'

function Find-WeaselDeployer {
    foreach ($key in 'HKLM:\SOFTWARE\Rime\Weasel', 'HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel') {
        if (Test-Path -LiteralPath $key) {
            $root = (Get-ItemProperty -LiteralPath $key).WeaselRoot
            if ($root) {
                $exe = Join-Path $root 'WeaselDeployer.exe'
                if (Test-Path -LiteralPath $exe -PathType Leaf) { return $exe }
            }
        }
    }
}

if ($RimeUserDir -and -not $SkipDeploy) {
    throw '-RimeUserDir requires -SkipDeploy: Weasel deploys only to the active user directory.'
}
if (-not $SkipDeploy) {
    $deployer = Find-WeaselDeployer
    if (-not $deployer) {
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
            throw 'WinGet not found. Install Weasel 0.18.0 from https://github.com/rime/weasel/releases/tag/0.18.0 and rerun.'
        }
        & winget install --id Rime.Weasel -e --version $weaselVersion --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed with exit code $LASTEXITCODE." }
        $deployer = Find-WeaselDeployer
        if (-not $deployer) { throw 'WeaselDeployer.exe not found after installation.' }
    }
    $installation = Split-Path -Leaf (Split-Path -Parent $deployer)
    if ($installation -notin @("weasel-$($weaselVersion -replace '\.0$', '')", "weasel-$weaselVersion")) {
        Write-Warning "Could not confirm Weasel $weaselVersion from installation directory '$installation'. The installed version will not be replaced."
    }
}

if (-not $RimeUserDir) {
    $key = 'HKCU:\Software\Rime\Weasel'
    if (Test-Path -LiteralPath $key) {
        $RimeUserDir = (Get-ItemProperty -LiteralPath $key).RimeUserDir
    }
    if (-not $RimeUserDir) { $RimeUserDir = Join-Path $env:APPDATA 'Rime' }
}
$RimeUserDir = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($RimeUserDir))
$config = Join-Path $PSScriptRoot 'config'
$overrides = 'default.custom.yaml', 'weasel.custom.yaml', 'rime_ice.custom.yaml'
foreach ($file in $overrides) {
    if (-not (Test-Path -LiteralPath (Join-Path $config $file) -PathType Leaf)) {
        throw "Missing repository override: $file"
    }
}

$words = @(Get-Content -LiteralPath (Join-Path $config 'custom_words.txt') -Encoding UTF8 |
    Where-Object { $_ -notmatch '^\s*(#.*)?$' })
foreach ($word in $words) {
    if ($word -notmatch '^[^\t]+\t[a-z]+$') {
        throw "Invalid custom_words.txt entry (expected text, Tab, lowercase code): $word"
    }
}

$legacyPatch = Join-Path $RimeUserDir 'melt_eng.custom.yaml'
$moveLegacyPatch = $false
if (Test-Path -LiteralPath $legacyPatch -PathType Leaf) {
    $legacyText = Get-Content -LiteralPath $legacyPatch -Encoding UTF8 -Raw
    if ($legacyText -cmatch '^patch:\r?\n  translator/dictionary: en_custom\s*$') {
        $moveLegacyPatch = $true
    } elseif ($legacyText -match '(?m)^\s*(?:translator/)?dictionary:\s*[''"]?en_custom\b') {
        throw "Remove the old en_custom dictionary override from '$legacyPatch' before rerunning. Keep any unrelated settings."
    }
}

$stage = Join-Path ([IO.Path]::GetTempPath()) "bootstrap-rime-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    $zip = Join-Path $stage 'rime-ice.zip'
    $archive = Join-Path $stage 'archive'
    Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/iDvel/rime-ice/zip/$iceCommit" -OutFile $zip
    Expand-Archive -LiteralPath $zip -DestinationPath $archive
    $source = Join-Path $archive "rime-ice-$iceCommit"
    foreach ($file in 'default.yaml', 'weasel.yaml', 'rime_ice.schema.yaml', 'rime_ice.dict.yaml',
        'cn_dicts\8105.dict.yaml', 'melt_eng.schema.yaml', 'en_dicts\en.dict.yaml', 'en_dicts\en_ext.dict.yaml',
        'opencc\emoji.json', 'lua\corrector.lua', 'custom_phrase.txt') {
        if (-not (Test-Path -LiteralPath (Join-Path $source $file) -PathType Leaf)) {
            throw "Incomplete upstream archive: $file"
        }
    }
    $files = @(Get-ChildItem -LiteralPath $source -File -Filter '*.yaml' | Select-Object -ExpandProperty Name)
    foreach ($directory in 'cn_dicts', 'en_dicts', 'opencc', 'lua') {
        $files += @(Get-ChildItem -LiteralPath (Join-Path $source $directory) -File -Recurse |
            ForEach-Object { $_.FullName.Substring($source.Length + 1) })
    }
    $files += 'custom_phrase.txt'
    foreach ($file in $overrides) {
        $destination = Join-Path $source $file
        Copy-Item -LiteralPath (Join-Path $config $file) -Destination $destination -Force
    }
    $files += $overrides
    if ($words.Count -gt 0) {
        $extension = Join-Path $source 'en_dicts\en_ext.dict.yaml'
        [IO.File]::AppendAllText($extension, "`n" + ($words -join "`n") + "`n")
    }

    $backup = Join-Path $RimeUserDir "bootstrap-backup-$((Get-Date).ToString('yyyyMMdd-HHmmss'))-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
    $changed = foreach ($file in $files) {
        $destination = Join-Path $RimeUserDir $file
        if (Test-Path -LiteralPath $destination) {
            if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
                throw "Expected a file at '$destination'."
            }
            if ($file -eq 'custom_phrase.txt' -or
                (Get-FileHash -LiteralPath $destination).Hash -eq (Get-FileHash -LiteralPath (Join-Path $source $file)).Hash) { continue }
            $saved = Join-Path $backup $file
            New-Item -ItemType Directory -Path (Split-Path -Parent $saved) -Force | Out-Null
            Copy-Item -LiteralPath $destination -Destination $saved
        }
        $file
    }
    if ($moveLegacyPatch) {
        New-Item -ItemType Directory -Path $backup -Force | Out-Null
        Move-Item -LiteralPath $legacyPatch -Destination $backup
    }
    if (Test-Path -LiteralPath $backup) { Write-Host "Backed up changed files to $backup" }
    foreach ($file in $changed) {
        $destination = Join-Path $RimeUserDir $file
        New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination $destination -Force
    }
    Write-Host "Rime configuration staged in $RimeUserDir"

    if (-not $SkipDeploy) {
        $process = Start-Process -FilePath $deployer -ArgumentList '/deploy' -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Weasel deployment exited with code $($process.ExitCode)." }
        $build = Join-Path $RimeUserDir 'build'
        $schema = Join-Path $build 'rime_ice.schema.yaml'
        if (-not (Test-Path -LiteralPath (Join-Path $build 'rime_ice.table.bin') -PathType Leaf) -or
            -not (Test-Path -LiteralPath (Join-Path $build 'melt_eng.table.bin') -PathType Leaf) -or
            -not (Test-Path -LiteralPath (Join-Path $build 'melt_eng.prism.bin') -PathType Leaf) -or
            -not (Test-Path -LiteralPath $schema -PathType Leaf) -or
            -not (Select-String -LiteralPath $schema -Pattern '^  dictionary: melt_eng$' -Quiet) -or
            -not (Test-Path -LiteralPath (Join-Path $build 'rime_ice.prism.bin') -PathType Leaf)) {
            throw "Expected compiled Rime Ice files not found in '$build'. Check the logs under '$env:TEMP\rime.weasel'."
        }
        if (Select-String -LiteralPath $schema -Pattern 'english_exact_first|abbrev/' -Quiet) {
            throw "English-first sorting or abbreviated Pinyin is still enabled in '$schema'."
        }
        Write-Host 'Weasel produced the expected schema and dictionary. Confirm input in Notepad.'
    }
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
