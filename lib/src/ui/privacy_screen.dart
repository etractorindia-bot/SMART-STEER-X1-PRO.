import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_info.dart';
import 'strings.dart';

/// Same text as the website's /privacy page.
const privacyAsset = 'web/src/legal/privacy.json';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  late final Future<Map<String, dynamic>> _policy = rootBundle
      .loadString(privacyAsset)
      .then((s) => jsonDecode(s) as Map<String, dynamic>);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Privacy policy'))),
        body: SafeArea(
          child: FutureBuilder(
            future: _policy,
            builder: (context, snap) {
              final p = snap.data;
              if (p == null) return const Center(child: CircularProgressIndicator());
              final heading = Theme.of(context).textTheme.titleMedium;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(p['title'] as String, style: Theme.of(context).textTheme.headlineSmall),
                      Text('Last updated: ${p['updated']}'),
                      const SizedBox(height: 12),
                      Text(p['intro'] as String),
                      for (final s in (p['sections'] as List).cast<Map<String, dynamic>>()) ...[
                        const SizedBox(height: 18),
                        Text(s['title'] as String, style: heading),
                        for (final item in (s['items'] as List).cast<String>())
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('• ${item.replaceAll('{contact}', privacyContact)}'),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}
