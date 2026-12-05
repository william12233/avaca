import 'package:flutter/widgets.dart';

import '../core/layout.dart';

class CenteredSettingsControl extends StatelessWidget {
  const CenteredSettingsControl({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppLayoutTokens.settingsControlWidth,
    child: Center(heightFactor: 1, child: child),
  );
}
