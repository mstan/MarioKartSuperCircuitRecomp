<#
Build the MarioKartSuperCircuitRecomp Windows x64 release archive.

The archive contains the stripped executable, recomp-ui assets, built-in mod
catalog, MinGW/SDL runtime DLLs, the toolchain-less overlay compiler, and a
short player README. It never contains a ROM, retail GBA BIOS, save data,
generated source, or developer configuration.

Usage:
  pwsh tools\make_release.ps1 -Version 0.0.2
#>
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$BuildDir = 'build-release',
    [string]$GbarecompRoot = '',
    [string]$RecompUiRoot = '',
    [string]$GeneratedRoot = '',
    [string]$GeneratedBiosDir = '',
    [ValidateRange(1, 32)][int]$Jobs = 4
)

$ErrorActionPreference = 'Stop'

if ($Version -notmatch '^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$') {
    throw "Version must look like 0.0.1 (received '$Version')."
}

$mingwBin = 'C:\msys64\mingw64\bin'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = (Resolve-Path (Join-Path $scriptDir '..')).Path
if (-not $GbarecompRoot) { $GbarecompRoot = Join-Path $root 'gbarecomp' }
$engine = (Resolve-Path $GbarecompRoot).Path
if (-not $RecompUiRoot) { $RecompUiRoot = Join-Path $root 'recomp-ui' }
$ui = (Resolve-Path -LiteralPath $RecompUiRoot).Path
if (-not $GeneratedRoot) { $GeneratedRoot = Join-Path $root 'generated' }
if (-not $GeneratedBiosDir) { $GeneratedBiosDir = Join-Path $engine 'src\runtime\generated_bios' }
$generatedRootPath = (Resolve-Path -LiteralPath $GeneratedRoot).Path
$generatedBiosPath = (Resolve-Path -LiteralPath $GeneratedBiosDir).Path
$git = (Get-Command git.exe).Source
if (Test-Path -LiteralPath 'C:\Program Files\Git\cmd\git.exe') {
    $git = 'C:\Program Files\Git\cmd\git.exe'
}
foreach ($entry in @(@('gbarecomp', $engine), @('recomp-ui', $ui))) {
    $pin = ((& $git -C $root ls-tree HEAD $entry[0]) -split '\s+')[2]
    $head = (& $git -C $entry[1] rev-parse HEAD).Trim()
    if ($head -ne $pin) { throw "$($entry[0]) must match pinned commit $pin" }
    if (& $git -C $entry[1] status --porcelain --untracked-files=no) {
        throw "$($entry[0]) has uncommitted tracked changes"
    }
}
$build = Join-Path $root $BuildDir
$out = Join-Path $root 'release-stage'
$target = 'MarioKartSuperCircuitRecomp'
$stageName = "$target-windows-x64-v$Version"
$stage = Join-Path $out $stageName
$zip = Join-Path $out "$stageName.zip"
$expectedSha1 = '9d327c030c3e2d9007990518594f70c3340ac56f'
$dlls = @('SDL2.dll', 'libgcc_s_seh-1.dll', 'libstdc++-6.dll', 'libwinpthread-1.dll')

foreach ($required in @(
    (Join-Path $mingwBin 'cc.exe'),
    (Join-Path $mingwBin 'c++.exe'),
    (Join-Path $mingwBin 'ninja.exe'),
    (Join-Path $mingwBin 'strip.exe'),
    (Join-Path $engine 'CMakeLists.txt'),
    (Join-Path $engine 'tools\fetch_tcc.ps1'),
    (Join-Path $root 'tools\CaptureDiagnostics.cmd'),
    (Join-Path $generatedBiosPath 'bios_recompiled.cpp'),
    (Join-Path $generatedBiosPath 'bios_recompiled.h'),
    (Join-Path $root 'recomp\launcher\boxart.tga')
)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "Required release dependency is missing: $required"
    }
}

