# Intruvis Remote for Windows x64

## Build environment

Use the fork's pinned submodules (`git submodule update --init --recursive`), Cargo.lock,
Rust 1.75.0 for x86_64-pc-windows-msvc, VS 2022 Build Tools with Desktop C++ and
Windows SDK, LLVM 15 (including llvm-readobj), Flutter 3.24.5 and Python 3.12.
Set VCPKG_ROOT to the vcpkg checkout and LIBCLANG_PATH to LLVM's bin directory.
Use the existing classic x64-windows-static installation under VCPKG_ROOT with
the versions and FFmpeg overlay in vcpkg.json and res/vcpkg. Preserve the
working RustDesk custom engine in the Flutter SDK at
`bin/cache/artifacts/engine/windows-x64-release/flutter_windows.dll`.
The script checks the SHA-256 of the engine from the working installation.

Use the matching pre-generated native bindings from the trusted build workspace
(bridge SDK Flutter 3.22.3, flutter_rust_bridge_codegen 1.80.1). The three files
checked by the script are ignored by Git. For a fresh checkout,
[corresponding-source.md](corresponding-source.md) explains how to generate them
and get the custom engine. No bridge
generation or SDK upgrade is performed. Keep the Flutter package cache and
existing dependencies available. Run from PowerShell in the repository root.

```powershell
python -m pip install --only-binary=:all: --require-hashes -r .github/requirements/portable-pack.txt
.\scripts\build-intruvis-windows.ps1
```

The wrapper runs `python build.py --portable --flutter --skip-portable-pack --hwcodec --vram`.
It stages the x64 Release runner, DLLs, Flutter data, LICENCE and native notices
under target, then invokes libs/portable/generate.py and its locked Cargo build.
It verifies both PE files and prints the SHA-256 of `dist/Intruvis-Remote.exe`.
Only use the output after a successful run. Development builds use Brotli
level 6 and identify themselves as development in About. Do not distribute them.
The script does not sign, publish or install anything.

## Runtime checks

The Windows Flutter policy in src/intruvis.rs enforces local approval and fixes
both server options to remote.intruvis.com and the supplied public verification
key. Change them there and rebuild to rotate infrastructure. Never include a
server private key. Verify the public key against the server before release.
The launcher extracts under %LOCALAPPDATA%\intruvis-remote. Configuration and
logs use the Intruvis Remote application name. Portable elevation is temporary.

1. Run `cargo test --locked --release --lib --features hwcodec,vram,flutter intruvis::tests`.
2. On clean Windows x64, copy only the EXE, start twice and verify extraction,
   the About links, version, no installer and no runtime prerequisite prompts.
3. Repeat with stock RustDesk running. Compare its files, processes, service,
   registry and named pipes before and after. Verify distinct IDs and independent
   settings, no new startup entries or persistent services, and no upstream updates.
4. Use an upstream technician client on the same infrastructure. Test rejection,
   approval, portable UAC elevation, direct connection and a relay-only network.
   Verify an unavailable host or mismatched key prevents registration without
   contacting public RustDesk servers. Close the app and verify access ends.

The approved IS artwork lives in flutter/windows/runner/resources/app_icon.ico,
res/icon.ico and flutter/assets/icon.png. The PNG is also used for the Windows
tray fallback and extraction screen. The upstream loading animation is retained.
When changing the portable icon, rebuild the packer resources before packaging.

## Release and redistribution

Build with `.\scripts\build-intruvis-windows.ps1 -Release` from a clean, reviewed
commit. Release mode uses Brotli level 11 and embeds the full Git revision in
About. Before distribution verify that the link to
https://github.com/Romanenkostan/rustdesk/tree/<revision> is publicly accessible.
Record the SHA-256 of the distributed file, and check it again after signing.

Next to the download, link to that revision and to the [AGPLv3](../LICENCE). Keep the
source available for as long as the program is offered, and give technicians the same
link, since they cannot see the host's About screen. If a third-party source listed in
[corresponding-source.md](corresponding-source.md) disappears, publish a copy.

Preserve existing copyrights, modification notices and dates, and add new dates to
[NOTICE.md](../NOTICE.md). After changing dependencies or NOTICE.md, run
`python scripts/generate-third-party-notices.py` to update the notices in About.

Do not add printer drivers, virtual display drivers or proprietary Pro components
without reviewing their terms. H.264 and HEVC patents are separate from copyright
licences. Keep this fork independent of QB2. No RustDesk endorsement is implied.
