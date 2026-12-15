$ErrorActionPreference = "Stop"
if (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}

$WinRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$RepoRoot = Resolve-Path (Join-Path $WinRoot "..")
$OutDist = Join-Path $RepoRoot "dist\PhotoPic-Windows"
$BuildMetaPath = Join-Path $WinRoot "build_version.json"
$NativeCpp = Join-Path $WinRoot "native\photopic_wpd_helper.cpp"
$HelperBinDir = Join-Path $WinRoot "bin"
$HelperExe = Join-Path $HelperBinDir "photopic_wpd_helper.exe"
$InnoScript = Join-Path $WinRoot "scripts\photopic_installer.iss"
$SetupExe = Join-Path $RepoRoot "dist\PhotoPic-Windows-Setup.exe"

function Build-NativeWpdHelper {
    if (-not (Test-Path $NativeCpp)) {
        Write-Warning "Native WPD helper source not found at $NativeCpp"
        return $false
    }
    New-Item -ItemType Directory -Force -Path $HelperBinDir | Out-Null

    $clCmd = Get-Command cl.exe -ErrorAction SilentlyContinue
    $vcvars = $null
    if (-not $clCmd) {
        $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
        if (Test-Path $vswhere) {
            $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
            if ($vsPath) {
                $cand = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
                if (Test-Path $cand) { $vcvars = $cand }
            }
        }
    }

    Write-Host "==> Compiling native Windows WPD + Canon EOS PTP helper (photopic_wpd_helper.exe)..."
    $objOut = Join-Path $HelperBinDir "photopic_wpd_helper.obj"
    $compileLog = Join-Path $HelperBinDir "compile_wpd_helper.log"
    if ($vcvars) {
        $buildBat = Join-Path $HelperBinDir "compile_wpd_helper.cmd"
        @(
            "@echo off",
            "call `"$vcvars`" >nul",
            "if errorlevel 1 exit /b 1",
            "cl.exe /nologo /O2 /MT /EHsc /utf-8 /std:c++17 /Fo`"$objOut`" `"$NativeCpp`" /Fe`"$HelperExe`" ole32.lib oleaut32.lib uuid.lib portabledeviceguids.lib",
            "exit /b %ERRORLEVEL%"
        ) | Set-Content -Path $buildBat -Encoding ASCII
        try {
            $outLines = & cmd.exe /d /c "call `"$buildBat`"" 2>&1
            $exitCode = $LASTEXITCODE
        } finally {
            if (Test-Path $buildBat) { Remove-Item -Force $buildBat }
        }
        $outLines | Tee-Object -FilePath $compileLog | Write-Host
        if ($exitCode -ne 0 -or -not (Test-Path $HelperExe)) {
            $outLines | Select-Object -Last 20 | ForEach-Object { Write-Host "::error::$_" }
            throw "Failed to compile $HelperExe (exit code $exitCode)."
        }
    } elseif ($clCmd) {
        $outLines = & cl.exe /nologo /O2 /MT /EHsc /utf-8 /std:c++17 "/Fo$objOut" "$NativeCpp" "/Fe$HelperExe" ole32.lib oleaut32.lib uuid.lib portabledeviceguids.lib 2>&1
        $exitCode = $LASTEXITCODE
        $outLines | Tee-Object -FilePath $compileLog | Write-Host
        if ($exitCode -ne 0 -or -not (Test-Path $HelperExe)) {
            $outLines | Select-Object -Last 20 | ForEach-Object { Write-Host "::error::$_" }
            throw "Failed to compile $HelperExe (exit code $exitCode)."
        }
    } else {
        Write-Host "::error::MSVC C++ compiler (cl.exe / vcvars64.bat) not found."
        throw "MSVC C++ compiler (cl.exe / vcvars64.bat) not found; cannot build native WPD camera helper."
    }

    if (Test-Path $objOut) { Remove-Item -Force $objOut }
    if (Test-Path $compileLog) { Remove-Item -Force $compileLog }

    Write-Host "==> Running native WPD helper self-test..."
    $selfTestOut = & "$HelperExe" --self-test
    if ($LASTEXITCODE -ne 0) {
        throw "photopic_wpd_helper.exe --self-test failed (exit $LASTEXITCODE): $selfTestOut"
    }
    Write-Host "Native WPD helper self-test PASSED: $selfTestOut"
    return $true
}

