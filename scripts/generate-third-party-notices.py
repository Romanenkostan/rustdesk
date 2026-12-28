#!/usr/bin/env python3
# Copyright (C) 2026 Intruvis Systems Inc.
# SPDX-License-Identifier: AGPL-3.0-only
"""Generate the notices shipped with the Intruvis Remote Windows executable.

Run it after changing dependencies or NOTICE.md. It writes
flutter/assets/third_party_notices.txt, which is packaged and shown from About. Flutter
adds the notices of the engine and pub packages to the same page itself.
"""
import concurrent.futures
import json
import os
import pathlib
import re
import shutil
import subprocess
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
NOTICES = ROOT / 'flutter/assets/third_party_notices.txt'
SUPPLEMENT = ROOT / 'third_party/licenses'
SEPARATOR = '\n' + '=' * 80 + '\n'
TARGET = 'x86_64-pc-windows-msvc'
FEATURES = 'hwcodec,vram,flutter'
# Every binary built from Rust: librustdesk.dll with dylib_virtual_display.dll, and the packer.
CRATES = (('rustdesk', FEATURES), ('dylib_virtual_display', ''), ('rustdesk-portable-packer', ''))
NATIVE = ('amd-amf', 'aom', 'ffmpeg', 'ffnvcodec', 'libjpeg-turbo', 'libvpx', 'libyuv',
          'mfx-dispatch', 'opus')
LICENSE_FILE = re.compile(r'^(un)?(licen[cs]e|copying|copyright|notice|patents)', re.I)
SOURCE_FILE = re.compile(r'\.(rs|py|c|h|cpp)$', re.I)
SKIP_DIRS = {'.git', 'target', 'tests', 'testdata', 'examples', 'fuzz', 'benches'}
MIT = '''Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.'''
# Published without a licence file. See docs/corresponding-source.md.
UNSTATED = {'default_net', 'hwcodec', 'impersonate_system', 'flutter_gpu_texture_renderer',
              'hbb_common'}
# First-party workspace crates, covered by LICENCE or by an entry in LOCAL.
COVERED = {'base', 'clipboard', 'remote_printer', 'rustdesk', 'rustdesk-portable-packer',
           'virtual_display', 'dylib_virtual_display', 'enigo', 'scrap'}


def read(path):
    text = pathlib.Path(path).read_text('utf-8', 'replace').replace('\r\n', '\n')
    return text.lstrip('\ufeff').strip('\n')


def run(*cmd, cwd=ROOT):
    done = subprocess.run(cmd, cwd=cwd, capture_output=True, encoding='utf-8')
    if done.returncode:
        raise SystemExit(done.stderr)
    return done.stdout


def tree(package, features):
    cmd = ['cargo', 'tree', '--locked', '-p', package, '--target', TARGET, '-e', 'normal',
           '--prefix', 'none', '-f', '{p}']
    if features:
        cmd += ['--features', features]
    return {tuple(line.split()[:2]) for line in run(*cmd).splitlines() if line}


def crates():
    metadata = ['cargo', 'metadata', '--locked', '--format-version', '1', '--features', FEATURES,
                '--filter-platform', TARGET]
    with concurrent.futures.ThreadPoolExecutor() as pool:
        packages = pool.submit(run, *metadata)
        used = set().union(*pool.map(lambda c: tree(*c), CRATES))
        packages = json.loads(packages.result())['packages']
    found = [p for p in packages if (p['name'], 'v' + p['version']) in used]
    if len(found) != len(used):
        raise SystemExit('cargo metadata and cargo tree disagree')
    return sorted(found, key=lambda p: (p['name'], p['version']))


