# Copyright (C) 2026 Intruvis Systems Inc.
# SPDX-License-Identifier: AGPL-3.0-only

param([switch]$Release, [switch]$TestBuild)
$ErrorActionPreference = 'Stop'
$stage = $null
$previous = $env:INTRUVIS_REVISION
Push-Location (Join-Path $PSScriptRoot '..')
try {
    foreach ($tool in 'python','cargo','flutter','llvm-readobj','git') {
        Get-Command $tool | Out-Null
    }
    foreach ($file in 'flutter/lib/generated_bridge.dart','src/bridge_generated.rs','src/bridge_generated.io.rs') {
        if (!(Test-Path $file)) { throw "Missing generated bridge file $file" }
    }
    $env:INTRUVIS_REVISION = 'development'
    if ($Release) {
        $changes = git status --porcelain --ignore-submodules=none
        if ($LASTEXITCODE -or $changes) { throw 'Release builds require clean source and submodules' }
        $env:INTRUVIS_REVISION = git rev-parse HEAD
        if ($LASTEXITCODE) { throw 'Cannot identify source revision' }
    }
    python build.py --portable --flutter --skip-portable-pack --hwcodec --vram
    if ($LASTEXITCODE) { throw 'Application build failed' }
    $name = 'Intruvis-Remote.exe'
    $runner = 'flutter/build/windows/x64/runner/Release'
    $stage = New-Item -ItemType Directory -Path "target/intruvis-$([guid]::NewGuid())"
    Copy-Item "$runner/data" $stage.FullName -Recurse
    Copy-Item "$runner/*.dll","$runner/$name",'LICENCE' $stage.FullName
    $notices = New-Item -ItemType Directory -Path "$stage/licenses"
    Copy-Item 'NOTICE.md','flutter/assets/third_party_notices.txt' $notices.FullName
    $flutter = Split-Path (Get-Command flutter).Source
    Copy-Item "$flutter/cache/artifacts/engine/windows-x64-release/license.windows_flutter.md" $notices.FullName
    foreach ($lib in 'amd-amf','aom','ffmpeg','ffnvcodec','libjpeg-turbo','libvpx','libyuv','mfx-dispatch','opus') {
        Copy-Item "$env:VCPKG_ROOT/installed/x64-windows-static/share/$lib/copyright" "$notices/$lib.txt"
    }
    $engine = Get-FileHash "$stage/flutter_windows.dll"
    if ($engine.Hash -ne '295D3767A5E5C4017F4877E67A4A8926178ECDFBB1196C3BD21EC5F5097F5ED3') {
        throw 'Unexpected Flutter engine. Verify the pinned Windows x64 custom engine.'
    }
    foreach ($file in "$stage/librustdesk.dll","$stage/dylib_virtual_display.dll","$stage/data/app.so") {
        if (!(Test-Path $file)) { throw "Missing $file" }
    }
    if ($Release) {
        $changes = git status --porcelain --ignore-submodules=none
        if ($LASTEXITCODE -or $changes) { throw 'Source changed during build' }
    }
    $level = if ($Release) { 11 } else { 6 }
    python libs/portable/generate.py -f $stage.FullName -o libs/portable -e $name -l $level
    if ($LASTEXITCODE) { throw 'Portable packaging failed' }
    $packer = 'target/release/rustdesk-portable-packer.exe'
    foreach ($file in "$stage/$name",$packer) {
        $info = (Get-Item $file).VersionInfo
        if ($info.ProductName -ne 'Intruvis Remote' -or $info.CompanyName -ne 'Intruvis Systems Inc.' -or $info.OriginalFilename -ne $name) {
            throw "Incorrect metadata in $file"
        }
        $header = llvm-readobj --file-headers $file
        if ($LASTEXITCODE -or !($header -match 'IMAGE_FILE_MACHINE_AMD64')) { throw "Invalid x64 binary $file" }
    }
    New-Item -ItemType Directory -Force dist | Out-Null
    if ($TestBuild) { $name = 'Intruvis-Remote-test.exe' }
    Copy-Item $packer "dist/$name" -Force
    Write-Output "Source revision $env:INTRUVIS_REVISION"
    Get-FileHash "dist/$name" | Format-List
} finally {
    if ($stage -and $stage.Parent.FullName -eq (Resolve-Path target).Path -and
            $stage.Name -match '^intruvis-[a-f0-9-]{36}$') {
        Remove-Item -LiteralPath $stage.FullName -Recurse -Force
    }
    $env:INTRUVIS_REVISION = $previous
    Pop-Location
}
