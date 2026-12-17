param (
    [switch]$Clean,
    [switch]$Debug,
    [switch]$Test,
    [switch]$NoInstall,
    [switch]$Offline,
    [string]$SqlServer="ON",
    [string]$MariaDB="ON",
    [string]$Sqlite="ON",
    $BuildDir = "build"
)

function EnsureMariaDB() {
    $splitPaths = $env:PATH.Split(';')
    foreach ($path in $splitPaths) {
        if ($path -and (Test-Path $path)) {
            $mariaDbPath = Join-Path $path "libmariadb.dll"
            if (Test-Path $mariaDbPath) {
                Write-Output "Found MariaDB in $path"

                # Prepend the include path for MariaDB to PATH so CMake can find the package
                #
                $includePath = Resolve-Path (Join-Path $path "..\include")
                if ($env:PATH.IndexOf($includePath, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
                    Write-Output "Adding $includePath to `$env:PATH"
                    $env:PATH = "$includePath;$env:PATH"
                }

                return
            }
        }
    }

    Write-Warning "Warning: no MariaDB found in `$env:PATH - CMake may not be able to find the dependency"
}

if (-not (Get-Command cmake)) {
    Write-Error "CMake is not installed. Please install CMake before running this script."
    exit -1
}

# Tests run from the install directory
#
if ($Test -and $NoInstall) {
    Write-Error "-Test can't be combined with -NoInstall."
    exit -1
}

if ($Clean -and (Test-Path $BuildDir)) {
    Remove-Item -Recurse -Force $BuildDir
}

if (-not (Test-Path $BuildDir)) {
    New-Item $BuildDir -ItemType Directory
}

Set-Location $BuildDir

if ($MariaDB -eq "ON") {
    EnsureMariaDB
}

if ($Debug) {
    $buildMode = "Debug"
} else {
    $buildMode = "Release"
}

$cmakeHelp=$(cmake --help)

# -requires param : ensure that the visual studio installs have the C++ workload
#
$vsVersions=$(vswhere -property installationVersion -requires "Microsoft.VisualStudio.Component.VC.Tools.x86.x64")
foreach ($vsVersion in $vsVersions) {
    $versionMajor = [int]$vsVersion.Substring(0, $vsVersion.IndexOf("."))
    switch($versionMajor) {
        15 { $generator = "Visual Studio 15 2017" }
        16 { $generator = "Visual Studio 16 2019" }
        17 { $generator = "Visual Studio 17 2022" }
    }

    if ($generator -and -not ($cmakeHelp -match $generator)) {
        $generator = "" # Installed CMake version does not support the detected VS version
    }

    $vsInstallPath=$(vswhere -version "[$versionMajor.0,$($versionMajor+1).0)" -property installationPath)
}

if (-not $generator) {
    Write-Error "Visual Studio not found or missing C++ toolchain."
    exit -1
} else {
    Write-Output "Using generator: $generator"
}

if (-not ($env:PATH -match [System.Text.RegularExpressions.Regex]::Escape($vsInstallPath))) {
    Write-Output "Adding to PATH: $vsInstallPath"
    [System.Environment]::SetEnvironmentVariable("PATH", "$vsInstallPath;$env:PATH", [System.EnvironmentVariableTarget]::Process)
}

if ($Offline) {
    $OfflineFlag="-DEOSERV_OFFLINE=ON"
}

$SqlServerFlag="-DEOSERV_WANT_SQLSERVER=$($SqlServer)"
$MariaDBFlag="-DEOSERV_WANT_MYSQL=$($MariaDB)"
$SqliteFlag="-DEOSERV_WANT_SQLITE=$($Sqlite)"

if ($Test) {
    $BuildTestsFlag = "-DEOSERV_BUILD_TESTS=ON"
} else {
    $BuildTestsFlag = "-DEOSERV_BUILD_TESTS=OFF"
}

if ($NoInstall) {
    $target = "etheos"
} else {
    $target = "INSTALL"
}

# For building on Windows, force precompiled headers off
#
$PrecompiledHeadersFlag = "-DEOSERV_USE_PRECOMPILED_HEADERS=OFF"

cmake $SqlServerFlag $MariaDBFlag $SqliteFlag $BuildTestsFlag $PrecompiledHeadersFlag -DCMAKE_GENERATOR_PLATFORM=Win32 $OfflineFlag -G $generator ..
$tmpResult=$?
if (-not $tmpResult)
{
    Set-Location $PSScriptRoot
    Write-Error "Error during cmake generation!"
    exit $tmpResult
}

cmake --build . --config $buildMode --target $target --
$tmpResult=$?
if (-not $tmpResult)
{
    Set-Location $PSScriptRoot
    Write-Error "Error during cmake build!"
    exit $tmpResult
}

Set-Location $PSScriptRoot

if ($Test) {
    Set-Location install/test
    ./etheos_test.exe
    $testResult = $LASTEXITCODE
    Set-Location $PSScriptRoot

    if ($testResult -ne 0) {
        Write-Error "Unit tests failed!"
        exit $testResult
    }
}