def crate_files(package):
    """Licence files in a crate, including those of the native code it bundles."""
    root = pathlib.Path(package['manifest_path']).parent
    for folder, dirs, files in os.walk(root):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for name in sorted(files):
            path = pathlib.Path(folder, name)
            relative = path.relative_to(root).as_posix()
            # zstd is offered under BSD or GPL-2.0. The BSD terms are used here.
            if package['name'] == 'zstd-sys' and relative == 'zstd/COPYING':
                continue
            # webm repeats the libwebm files that webm-sys, a package inside it, carries.
            if package['name'] == 'webm' and relative.startswith('src/sys/'):
                continue
            named = LICENSE_FILE.match(name) or path.parent.name.lower() == 'licenses'
            if named and not SOURCE_FILE.search(name):
                yield relative, read(path)


def header_comment(path, start, end):
    """The licence comment at the top of a source file that has no separate text."""
    text = read(path)
    block = text[text.index(start):]
    block = block[:block.index(end) + len(end)]
    return '\n'.join(re.sub(r'^\s*(//|\*)\s?', '', line).rstrip() for line in block.splitlines())


def rust_entries(packages):
    supplement = json.loads(read(SUPPLEMENT / 'rust/index.json'))
    unstated, entries, stale = [], [], set(supplement)
    for package in packages:
        name = f"{package['name']} {package['version']}"
        if package['name'] in UNSTATED:
            unstated.append(name)
            continue
        if package['name'] in COVERED:
            continue
        licence = package['license'] or package['license_file']
        texts = [text for _, text in crate_files(package)]
        extra = supplement.get(name)
        if extra:
            stale.discard(name)
            texts += [read(SUPPLEMENT / 'rust' / f) for f in extra.get('files', ())]
            if 'copyright' in extra:
                texts.append(f"{extra['copyright']}\n\n{MIT}")
        if not texts:
            raise SystemExit(f'No licence text for {name}. Add it to third_party/licenses/rust')
        entries += [([name], f"Licence: {licence}\n\n{text}") for text in texts]
    if stale:
        raise SystemExit(f'Unused entries in third_party/licenses/rust/index.json: {sorted(stale)}')
    return unstated, entries


def checkout(packages, name):
    return pathlib.Path(next(p for p in packages if p['name'] == name)['manifest_path']).parent


def native_entries(packages, vcpkg):
    entries = []
    shared = vcpkg / 'installed/x64-windows-static/share'
    for port in NATIVE:
        spdx = json.loads(read(shared / port / 'vcpkg.spdx.json'))
        version = next(p['versionInfo'] for p in spdx['packages'] if p['SPDXID'] == 'SPDXRef-port')
        entries.append(([f'{port} {version}'], read(shared / port / 'copyright')))
        extra = SUPPLEMENT / 'native' / port
        for path in sorted(extra.iterdir()) if extra.is_dir() else ():
            entries.append(([f'{port} {version}'], f'{path.name}\n\n{read(path)}'))
    externals = checkout(packages, 'hwcodec') / 'externals'
    end = 'SOFTWARE.'
    entries.append((['AMF SDK sources 1.4.35 (in hwcodec)'], header_comment(
        externals / 'AMF_v1.4.35/amf/public/common/AMFFactory.cpp', '// Notice Regarding', end)))
    entries.append((['Intel Media SDK headers 22.5.4 (in hwcodec)'], header_comment(
        externals / 'MediaSDK_22.5.4/api/include/mfxdefs.h', '// Copyright', end)))
    for name in ('nvEncodeAPI.h', 'dynlink_loader.h'):
        entries.append((['nv-codec-headers 12.1.14.0 (in hwcodec)'], header_comment(
            externals / 'nv-codec-headers_n12.1.14.0/include/ffnvcodec' / name,
            ' * Copyright', end)))
    rust = pathlib.Path(run('rustc', '--print', 'sysroot').strip()) / 'share/doc/rust'
    entries += [(['Rust standard library 1.75.0'], read(rust / n))
                for n in ('COPYRIGHT', 'LICENSE-MIT', 'LICENSE-APACHE')]
    return entries