Push-Location $WinRoot
try {
    $BaseVer = (Get-Content "$RepoRoot\VERSION" -Raw).Trim()
    $BuildNum = [int](git rev-list --count HEAD)
    $ShortSha = (git rev-parse --short HEAD).Trim()
    $FullVer = "$BaseVer.$BuildNum"

    @{
        version = $FullVer
        build_number = $BuildNum
        commit_sha = $ShortSha
        repository = "stevensb2003-afk/PhotoPic"
    } | ConvertTo-Json | Set-Content -Path $BuildMetaPath -Encoding UTF8

    $hasNativeHelper = Build-NativeWpdHelper

    python -m pip install --upgrade pip
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    pip install -r requirements.txt
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $pyiArgs = @(
        "--noconfirm",
        "--clean",
        "--windowed",
        "--name", "PhotoPic",
        "--icon", "$WinRoot\assets\AppIcon.ico",
        "--add-data", "$RepoRoot\assets\icons;assets\icons",
        "--add-data", "$WinRoot\assets\AppIcon.ico;assets",
        "--add-data", "$WinRoot\scripts\wpd_bridge.ps1;scripts",
        "--add-data", "$BuildMetaPath;.",
        "--collect-data", "mediapipe",
        "--hidden-import", "rawpy",
        "--hidden-import", "pillow_heif",
        "--distpath", "$RepoRoot\dist"
    )
    if ($hasNativeHelper) {
        $pyiArgs += @("--add-binary", "$HelperExe;bin")
    }
    $pyiArgs += "run_photopic.py"

    pyinstaller @pyiArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    if (Test-Path "$RepoRoot\dist\PhotoPic") {
        if (Test-Path $OutDist) { Remove-Item -Recurse -Force $OutDist }
        Rename-Item "$RepoRoot\dist\PhotoPic" "PhotoPic-Windows"
    }
    if ($hasNativeHelper -and (Test-Path $OutDist)) {
        Copy-Item -Path $HelperExe -Destination (Join-Path $OutDist "photopic_wpd_helper.exe") -Force
    }

    Write-Host "Build completed ($FullVer build $BuildNum): $OutDist\PhotoPic.exe"

    # Build one-click Inno Setup 6 Windows Installer (.exe)
    $iscc = Get-Command iscc.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue
    if (-not $iscc) {
        $defaultIscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
        if (Test-Path $defaultIscc) { $iscc = $defaultIscc }
    }
    if ($iscc -and (Test-Path $InnoScript)) {
        Write-Host "==> Building one-click Windows Installer ($SetupExe) via Inno Setup..."
        $isccOut = & "$iscc" `
            "/DMyAppVersion=$FullVer" `
            "/DSourceDir=$OutDist" `
            "/DOutputDir=$RepoRoot\dist" `
            "/DIconFile=$WinRoot\assets\AppIcon.ico" `
            "$InnoScript" 2>&1
        $isccExit = $LASTEXITCODE
        $isccOut | Write-Host
        if ($isccExit -ne 0 -or -not (Test-Path $SetupExe)) {
            $isccOut | Select-Object -Last 20 | ForEach-Object { Write-Host "::error::$_" }
            throw "Inno Setup failed to create $SetupExe (exit $isccExit)."
        }
        Write-Host "Windows Installer READY: $SetupExe"
    } else {
        Write-Warning "Inno Setup (ISCC.exe) not found; skipping PhotoPic-Windows-Setup.exe generation."
    }
}
finally {
    if (Test-Path $BuildMetaPath) { Remove-Item -Force $BuildMetaPath }
    Pop-Location
}
