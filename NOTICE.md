# Intruvis Remote notices

Intruvis Remote is a modified version of RustDesk, made by Intruvis Systems Inc.
It is an independent project. It is not produced, endorsed or supported by
RustDesk or Purslane Tech Pte. Ltd.

## Copyright

RustDesk: Copyright (C) Purslane Tech Pte. Ltd. and the RustDesk contributors.
Modifications: Copyright (C) 2026 Intruvis Systems Inc.

Third-party components keep their own copyrights and licences. Their notices are in
flutter/assets/third_party_notices.txt and under About, Third-party licenses.

## Licence

This program is free software: you can redistribute it and/or modify it under the
terms of version 3 of the GNU Affero General Public License as published by the
Free Software Foundation. The full text is in the file LICENCE.

This program is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
PARTICULAR PURPOSE. See the GNU Affero General Public License for more details.

## Source code

The complete corresponding source is available to anyone, free of charge, at
https://github.com/Romanenkostan/rustdesk. About shows the exact revision of each
release and links to it. docs/corresponding-source.md lists the dependency
revisions and patches, and explains how to build the program.

## Modifications

The base is RustDesk 1.5.5 at commit 024d2def16a17e120197edcfcf7d0a4df330b253
(2026-12-23), from https://github.com/rustdesk/rustdesk. Intruvis Systems Inc.
changed it on these dates:

- 2026-12-24: Windows name, icons, version metadata and separate application
  data. Fixed Intruvis server and public key. Customer approval required for each
  session. Incoming connections only. Installation, services and updates disabled.
  Portable packaging, Windows build script, About page and session shutdown.
- 2026-12-25: Support request sent to Intruvis after the device registers, with
  manual instructions if it cannot be sent. Simplified customer window.
- 2026-12-27: Licence, warranty, modification and third-party notices, and
  source and build documentation. No change to application behaviour.

Every modified source file carries a dated notice. These modified files cannot
carry one: flutter/assets/icon.png, res/icon.ico and
flutter/windows/runner/resources/app_icon.ico (all replaced on 2026-12-24), and
the .gitignore and libs/portable/.gitignore files (changed on 2026-12-24).

The libs/hbb_common submodule is the unmodified upstream source.
