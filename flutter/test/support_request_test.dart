// Copyright (C) 2026 Intruvis Systems Inc.
// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/desktop/widgets/support_panel.dart';
import 'package:flutter_hbb/models/support_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const ready = {'status_num': 1, 'key_confirmed': true, 'video_conn_count': 0};
const id = '123456789';

http.Response accept(http.Request request) => http.Response(
    jsonEncode({
      'accepted': true,
      'request_id': jsonDecode(request.body)['request_id']
    }),
    202);

SupportRequest session(MockClientHandler handler,
        {String endpoint = 'https://example.invalid/request'}) =>
    SupportRequest(
        version: () async => '1.5.5',
        endpoint: endpoint,
        timeout: const Duration(seconds: 1),
        createClient: () => MockClient(handler));

void main() {
  test('registration gates one POST per launch across polls and reconnects',
      () async {
    final requests = <http.Request>[];
    Future<http.Response> handler(http.Request req) async {
      requests.add(req);
      return accept(req);
    }

    final app = session(handler);
    expect(app.message, 'Starting Intruvis Remote.');
    await app.update({...ready, 'key_confirmed': false}, id);
    expect(app.message, 'Establishing connection to support server.');
    await app.update({...ready, 'status_num': 0}, id);
    await app.update(ready, 'Generating ...');
    expect(requests, isEmpty);
    await Future.wait(
        [app.update(ready, id), app.update(ready, id), app.retry()]);
    expect(app.state, NotificationState.sent);
    await app.update({...ready, 'status_num': -1}, id);
    expect(app.message, 'Connection interrupted. Reconnecting.');
    await app.update({...ready, 'status_num': -2}, id);
    expect(app.message, 'Attempting secure alternative connection.');
    await app.update(ready, id);
    await app.retry();
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.followRedirects, isFalse);
    final body = jsonDecode(request.body);
    expect(body, {
      'device_id': id,
      'hostname': Platform.localHostname,
      'request_id': matches(RegExp(
          r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$')),
      'client_version': '1.5.5'
    });
    await session(handler).update(ready, id);
    expect(jsonDecode(requests.last.body)['request_id'],
        isNot(body['request_id']));
  });

  test(
      'failures never auto-retry and manual retries preserve the entire payload',
      () async {
    final bodies = <String>[];
    final app = session((req) async {
      bodies.add(req.body);
      switch (bodies.length) {
        case 1:
          return http.Response('busy', 503);
        case 2:
          return http.Response('<html>', 200);
        case 3:
          return http.Response('{"accepted":true,"request_id":"other"}', 200);
        case 4:
          throw const SocketException('unavailable');
        default:
          return accept(req);
      }
    });
    await app.update(ready, id);
    for (var i = 1; i <= 4; i++) {
      await app.update(ready, id);
      expect(bodies.length, i);
      expect(app.state, NotificationState.failed);
      await app.retry();
    }
    expect(app.state, NotificationState.sent);
    expect(bodies.toSet(), hasLength(1));
  });

  test('non-HTTPS endpoint fails without sending', () async {
    var calls = 0;
    final app = session((req) async {
      calls++;
      return accept(req);
    }, endpoint: 'http://example.invalid/request');
    await app.update(ready, id);
    expect(app.state, NotificationState.failed);
    expect(calls, 0);
  });

  testWidgets('manual retry shows acknowledgment and credentials stay current',
      (tester) async {
    final copied = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add(call.arguments['text'] as String);
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    var calls = 0;
    final app = session(
        (req) async => ++calls == 1 ? http.Response('', 429) : accept(req));
    final password = TextEditingController(text: 'old');
    final device = TextEditingController(text: '123 456 789');
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 280,
                child: SingleChildScrollView(
                    child: SupportPanel(
                        request: app,
                        id: device,
                        password: password,
                        about: () {},
                        resize: () {}))))));
    await app.update(ready, id);
    await tester.pump();
    expect(find.text('Unable to notify your technician.'), findsOneWidget);
    password.text = 'rotated';
    await tester.pump();
    await tester.tap(find.byTooltip('Copy ID'));
    await tester.pump();
    await tester.tap(find.byTooltip('Copy Temporary password'));
    await tester.pump();
    expect(copied, [id, 'rotated']);
    await tester.tap(find.text('Retry notification'));
    await tester.pumpAndSettle();
    expect(find.text('Technician notified. Awaiting connection.'), findsOneWidget);
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox());
    device.dispose();
    password.dispose();
    app.dispose();
  });

  testWidgets(
      'timeout exposes manual credentials and cannot block active assistance',
      (tester) async {
    final pending = Completer<http.Response>();
    final app = session((_) => pending.future);
    final password = TextEditingController(text: 'temporary');
    final device = TextEditingController(text: id);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SupportPanel(
                request: app,
                id: device,
                password: password,
                about: () {},
                resize: () {}))));
    expect(find.text('Show ID and password'), findsOneWidget);
    expect(find.text('temporary'), findsNothing);
    final result = app.update(ready, id);
    await tester.pump();
    expect(find.text('Notifying your technician.'), findsOneWidget);
    await app.update({...ready, 'status_num': 0}, id);
    await tester.pump(const Duration(seconds: 2));
    await result;
    await tester.pump();
    expect(find.text('temporary'), findsNothing);
    expect(find.text('Retry notification'), findsNothing);
    await app.update(ready, id);
    await tester.pump();
    expect(find.text('Retry notification'), findsOneWidget);
    expect(find.text('temporary'), findsOneWidget);
    expect(find.text(id), findsOneWidget);
    await tester.tap(find.text('Hide ID and password'));
    await tester.pump();
    expect(find.text('temporary'), findsNothing);
    await app.update({...ready, 'video_conn_count': 1}, id);
    await tester.pump();
    expect(find.text('Remote assistance in progress.'), findsOneWidget);
    expect(find.text('Retry notification'), findsNothing);
    pending.complete(http.Response('', 503));
    await tester.pumpWidget(const SizedBox());
    device.dispose();
    password.dispose();
    app.dispose();
  });
}
