# Corresponding source for Intruvis Remote (Windows x64)

The source is free of charge at https://github.com/Romanenkostan/rustdesk, on the
`intruvis-remote` branch. About shows the exact commit of each release and links to it.
This page lists the other sources and the steps to build the program.

```sh
git clone --recurse-submodules https://github.com/Romanenkostan/rustdesk
git checkout <commit shown in About>
git submodule update --init --recursive
```

## Dependency revisions

| Source | Where the exact revision is recorded |
| --- | --- |
| RustDesk 1.5.5, the base version | `024d2def16a17e120197edcfcf7d0a4df330b253` |
| hbb_common, unmodified | Git submodule, `4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae` |
| Rust crates | [Cargo.lock](../Cargo.lock) |
| Dart and Flutter packages | [flutter/pubspec.lock](../flutter/pubspec.lock) |
| Native libraries and their patches | [vcpkg.json](../vcpkg.json) and [res/vcpkg](../res/vcpkg), with vcpkg at `9e593bb18ea69cc5095e012465dcd675a822ed0d` |
| Flutter 3.24.5 | https://github.com/flutter/flutter at `dec2ee5c1f98f8e84a7d5380c05eb8a3d0a81668`, with [this patch](../.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff) |
| Flutter engine | See below |

FFmpeg 7.1.1 is built under GPL version 2 or later. Its options and patches are in
[its portfile](../res/vcpkg/ffmpeg/portfile.cmake).

## Flutter engine

The program uses RustDesk's build of the engine:
https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip
(SHA-256 `ec8cabf36ee4ff24c8d98de25b00e70781eb03876265aee84d0fe554a110036e`).

Its source is https://github.com/flutter/engine at tag 3.24.5,
`a18df97ca57a249df5d8d68cd0820600223ce262`, with the changes in
[third_party/flutter-engine/patches](../third_party/flutter-engine/patches). The commit
ids inside the binaries match this revision. The engine's DEPS file pins its own
dependencies, including Dart and Skia.

To rebuild it, follow RustDesk's
[workflow](../third_party/flutter-engine/flutter-engine-windows-x64-release-build.yml),
which needs VS 2019 and depot_tools. Apply `engine-windows.diff` to src/flutter before
`gclient sync`, and the other three patches to src/flutter/third_party/dart after it. Use
LF line endings. If gclient cannot fetch json_rpc_2 or tinygltf, the same commits are at
https://github.com/dart-lang/json_rpc_2 and https://github.com/syoyo/tinygltf. The build
script checks the engine's SHA-256, so change that value when using your own build.

## Build

Tools: Rust 1.75.0 (x86_64-pc-windows-msvc), VS 2022 Build Tools with MSVC 14.44, LLVM
15.0.6, CMake, Python 3.12 and Flutter 3.24.5. Use a vcpkg path without spaces.

1. Install the native libraries from the repository root, in Git Bash:

   ```sh
   export VCPKG_DEFAULT_HOST_TRIPLET=x64-windows-static
   $VCPKG_ROOT/vcpkg install --triplet x64-windows-static --x-install-root="$VCPKG_ROOT/installed"
   ```

2. Generate the Rust and Dart bridge with Flutter 3.22.3. Git ignores the output.

   ```sh
   cargo install cargo-expand --version 1.0.95 --locked
   cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked
   sed -i 's/extended_text: 14.0.0/extended_text: 13.0.0/g' flutter/pubspec.yaml
   git apply .github/patches/flutter_3.22_bridge_pubspec.lock.diff
   (cd flutter && flutter pub get --enforce-lockfile)
   flutter_rust_bridge_codegen --rust-input ./src/flutter_ffi.rs \
     --dart-output ./flutter/lib/generated_bridge.dart \
     --c-output ./flutter/macos/Runner/bridge_generated.h
   git checkout -- flutter/pubspec.yaml flutter/pubspec.lock
   ```

3. Switch to Flutter 3.24.5. Apply the patch in the table to the SDK, and extract the
   engine zip into its `bin/cache/artifacts/engine/windows-x64-release` folder. Run
   `flutter pub get --enforce-lockfile` in the flutter folder.
4. Run the script in [windows-build.md](windows-build.md).

## Upstream licence statements

RustDesk publishes hbb_common, hwcodec, default_net, impersonate-system and
flutter_gpu_texture_renderer as parts of its AGPLv3 application, but their repositories
have no completed licence file at the revisions used. impersonate-system also appears to
derive from FULLSHADE/Auto-Elevate, which has no licence file. A missing file does not by
itself show that a component is used without permission. Intruvis distributes them as
received from RustDesk and will update its notices if upstream clarifies the terms.
