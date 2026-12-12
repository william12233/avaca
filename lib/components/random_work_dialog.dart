import 'package:avaca/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../core/shapes.dart';
import 'app_glass_components.dart';
import 'local_work_image.dart';
import 'perverzija_credit.dart';

class RandomWorkDialog extends StatelessWidget {
  const RandomWorkDialog({
    super.key,
    required this.work,
    this.storedOnly = false,
  });

  static const _contentInset = 24.0;

  final Future<Map<String, Object?>?> work;
  final bool storedOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<Map<String, Object?>?>(
      future: work,
      builder: (context, snapshot) {
        final cover = snapshot.data?['card_image_path']?.toString() ?? '';
        return appGlassDialog(
          context,
          Dialog(
            key: const ValueKey('random-work-dialog'),
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(AppShapeTokens.dialogRadius),
              ),
            ),
            child: Semantics(
              namesRoute: true,
              explicitChildNodes: true,
              label: l10n.randomWork,
              child: Stack(
                children: [
                  if (cover.isNotEmpty)
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 0.18,
                            child: LocalWorkImage(
                              key: const ValueKey('random-work-background'),
                              path: cover,
                              showPlaceholder: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 368,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              _contentInset,
                              _contentInset,
                              _contentInset,
                              8,
                            ),
                            child: _content(context, snapshot, cover),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 16, 12),
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: Text(l10n.close),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _content(
    BuildContext context,
    AsyncSnapshot<Map<String, Object?>?> snapshot,
    String cover,
  ) {
    final l10n = AppLocalizations.of(context);
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const SizedBox(
        height: 48,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (snapshot.hasError) {
      return Text(l10n.loadFailed(snapshot.error.toString()));
    }
    final result = snapshot.data;
    if (result == null) {
      return Text(storedOnly ? l10n.randomWorkNoSavedWorks : l10n.noWorks);
    }

    final code = result['code']?.toString() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(
            AppShapeTokens.insetRadius(
              AppShapeTokens.dialogRadius,
              _contentInset,
            ),
          ),
          child: AspectRatio(
            aspectRatio: 1.48,
            child: LocalWorkImage(
              key: const ValueKey('random-work-detail'),
              path: result['detail_image_path']?.toString() ?? '',
              fallbackPath: cover,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(code, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(result['title']?.toString() ?? ''),
        if (PerverzijaCredit.isWork(code)) const PerverzijaCredit(),
      ],
    );
  }
}
