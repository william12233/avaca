import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../services/catalog/public_western_catalog.dart';

class PerverzijaCredit extends StatelessWidget {
  const PerverzijaCredit({super.key});

  static bool isWork(Object? code) =>
      code is String && RegExp(r'^PVDB-\d+$').hasMatch(code);

  static bool isPortrait(Object? path) =>
      path is String &&
      path.split(RegExp(r'[/\\]')).last.startsWith('actress_perverzija_');

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => launchUrl(
      perverzijaAttributionUri,
      mode: LaunchMode.externalApplication,
    ),
    child: Text(AppLocalizations.of(context).catalogPerverzijaCredit),
  );
}