def local_entries():
    """Third-party code kept in this repository."""
    apache = read(SUPPLEMENT / 'rust/nokhwa/LICENSE')
    popup = read(ROOT / 'flutter/lib/desktop/widgets/material_mod_popup_menu.dart')
    flutter = pathlib.Path(shutil.which('flutter')).parent.parent
    freerdp = header_comment(ROOT / 'libs/clipboard/src/windows/wf_cliprdr.c',
                             ' * FreeRDP', 'under the License.')
    return [
        (['FreeRDP clipboard (libs/clipboard)'], f'{freerdp}\n\n{apache}'),
        (['scrap (libs/scrap)'], f'Copyright (c) Ram Kaniyur <quadrupleslap@gmail.com>\n\n{MIT}'),
        (['enigo (libs/enigo)'], read(ROOT / 'libs/enigo/LICENSE')),
        (['Flutter popup menu (flutter/lib/desktop/widgets)'],
         '\n'.join(popup.splitlines()[:3]).replace('// ', '') + '\n\n' + read(flutter / 'LICENSE')),
        (['Material Icons font (subset)'],
         'Material Icons by Google, https://fonts.google.com/icons\n'
         'The Flutter build tool removes unused glyphs from the font.\n\n'
         + read(SUPPLEMENT / 'native/material-icons/LICENSE')),
    ]


def pub_entries():
    """Notices of pub packages that Flutter does not pick up correctly."""
    lock = read(ROOT / 'flutter/pubspec.lock')
    sources = {}
    for block in re.split(r'\n(?=  \w)', lock):
        name = re.match(r'  (\w+):', block)
        field = dict(re.findall(r'^\s+([\w-]+): "?([^"\n]+)"?$', block, re.M))
        if name and field.get('source') in ('hosted', 'git'):
            sources[name[1]] = field['version']
    # Packages reachable without dev_dependencies.
    text = run(shutil.which('flutter'), 'pub', 'deps', '--no-dev', '--style=compact',
               cwd=ROOT / 'flutter')
    used = re.findall(r'^- (\w+) \S+', text, re.M)
    config = json.loads(read(ROOT / 'flutter/.dart_tool/package_config.json'))
    roots = {p['name']: p['rootUri'] for p in config['packages']}
    unstated, entries = [], []
    for name in sorted(set(used) & set(sources)):
        root = pathlib.Path(urllib.request.url2pathname(urllib.parse.urlparse(roots[name]).path))
        text = read(root / 'LICENSE')
        if name in UNSTATED:
            unstated.append(f'{name} {sources[name]}')
        elif text == '../LICENSE':
            entries.append(([name], read(SUPPLEMENT / 'native/uni_links/LICENSE')))
        elif 'TODO' in text[:80]:
            raise SystemExit(f'{name} ships a placeholder licence')
    return unstated, entries


def render_notices(entries):
    merged = {}
    for names, text in entries:
        text = text.replace('\f', '\n').strip()
        if SEPARATOR.strip() in text.splitlines():
            text = text.replace(SEPARATOR.strip(), '-' * 79)
        merged.setdefault(text, []).extend(n for n in names if n not in merged.get(text, ()))
    return SEPARATOR.join('\n'.join(names) + '\n\n' + text for text, names in merged.items()) + '\n'


def main():
    with concurrent.futures.ThreadPoolExecutor() as pool:
        pub = pool.submit(pub_entries)
        packages = crates()
        pub_unstated, pub_texts = pub.result()
    unstated, rust = rust_entries(packages)
    native = native_entries(packages, pathlib.Path(os.environ['VCPKG_ROOT']))
    entries = [(['Intruvis Remote (modified version of RustDesk)'],
                f"{read(ROOT / 'NOTICE.md')}\n\n{read(ROOT / 'LICENCE')}"),
               (['Components distributed by RustDesk without a separate licence statement'],
                'These components are part of the source that RustDesk publishes. Their\n'
                'repositories carry no licence file for the revision used:\n\n'
                + '\n'.join(unstated + pub_unstated))]
    text = render_notices(entries + local_entries() + native + rust + pub_texts)
    NOTICES.write_text(text, 'utf-8', newline='\n')
    print(f'{NOTICES.relative_to(ROOT)}: {len(text)} characters')


if __name__ == '__main__':
    main()
