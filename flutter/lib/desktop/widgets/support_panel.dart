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
    expanded = failed = widget.request.needsDetails;
  }

  @override
  void dispose() {
    widget.request.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final failure = widget.request.needsDetails;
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
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(children: [
        Icon(
          failed ? Icons.info_outline : request.ready || request.active
              ? Icons.verified_user_outlined : Icons.sync,
          color: const Color(0xFFE86500),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(request.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.brightness == Brightness.dark
                      ? Colors.white : const Color(0xFF1B2757),
                  fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 8),
        Text(
            request.active
                ? 'Keep this window open. End assistance to disconnect.'
                : 'Keep this window open. Only approve a request from a technician you trust.',
            textAlign: TextAlign.center),
        if (failed) ...[
          const SizedBox(height: 8),
          const Text(
              'Give your ID and temporary password only to your trusted technician.',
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
