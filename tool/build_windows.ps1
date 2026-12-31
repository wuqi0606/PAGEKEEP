#Requires -Version 7.0
<#
.SYNOPSIS
    以可重复的方式构建 Windows Release 版本，避免 CMake 首次配置卡死。

.DESCRIPTION
    本脚本固化 2026-12-31 排查出的构建规则：
    1. 清空或首次生成 build\windows 时，先用 Visual Studio 生成器预配置，并指定
       CMAKE_TRY_COMPILE_CONFIGURATION=Release，避免 MSBuild 在 Debug 编译器探测阶段
       调用 link.exe 卡死。
    2. 已有 Visual Studio CMake 缓存时只走增量配置/构建。
    3. 配置、构建均设置无进展超时，超时会结束本脚本启动的构建进程树并报告，
       避免继续等待 10 分钟的工具超时。
    4. 构建期间如果藏页正在运行，先明确报错，避免锁住构建产物导致清理失败。

.EXAMPLE
    pwsh -File tool\build_windows.ps1

.EXAMPLE
    pwsh -File tool\build_windows.ps1 -Clean
#>
[CmdletBinding()]
param(
    [switch]$Clean,
    [switch]$ConfigureOnly,
    [int]$ConfigureTimeoutSeconds = 120,
    [int]$BuildNoProgressTimeoutSeconds = 180,
    [int]$BuildTotalTimeoutSeconds = 900
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$buildRoot = Join-Path $projectRoot 'build\windows'
$buildDir = Join-Path $buildRoot 'x64'
$cacheFile = Join-Path $buildDir 'CMakeCache.txt'
$windowsDir = Join-Path $projectRoot 'windows'

$flutterRoot = 'C:\Users\Lolit\devtools\flutter-gitee'
$devTools = 'C:\Users\Lolit\devtools'
$vsCmakeBin = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin'
$cmake = Join-Path $vsCmakeBin 'cmake.exe'
$dart = Join-Path $flutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
$flutterPackageConfig = Join-Path $flutterRoot 'packages\flutter_tools\.dart_tool\package_config.json'
$flutterSnapshot = Join-Path $flutterRoot 'bin\cache\flutter_tools.snapshot'

foreach ($required in @($cmake, $dart, $flutterPackageConfig, $flutterSnapshot, $windowsDir)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "构建环境缺少必要文件：$required"
    }
}

$env:PATH = "$flutterRoot\bin;$devTools;$vsCmakeBin;$env:PATH"
$env:FLUTTER_ROOT = $flutterRoot

function Stop-ProcessTree {
    param([Parameter(Mandatory)][int]$ProcessId)

    $children = Get-CimInstance Win32_Process -Filter "ParentProcessId = $ProcessId" -ErrorAction SilentlyContinue
    foreach ($child in $children) {
        Stop-ProcessTree -ProcessId $child.ProcessId
    }
    Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue
}

function Get-FileSizeSafe {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) {
        return (Get-Item -LiteralPath $Path).Length
    }
    return 0
}

