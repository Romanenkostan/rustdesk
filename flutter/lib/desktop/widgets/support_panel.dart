// Copyright (C) 2026 Intruvis Systems Inc.
// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/support_request.dart';

class SupportPanel extends StatefulWidget {
  const SupportPanel({
    super.key,
    required this.request,
    required this.id,
    required this.password,
    required this.about,
    required this.resize,
  });

  final SupportRequest request;
  final TextEditingController id;
  final TextEditingController password;
  final VoidCallback about;
  final VoidCallback resize;

  @override
  State<SupportPanel> createState() => _SupportPanelState();
}

class _SupportPanelState extends State<SupportPanel> {
  bool expanded = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    widget.request.addListener(_changed);
    expanded = failed = widget.request.state == NotificationState.failed;
  }

  @override
  void dispose() {
    widget.request.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final failure = widget.request.state == NotificationState.failed;
    if (failure && !failed) expanded = true;
    failed = failure;
    setState(() {});
    widget.resize();
  }

  Widget _credential(String label, TextEditingController controller,
      {bool isId = false}) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final raw = isId ? trimID(value.text) : value.text;
        return Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              SelectableText(value.text,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
            ]),
          ),
          IconButton(
            tooltip: 'Copy $label',
            icon: const Icon(Icons.copy_outlined, size: 19),
            onPressed: raw.isEmpty || raw == '-' || raw.contains('...')
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: raw));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('$label copied'),
                        duration: const Duration(seconds: 1)));
                  },
          ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final status = request.active
        ? 'Remote assistance in progress'
        : !request.ready
            ? 'Connecting to support server'
            : switch (request.state) {
                NotificationState.waiting => 'Connecting to support server',
                NotificationState.sending => 'Notifying your technician',
                NotificationState.sent => 'Support request sent',
                NotificationState.failed => 'Unable to notify your technician',
              };
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(children: [
        Text(
            request.active
                ? 'Remote assistance in progress'
                : 'Waiting for your technician',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (!request.active)
          Semantics(
            liveRegion: true,
            child: Text(status,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: failed
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary)),
          ),
        const SizedBox(height: 8),
        Text(
            request.active
                ? 'Keep this window open. End assistance to disconnect.'
                : 'Keep this window open. Only approve a request from a technician you trust.',
            textAlign: TextAlign.center),
        if (failed && !request.active) ...[
          const SizedBox(height: 8),
          const Text(
              'You can give your ID and temporary password directly to your technician.',
              textAlign: TextAlign.center),
          OutlinedButton(
              onPressed: request.ready ? request.retry : null,
              child: const Text('Retry notification')),
        ],
        TextButton.icon(
          onPressed: () {
            setState(() => expanded = !expanded);
            widget.resize();
          },
          icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
          label:
              Text(expanded ? 'Hide ID and password' : 'Show ID and password'),
        ),
        if (expanded) ...[
          _credential('ID', widget.id, isId: true),
          _credential('Temporary password', widget.password),
        ],
        TextButton(onPressed: widget.about, child: const Text('About')),
      ]),
    );
  }
}
