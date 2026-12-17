param([switch]$Portable)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Test-CompleteRuntime {
    param([string]$Path)
    return (
        (Test-Path -LiteralPath (Join-Path $Path 'node\node.exe')) -and
        (Test-Path -LiteralPath (Join-Path $Path 'node\npm.cmd')) -and
        (Test-Path -LiteralPath (Join-Path $Path 'app\az.cmd')) -and
        (Test-Path -LiteralPath (Join-Path $Path 'app\az.mjs')) -and
        (Test-Path -LiteralPath (Join-Path $Path 'app\node_modules\@azure\msal-node\package.json')) -and
        (Test-Path -LiteralPath (Join-Path $Path '.ready'))
    )
}

function Remove-OwnedTree {
    param([string]$Path, [string]$OwnerRoot)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $fullPath = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    $fullRoot = [IO.Path]::GetFullPath($OwnerRoot).TrimEnd('\') + '\'
    if (-not $fullPath.StartsWith($fullRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to remove a path outside the temporary launcher directory: $fullPath"
    }
    Remove-Item -LiteralPath $fullPath -Recurse -Force
}

$root = if ($Portable) {
    Join-Path (Split-Path ([Environment]::GetEnvironmentVariable('TEMP','User'))) 'portable-tools'
} else {
    Join-Path $env:TEMP 'azure-cli-lite'
}
$runtimePath = Join-Path $root 'runtime'
$stageRoot = $null
$npmLog = $null

try {
    if (-not (Test-Path -LiteralPath $root)) {
        New-Item -ItemType Directory -Path $root -Force | Out-Null
    }

    $firstSetup = -not (Test-CompleteRuntime -Path $runtimePath)
    if ($firstSetup) {
        if ($Portable) { Write-Host 'Node.js 起動準備中...' }
        if (Test-Path -LiteralPath $runtimePath) {
            $oldRuntime = Join-Path $root ('runtime-incomplete-' + [Guid]::NewGuid().ToString('N'))
            Move-Item -LiteralPath $runtimePath -Destination $oldRuntime | Out-Null
        }

        $stageRoot = Join-Path $root ('.b' + [Guid]::NewGuid().ToString('N').Substring(0,8))
        $payload = Join-Path $stageRoot 'runtime'
        $nodeExtract = Join-Path $stageRoot 'n'
        $repoExtract = Join-Path $stageRoot 'r'
        $cachePath = Join-Path $stageRoot 'c'
        $nodeZip = Join-Path $stageRoot 'n.zip'
        $repoZip = Join-Path $stageRoot 'r.zip'
        $npmLog = Join-Path $stageRoot 'i.log'
        $nodeDir = Join-Path $payload 'node'
        $appDir = Join-Path $payload 'app'

        New-Item -ItemType Directory -Path $payload, $nodeExtract, $repoExtract, $cachePath, $appDir -Force | Out-Null

        Add-Type -AssemblyName System.IO.Compression.FileSystem

        $releaseIndex = Invoke-RestMethod -UseBasicParsing -Uri 'https://nodejs.org/dist/index.json'
        $release = $releaseIndex | Where-Object {
            $_.lts -is [string] -and
            -not [string]::IsNullOrWhiteSpace([string]$_.lts) -and
            $_.files -contains 'win-x64-zip'
        } | Select-Object -First 1
        if ($null -eq $release) {
            throw 'Could not find an official Node.js Windows x64 LTS ZIP release.'
        }

        $nodeFile = 'node-' + [string]$release.version + '-win-x64.zip'
        $nodeUri = 'https://nodejs.org/dist/' + [string]$release.version + '/' + $nodeFile
        Invoke-WebRequest -UseBasicParsing -Uri $nodeUri -OutFile $nodeZip
        [System.IO.Compression.ZipFile]::ExtractToDirectory($nodeZip, $nodeExtract)

        $nodeSource = Get-ChildItem -LiteralPath $nodeExtract -Directory |
            Where-Object { $_.Name -match '^node-v\d+\.\d+\.\d+-win-x64$' } |
            Select-Object -First 1
        if ($null -eq $nodeSource -or -not (Test-Path -LiteralPath (Join-Path $nodeSource.FullName 'node.exe'))) {
            throw 'The official Node.js ZIP did not contain the expected Windows x64 runtime.'
        }
        Move-Item -LiteralPath $nodeSource.FullName -Destination $nodeDir | Out-Null
        Remove-Item -LiteralPath $nodeZip -Force
        Remove-OwnedTree -Path $nodeExtract -OwnerRoot $root

        Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/public-studio/azure-cli-lite/archive/refs/heads/main.zip' -OutFile $repoZip
        [System.IO.Compression.ZipFile]::ExtractToDirectory($repoZip, $repoExtract)
        $repoSource = Get-ChildItem -LiteralPath $repoExtract -Directory | Select-Object -First 1
        if ($null -eq $repoSource) {
            throw 'The GitHub source archive is empty.'
        }

        foreach ($fileName in @('az.mjs', 'az.cmd', 'package.json', 'package-lock.json')) {
            $sourceFile = Join-Path $repoSource.FullName $fileName
            if (-not (Test-Path -LiteralPath $sourceFile)) {
                throw "The GitHub source archive is missing $fileName."
            }
            Copy-Item -LiteralPath $sourceFile -Destination (Join-Path $appDir $fileName)
        }

        $npmCmd = Join-Path $nodeDir 'npm.cmd'
        if (-not (Test-Path -LiteralPath $npmCmd)) {
            throw 'The official Node.js ZIP did not include npm.cmd.'
        }

        $env:PATH = "$nodeDir;$appDir;$env:PATH"
        $previousErrorPreference = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & $npmCmd ci --prefix $appDir --cache $cachePath --registry 'https://registry.npmjs.org/' --omit=dev --ignore-scripts --no-audit --no-fund --loglevel=error *> $npmLog
            $npmExitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previousErrorPreference
        }
        if ($npmExitCode -ne 0) {
            throw "npm ci failed with exit code $npmExitCode. Details: $npmLog"
        }
        if (-not (Test-Path -LiteralPath (Join-Path $appDir 'node_modules\@azure\msal-node\package.json'))) {
            throw 'npm ci completed without the required @azure/msal-node dependency.'
        }

        $marker = [ordered]@{
            nodeVersion = [string]$release.version
            source = 'public-studio/azure-cli-lite@main'
            packageVersion = '1.0.0'
        } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText((Join-Path $payload '.ready'), $marker, (New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $false))

        Remove-Item -LiteralPath $repoZip -Force
        Remove-OwnedTree -Path $repoExtract -OwnerRoot $root
        Remove-OwnedTree -Path $cachePath -OwnerRoot $root
        Move-Item -LiteralPath $payload -Destination $runtimePath | Out-Null
        Remove-OwnedTree -Path $stageRoot -OwnerRoot $root
        $stageRoot = $null
        $npmLog = $null
    }

    $nodeDir = Join-Path $runtimePath 'node'
    $appDir = Join-Path $runtimePath 'app'
    $env:PATH = "$nodeDir;$appDir;$env:PATH"

    if ($Portable) {
        $commands = [ordered]@{
            'node.bat' = '"%~dp0runtime\node\node.exe" %*'
            'npm.bat' = '"%~dp0runtime\node\node.exe" "%~dp0runtime\node\node_modules\npm\bin\npm-cli.js" %*'
            'npx.bat' = '"%~dp0runtime\node\node.exe" "%~dp0runtime\node\node_modules\npm\bin\npx-cli.js" %*'
            'az.bat' = '"%~dp0runtime\node\node.exe" "%~dp0runtime\app\az.mjs" %*'
        }
        foreach ($name in $commands.Keys) {
            if ($name -eq 'az.bat' -and (Test-Path -LiteralPath (Join-Path $root $name)) -and (Select-String -LiteralPath (Join-Path $root $name) -Pattern '^rem AZL_PORTABLE_LAUNCHER$' -Quiet)) { continue }
            $wrapper = @('@echo off', 'setlocal DisableDelayedExpansion', 'set "PATH=%~dp0runtime\node;%~dp0;%PATH%"', $commands[$name], 'exit /b %errorlevel%')
            [IO.File]::WriteAllLines((Join-Path $root $name), $wrapper, [Text.Encoding]::ASCII)
        }
        if ($firstSetup) { Write-Host 'Node.js 起動完了。' }
        exit 0
    }

    Set-Location -LiteralPath $root
    Write-Host 'Node.js と az コマンドが利用できます。'
    & $env:ComSpec /d /k
    exit 0
}
catch {
    $failureRecord = $_
    [Console]::Error.WriteLine('azure-cli-lite launcher failed:')
    if ($failureRecord.Exception) {
        [Console]::Error.WriteLine($failureRecord.Exception.ToString())
    }
    else {
        [Console]::Error.WriteLine($failureRecord.ToString())
    }
    if ($failureRecord.ScriptStackTrace) {
        [Console]::Error.WriteLine($failureRecord.ScriptStackTrace)
    }
    if ($npmLog -and (Test-Path -LiteralPath $npmLog)) {
        [Console]::Error.WriteLine('Last npm output:')
        $logBytes = [IO.File]::ReadAllBytes($npmLog)
        if ($logBytes.Length -ge 2 -and $logBytes[0] -eq 0xFF -and $logBytes[1] -eq 0xFE) {
            $logEncoding = [Text.Encoding]::Unicode
        }
        else {
            $logEncoding = [Text.Encoding]::UTF8
        }
        $logLines = [IO.File]::ReadAllText($npmLog, $logEncoding) -split '\r?\n'
        $logLines | Select-Object -Last 40 | ForEach-Object { [Console]::Error.WriteLine($_) }
    }
    exit 1
}