function Invoke-ProcessWithWatchdog {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][string[]]$ArgumentList,
        [Parameter(Mandatory)][string]$WorkingDirectory,
        [Parameter(Mandatory)][string]$StdoutPath,
        [Parameter(Mandatory)][string]$StderrPath,
        [Parameter(Mandatory)][int]$NoProgressTimeoutSeconds,
        [Parameter(Mandatory)][int]$TotalTimeoutSeconds,
        [Parameter(Mandatory)][string]$Label
    )

    Remove-Item -LiteralPath $StdoutPath, $StderrPath -Force -ErrorAction SilentlyContinue
    $startedAt = Get-Date
    $process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList `
        -WorkingDirectory $WorkingDirectory -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $StdoutPath -RedirectStandardError $StderrPath

    $lastBytes = -1
    $lastGrowthAt = $startedAt
    $warned = $false

    try {
        while (-not $process.HasExited) {
            Start-Sleep -Seconds 3
            $now = Get-Date
            $bytes = (Get-FileSizeSafe $StdoutPath) + (Get-FileSizeSafe $StderrPath)

            if ($bytes -gt $lastBytes) {
                $lastBytes = $bytes
                $lastGrowthAt = $now
                $warned = $false
            }

            $idleSeconds = ($now - $lastGrowthAt).TotalSeconds
            if (-not $warned -and $idleSeconds -ge 90) {
                Write-Warning "$Label 已有 $([int]$idleSeconds) 秒无新日志，正在检查是否卡住。"
                $warned = $true
            }
            if ($idleSeconds -ge $NoProgressTimeoutSeconds) {
                Stop-ProcessTree -ProcessId $process.Id
                throw "$Label 已连续 $([int]$idleSeconds) 秒无新日志，已中止。请查看 $StdoutPath / $StderrPath，并检查 cmake/MSBuild/link 是否卡住。"
            }
            if (($now - $startedAt).TotalSeconds -ge $TotalTimeoutSeconds) {
                Stop-ProcessTree -ProcessId $process.Id
                throw "$Label 超过总超时时间 ${TotalTimeoutSeconds}s，已中止。日志：$StdoutPath / $StderrPath"
            }
        }
    }
    finally {
        if (-not $process.HasExited) {
            Stop-ProcessTree -ProcessId $process.Id
        }
    }

    $process.Refresh()
    return [pscustomobject]@{
        ExitCode = $process.ExitCode
        StdoutPath = $StdoutPath
        StderrPath = $StderrPath
        ElapsedSeconds = [math]::Round(((Get-Date) - $startedAt).TotalSeconds, 1)
    }
}

function Show-LogTail {
    param([string]$Path, [int]$Tail = 20)
    if (Test-Path -LiteralPath $Path) {
        Get-Content -LiteralPath $Path -Tail $Tail -ErrorAction SilentlyContinue
    }
}

# 构建前确认没有正在运行的藏页占用产物。
$running = Get-Process -Name 'pagekeep' -ErrorAction SilentlyContinue | Where-Object {
    $_.Path -and $_.Path.StartsWith($projectRoot, [System.StringComparison]::OrdinalIgnoreCase)
}
if ($running) {
    throw "检测到正在运行的藏页（PID: $($running.Id -join ', ')），请先关闭应用再构建。"
}

if ($Clean -and (Test-Path -LiteralPath $buildRoot)) {
    Write-Host "清理 Windows 构建目录：$buildRoot"
    try {
        Remove-Item -LiteralPath $buildRoot -Recurse -Force -ErrorAction Stop
    }
    catch {
        throw "清理 build\windows 失败：$($_.Exception.Message)。请先关闭占用构建产物的进程。"
    }
}

if (Test-Path -LiteralPath $cacheFile) {
    $generatorLine = Select-String -LiteralPath $cacheFile -Pattern '^CMAKE_GENERATOR:INTERNAL=(.+)$' | Select-Object -First 1
    if ($generatorLine -and $generatorLine.Matches[0].Groups[1].Value -ne 'Visual Studio 17 2022') {
        throw "现有 CMake 缓存使用的生成器是「$($generatorLine.Matches[0].Groups[1].Value)」，不是 Visual Studio 17 2022。请使用 -Clean 重新配置。"
    }
}

$configureLog = Join-Path $buildDir 'configure.log'
$configureErr = Join-Path $buildDir 'configure.err.log'
New-Item -ItemType Directory -Path $buildDir -Force | Out-Null

Write-Host '预配置 Windows CMake（Release 探测，避免编译器探测卡死）...'
$configureArgs = @(
    '-S', "`"$windowsDir`"",
    '-B', "`"$buildDir`"",
    '-G', '"Visual Studio 17 2022"',
    '-A', 'x64',
    '-DFLUTTER_TARGET_PLATFORM=windows-x64',
    '-DCMAKE_TRY_COMPILE_CONFIGURATION=Release'
)
$configureResult = Invoke-ProcessWithWatchdog -FilePath $cmake -ArgumentList $configureArgs `
    -WorkingDirectory $projectRoot -StdoutPath $configureLog -StderrPath $configureErr `
    -NoProgressTimeoutSeconds $ConfigureTimeoutSeconds -TotalTimeoutSeconds $ConfigureTimeoutSeconds `
    -Label 'CMake 预配置'

if ($configureResult.ExitCode -ne 0) {
    Show-LogTail $configureLog
    Show-LogTail $configureErr
    throw "CMake 预配置失败，退出码 $($configureResult.ExitCode)。日志：$configureLog / $configureErr"
}
Write-Host "CMake 预配置完成（$($configureResult.ElapsedSeconds)s）。"

if ($ConfigureOnly) {
    return
}

$buildLog = Join-Path $buildDir 'flutter_build_release.log'
$buildErr = Join-Path $buildDir 'flutter_build_release.err.log'
Write-Host '开始构建 Windows Release...'
$buildArgs = @(
    "--packages=`"$flutterPackageConfig`"",
    "`"$flutterSnapshot`"",
    'build', 'windows', '--release', '--no-pub'
)
$buildResult = Invoke-ProcessWithWatchdog -FilePath $dart -ArgumentList $buildArgs `
    -WorkingDirectory $projectRoot -StdoutPath $buildLog -StderrPath $buildErr `
    -NoProgressTimeoutSeconds $BuildNoProgressTimeoutSeconds -TotalTimeoutSeconds $BuildTotalTimeoutSeconds `
    -Label 'Windows Release 构建'

Show-LogTail $buildLog
Show-LogTail $buildErr
if ($buildResult.ExitCode -ne 0) {
    throw "Windows 构建失败，退出码 $($buildResult.ExitCode)。日志：$buildLog / $buildErr"
}

$exe = Join-Path $buildDir 'runner\Release\pagekeep.exe'
if (-not (Test-Path -LiteralPath $exe)) {
    throw "构建结束但未找到产物：$exe"
}
Write-Host "Windows 构建成功（$($buildResult.ElapsedSeconds)s）：$exe"
