// Copyright (C) 2026 Intruvis Systems Inc.
// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/widgets/legal_notices.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('About states the modification, copyright and lack of warranty',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: LegalNotices())));
    for (final text in [
      'modified version of RustDesk',
      'Copyright © Purslane Tech Pte. Ltd.',
      'Copyright © 2026 Intruvis Systems Inc.',
      'ABSOLUTELY NO WARRANTY',
      'GNU Affero General Public License',
    ]) {
      expect(find.textContaining(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('bundled notices cover the program, native and Rust code',
      (tester) async {
    final entries =
        (await tester.runAsync(() => bundledNotices().toList()))!;
    final packages = {for (final entry in entries) ...entry.packages};
    expect(entries.first.packages.first, startsWith('Intruvis Remote'));
    expect(entries.first.paragraphs.map((p) => p.text).join(' '),
        contains('TERMS AND CONDITIONS'));
    for (final name in ['ffmpeg', 'libvpx', 'Rust standard library', 'tokio']) {
      expect(packages.any((p) => p.startsWith('$name ')), isTrue, reason: name);
    }
  });
}
