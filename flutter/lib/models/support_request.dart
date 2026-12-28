// Copyright (C) 2026 Intruvis Systems Inc.
// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

enum NotificationState { waiting, sending, sent, failed }

class SupportRequest extends ChangeNotifier {
  SupportRequest({
    required this.version,
    this.endpoint = const String.fromEnvironment('INTRUVIS_SUPPORT_URL',
        defaultValue: 'https://intruvis.com/api/v1/remote-support/request'),
    this.timeout = const Duration(seconds: 10),
    this.createClient = http.Client.new,
  });

  final Future<String> Function() version;
  final String endpoint;
  final Duration timeout;
  final http.Client Function() createClient;
  final _requestId = const Uuid().v4();
  String? _body;
  String _id = '';
  NotificationState state = NotificationState.waiting;
  bool ready = false;
  bool active = false;

  Future<void> update(Map<String, dynamic> status, String id) async {
    final online = status['status_num'] == 1 &&
        status['key_confirmed'] == true &&
        RegExp(r'^(?:[0-9]+|[a-zA-Z][\w-]{5,15})$').hasMatch(id);
    final connected = (status['video_conn_count'] as int? ?? 0) > 0;
    if (online == ready && connected == active && id == _id) return;
    ready = online;
    active = connected;
    _id = id;
    notifyListeners();
    if (ready && state == NotificationState.waiting) await _send();
  }

  Future<void> retry() async {
    if (ready && state == NotificationState.failed) await _send();
  }

  Future<void> _send() async {
    state = NotificationState.sending;
    notifyListeners();
    http.Client? client;
    try {
      final uri = Uri.parse(endpoint);
      if (uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        throw const FormatException();
      }
      // Preserve the exact payload after an ambiguous timeout.
      _body ??= jsonEncode({
        'request_id': _requestId,
        'device_id': _id,
        'hostname': Platform.localHostname,
        'client_version': await version().timeout(timeout),
      });
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers['Content-Type'] = 'application/json'
        ..body = _body!;
      client = createClient();
      final accepted = await _accepted(client, request).timeout(timeout);
      state = accepted ? NotificationState.sent : NotificationState.failed;
    } catch (_) {
      // Keep request data and server responses out of customer logs.
      state = NotificationState.failed;
    } finally {
      client?.close();
      notifyListeners();
    }
  }

  Future<bool> _accepted(http.Client client, http.Request request) async {
    final response = await client.send(request);
    if (response.statusCode != 200 && response.statusCode != 202) return false;
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 4096) return false;
      bytes.addAll(chunk);
    }
    final ack = jsonDecode(utf8.decode(bytes));
    return ack is Map &&
        ack['accepted'] == true &&
        ack['request_id'] == _requestId;
  }
}