$generated = @(Get-ChildItem -LiteralPath $generatedRootPath `
    -Filter 'recompiled_*.cpp' -File -ErrorAction SilentlyContinue)
if ($generated.Count -eq 0) {
    throw 'Generated guest shards are missing. Supply the verified ROM and run tools\regen.ps1 first.'
}

$env:PATH = "$mingwBin;$env:PATH"
New-Item -ItemType Directory -Force -Path $out | Out-Null

& "$mingwBin\cmake.exe" -S $root -B $build -G Ninja `
    -DCMAKE_C_COMPILER="$mingwBin/gcc.exe" `
    -DCMAKE_CXX_COMPILER="$mingwBin/g++.exe" `
    -DCMAKE_MAKE_PROGRAM="$mingwBin/ninja.exe" `
    -DCMAKE_BUILD_TYPE=Release `
    "-DCMAKE_CXX_FLAGS_RELEASE=-O3 -DNDEBUG" `
    -DGBARECOMP_ROOT="$engine" `
    "-DGBA_GAME_GENERATED_ROOT=$generatedRootPath" `
    "-DGBARECOMP_GENERATED_BIOS_DIR=$generatedBiosPath" `
    -DRECOMP_UI_ROOT="$ui" `
    -DGBARECOMP_RUNTIME_UI_ROOT="$ui" `
    -DGBARECOMP_NETPLAY=ON `
    -DGBARECOMP_GPU_HD_EXPERIMENT=ON `
    -DGBARECOMP_NATIVE_REGIONS=OFF `
    -DGBARECOMP_MP2K_IMPLEMENTATION=LLE `
    -DMKSC_MP2K_PROBE=OFF `
    -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF `
    -DGBARECOMP_SCANLINE_IMPLEMENTATION=HLE `
    -DGBARECOMP_HD_SAMPLER_IMPLEMENTATION=HLE `
    -DGBARECOMP_BUILD_ORACLE=OFF `
    -DGBARECOMP_MINGW_PREFIX_UNIX='/c/msys64/mingw64' `
    -DSDL2_INCLUDE_DIR='C:/msys64/mingw64/include/SDL2' `
    -DSDL2_LIBRARY='C:/msys64/mingw64/lib/libSDL2.dll.a'
if ($LASTEXITCODE -ne 0) { throw "Release configure failed ($LASTEXITCODE)." }

& "$mingwBin\cmake.exe" --build $build --target $target --parallel $Jobs
if ($LASTEXITCODE -ne 0) { throw "Release build failed ($LASTEXITCODE)." }

$exe = Join-Path $build "$target.exe"
if (-not (Test-Path -LiteralPath $exe)) { throw "Expected executable is missing: $exe" }
& (Join-Path $mingwBin 'strip.exe') $exe
if ($LASTEXITCODE -ne 0) { throw "strip failed ($LASTEXITCODE)." }
$binaryVersion = (& $exe --version).Trim()
if ($LASTEXITCODE -ne 0 -or $binaryVersion -ne "$target v$Version") {
    throw "Executable version does not match archive: '$binaryVersion' versus v$Version"
}

if (Test-Path -LiteralPath $stage) {
    $resolvedStage = (Resolve-Path -LiteralPath $stage).Path
    $resolvedOut = (Resolve-Path -LiteralPath $out).Path
    if (-not $resolvedStage.StartsWith("$resolvedOut\", [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to remove stage outside release output: $resolvedStage"
    }
    $stageItems = @(Get-Item -LiteralPath $resolvedStage) +
        @(Get-ChildItem -LiteralPath $resolvedStage -Recurse -Force)
    if ($stageItems | Where-Object {
        ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $_.Name -eq '.git'
    }) { throw 'Refusing to remove a stage containing a link or repository.' }
    Remove-Item -LiteralPath $resolvedStage -Recurse
}
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item -LiteralPath $exe -Destination $stage
Copy-Item -LiteralPath (Join-Path $root 'tools\CaptureDiagnostics.cmd') -Destination $stage
foreach ($dll in $dlls) {
    $source = Join-Path $mingwBin $dll
    if (-not (Test-Path -LiteralPath $source)) { throw "Runtime DLL is missing: $source" }
    Copy-Item -LiteralPath $source -Destination $stage
}

$assets = Join-Path $build 'assets'
$stagedBoxart = Join-Path $assets 'img\boxart.tga'
if (-not (Test-Path -LiteralPath $stagedBoxart)) {
    throw "recomp-ui launcher box art is missing: $stagedBoxart"
}
Copy-Item -LiteralPath $assets -Destination $stage -Recurse

$mods = Join-Path $root 'mods\preloaded'
if (-not (Test-Path -LiteralPath (Join-Path $mods 'packages'))) {
    throw "Preloaded mod catalog is missing: $mods"
}
Copy-Item -LiteralPath $mods -Destination (Join-Path $stage 'mods') -Recurse
Copy-Item -LiteralPath (Join-Path $root 'LICENSE') -Destination $stage
Copy-Item -LiteralPath (Join-Path $root 'PERMISSIONS.md') -Destination $stage
# Preserve the authored runtime screen model without shipping development
# recompiler metadata or any player's presentation choices.
$sourceToml = [IO.File]::ReadAllText((Join-Path $root 'game.toml'))
$video = [regex]::Match($sourceToml, '(?ms)^\[video\]\s*\r?\n(.*?)(?=^\[|\z)')
$screen = [regex]::Match($video.Groups[1].Value,
    '(?m)^\s*screen\s*=\s*"([A-Za-z0-9_-]+)"\s*(?:#.*)?$')
if (-not $video.Success -or -not $screen.Success) {
    throw 'Cannot resolve the authored video.screen for release packaging.'
}
$runtimeConfig = "[video]`nscreen = `"$($screen.Groups[1].Value)`"`n"
[IO.File]::WriteAllText((Join-Path $stage 'game.toml'), $runtimeConfig)
$fontNotices = @('LatoLatin-OFL.txt', 'NotoSansSymbols2-OFL.txt', 'OpenMoji-LICENSE.txt')
$fontNoticeStage = Join-Path $stage 'licenses/fonts'
New-Item -ItemType Directory -Force -Path $fontNoticeStage | Out-Null
foreach ($notice in $fontNotices) {
    Copy-Item -LiteralPath (Join-Path $root "tools/release-licenses/$notice") -Destination $fontNoticeStage
}

# Keep extraction private to this build when the pinned SDK is shared read-only.
$toolchainCache = Join-Path $build 'release-toolchain-cache'
New-Item -ItemType Directory -Force -Path $toolchainCache | Out-Null
$cachedTcc = Join-Path $engine 'tools\_toolchain_cache\tcc-0.9.27-win64-bin.zip'
$privateTcc = Join-Path $toolchainCache 'tcc-0.9.27-win64-bin.zip'
if ((Test-Path -LiteralPath $cachedTcc) -and -not (Test-Path -LiteralPath $privateTcc)) {
    Copy-Item -LiteralPath $cachedTcc -Destination $privateTcc
}
foreach ($entry in @(@((Join-Path $toolchainCache 'tcc_extract'), $build),
                    @((Join-Path $stage 'overlay_toolchain\tcc'), $stage))) {
    if (-not [IO.Path]::GetFullPath($entry[0]).StartsWith(
            [IO.Path]::GetFullPath($entry[1]).TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing toolchain staging outside $($entry[1])"
    }
}

& (Join-Path $engine 'tools\fetch_tcc.ps1') `
    -Toolchain (Join-Path $stage 'overlay_toolchain') -EngineRoot $engine -CacheDir $toolchainCache
if ($LASTEXITCODE -ne 0) { throw "Overlay toolchain staging failed ($LASTEXITCODE)." }
& (Get-Command python.exe).Source (Join-Path $root 'tools\collect_licenses.py') `
    $engine $ui (Join-Path $stage 'licenses') --mingw (Split-Path $mingwBin) --build-dir $build
if ($LASTEXITCODE -ne 0) { throw 'Dependency notice staging failed.' }

foreach ($requiredStaged in @(
    (Join-Path $stage 'overlay_toolchain\tcc\tcc.exe'),
    (Join-Path $stage 'overlay_toolchain\tcc\libtcc.dll'),
    (Join-Path $stage 'overlay_toolchain\include\overlay_runtime_arm.h'),
    (Join-Path $stage 'overlay_toolchain\include\overlay_abi.h'),
    (Join-Path $stage 'overlay_toolchain\include\runtime_arm_types.h')
)) {
    if (-not (Test-Path -LiteralPath $requiredStaged)) {
        throw "Overlay toolchain staging is incomplete: $requiredStaged"
    }
}

@"
# Mario Kart: Super Circuit - GBA static recompilation (Windows x64)

This v$Version preview runs the USA retail game through gbarecomp with a
recomp-ui launcher and optional enhancement mods.

This experimental build is a byproduct of developing and testing gbarecomp.
It has no affiliation with or endorsement from Nintendo.

## How to run

1. Extract this entire folder and keep its DLLs, assets, mods, and
   overlay_toolchain beside $target.exe.
2. Run $target.exe.
3. Select your legally obtained Mario Kart: Super Circuit (USA) ROM.
   Expected SHA-1: $expectedSha1
4. Select your legally obtained retail gba_bios.bin under Settings > System.
5. Open Mods to enable Higher Internal Resolution and choose 2x, 3x, 4x, 8x,
   16x, 32x, 64x or 128x. The mod starts at 4x. Higher scales are experimental;
   performance and available resolution depend on your GPU. 128x needs substantial
   memory, and GPU limits can reduce the actual output resolution. Supported hosts
   use resident GPU rendering, with a portable CPU fallback.
6. In Display, choose 16:9 or Adaptive to widen the single-player race view.
   Native (3:2) keeps side bars on a wide display. Default (Mods) retains the
   widescreen mod's choices; explicit Display choices take precedence.
   The Netplay page's view setting applies separately to online play.
7. Select PLAY.

Display, audio, input, and enhancement settings persist locally. Keyboard
defaults: arrows = D-pad, X = A, Z = B, C = L, V = R, Enter = Start,
Right Shift = Select, and Tab = fast-forward. Shift+F1-F9 saves a state;
F1-F9 loads one.

For controller diagnostics, run CaptureDiagnostics.cmd from the extracted
folder. Reproduce the problem and close the launcher normally. The helper
writes launcher-diagnostics.log beside the executable with launcher messages,
SDL version and any controller discovery messages.

The ROM and retail GBA BIOS are not included. Supply your own dumps.
Interactive play has no implicit runtime step limit; only an explicit
``--steps`` option applies a deterministic upper bound.

Project: https://github.com/mstan/MarioKartSuperCircuitRecomp
Engine: https://github.com/mstan/gbarecomp
"@ | Out-File -LiteralPath (Join-Path $stage 'README.md') -Encoding utf8

Get-Content -LiteralPath (Join-Path $root 'docs\NETPLAY.md') | Add-Content -LiteralPath (Join-Path $stage 'README.md') -Encoding utf8

$forbidden = Get-ChildItem -LiteralPath $stage -Recurse -File | Where-Object {
    $_.Extension -in @('.gba', '.sav', '.srm') -or
    $_.Name -ieq 'gba_bios.bin' -or
    $_.Name -in @(
        'rom.cfg',
        'bios.cfg',
        'config.ini',
        'keybinds.ini',
        'mods.ini',
        'state.toml'
    )
}
if ($forbidden) {
    throw "Forbidden release content detected: $($forbidden.FullName -join ', ')"
}

if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

# ZIP entry names must always use '/', regardless of the host OS.
# Compress-Archive preserves Windows backslashes, which POSIX extractors
# treat as literal filename characters rather than directory separators -- so
# a Linux / Steam Deck / Proton user gets files literally named
# "assets\fonts\LatoLatin-Regular.ttf" (and "mods\packages\..." where the
# game ships a mod catalog), the nested trees are never created, and the
# ImGui launcher finds neither its fonts nor its mods. Write portably here,
# then verify before anyone can publish it.
# (Convention ported from snesrecomp/SuperMarioWorldRecomp.)
$rzStageFull = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $stage).Path)
$rzZipFull = [IO.Path]::GetFullPath($zip)
$rzPrefix = $rzStageFull.TrimEnd('\') + '\'
$rzFiles = @(Get-ChildItem -LiteralPath $stage -File -Recurse |
    Sort-Object FullName)
$rzArchive = [IO.Compression.ZipFile]::Open(
    $rzZipFull, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($rzFile in $rzFiles) {
        $rzFull = [IO.Path]::GetFullPath($rzFile.FullName)
        if (-not $rzFull.StartsWith(
                $rzPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to archive a file outside the release stage: $rzFull"
        }
        $rzName = $rzFull.Substring($rzPrefix.Length).Replace('\', '/')
        if ($rzName.StartsWith('/') -or $rzName -match '(^|/)\.\.(/|$)') {
            throw "Unsafe ZIP entry name: $rzName"
        }
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $rzArchive, $rzFull, $rzName,
            [IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $rzArchive.Dispose()
}

# Read the archive back and reject non-portable entry names outright, so a
# regression in the writer cannot ship a Windows-only zip again.
$rzArchive = [IO.Compression.ZipFile]::OpenRead($rzZipFull)
try {
    $rzBad = @($rzArchive.Entries | Where-Object {
        $_.FullName.Contains('\') -or
        $_.FullName.StartsWith('/') -or
        $_.FullName -match '(^|/)\.\.(/|$)'
    })
    if ($rzBad.Count -ne 0) {
        throw "ZIP contains non-portable entry names: $(
            ($rzBad | ForEach-Object FullName) -join ', ')"
    }
    if ($rzArchive.Entries.Count -ne $rzFiles.Count) {
        throw "ZIP entry count mismatch: expected $($rzFiles.Count), got $(
            $rzArchive.Entries.Count)"
    }
    if ($null -eq $rzArchive.GetEntry('CaptureDiagnostics.cmd')) { throw 'Controller diagnostics helper missing from ZIP.' }
    $runtimeEntry = $rzArchive.GetEntry('game.toml')
    if ($null -eq $runtimeEntry) { throw 'Runtime presentation config missing from ZIP.' }
    $reader = [IO.StreamReader]::new($runtimeEntry.Open(), [Text.Encoding]::UTF8)
    try { $packagedConfig = $reader.ReadToEnd() } finally { $reader.Dispose() }
    if ($packagedConfig -cne $runtimeConfig) {
        throw 'ZIP runtime presentation config differs from the authored profile.'
    }
    foreach ($notice in $fontNotices) {
        if ($null -eq $rzArchive.GetEntry("licenses/fonts/$notice")) {
            throw "Bundled font notice missing from ZIP: $notice"
        }
    }
} finally {
    $rzArchive.Dispose()
}
Write-Host "--- $stageName ---"
Get-ChildItem -LiteralPath $stage | Select-Object Name, Length | Out-Host
Get-Item -LiteralPath $zip | Select-Object Name, Length | Out-Host
Get-FileHash -LiteralPath $zip -Algorithm SHA256 |
    Select-Object Algorithm, Hash, Path | Out-Host
