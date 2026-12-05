import 'package:flutter/material.dart';

import '../components/aligned_app_bar_back_button.dart';
import '../components/app_glass_components.dart';
import '../components/app_scaffold.dart';
import '../components/local_work_image.dart';
import '../core/app_motion.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';
import '../components/frame_image.dart';

typedef _WorkImages = ({
  String code,
  String title,
  String? card,
  String? detail,
});

/// A picker that returns a local image path to the avatar editor.
class AvatarWorkPicker extends StatefulWidget {
  const AvatarWorkPicker({
    super.key,
    required this.db,
    required this.actressId,
  });

  final AppDatabase db;
  final int actressId;

  @override
  State<AvatarWorkPicker> createState() => _AvatarWorkPickerState();
}

class _AvatarWorkPickerState extends State<AvatarWorkPicker> {
  late final Future<List<_WorkImages>> _works = _loadWorks();

  Future<List<_WorkImages>> _loadWorks() async {
    final rows = await widget.db.getWorksForActress(widget.actressId);
    return [
      for (final row in rows)
        if (_imagePath(row['card_image_path']) != null ||
            _imagePath(row['detail_image_path']) != null)
          (
            code: row['code']?.toString() ?? '',
            title: row['title']?.toString() ?? '',
            card: _imagePath(row['card_image_path']),
            detail: _imagePath(row['detail_image_path']),
          ),
    ];
  }

  String? _imagePath(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  Future<void> _chooseImage(_WorkImages work) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showDialog<String>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (context) => appGlassDialog(
        context,
        Dialog(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.avatarChooseWorkImage,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ImageOption(
                        label: l10n.avatarPortraitImage,
                        path: work.card,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ImageOption(
                        label: l10n.avatarLargeImage,
                        path: work.detail,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && selected != null) Navigator.pop(context, selected);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppScaffold(
      appBar: AppBar(
        leading: const AlignedAppBarBackButton(),
        title: Text(l10n.avatarChooseWork),
      ),
      body: FutureBuilder<List<_WorkImages>>(
        future: _works,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(l10n.loadFailedGeneric));
          }
          final works = snapshot.data ?? const [];
          if (works.isEmpty) {
            return Center(child: Text(l10n.avatarNoWorksWithImages));
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: works.length,
            itemBuilder: (context, index) {
              final work = works[index];
              return ListTile(
                leading: SizedBox(
                  width: 48,
                  height: 56,
                  child: LocalWorkImage(
                    path: work.card ?? '',
                    fallbackPath: work.detail,
                  ),
                ),
                title: Text(work.code),
                subtitle: work.title == work.code ? null : Text(work.title),
                onTap: () => _chooseImage(work),
              );
            },
          );
        },
      ),
    );
  }
}

class _ImageOption extends StatelessWidget {
  const _ImageOption({required this.label, required this.path});

  final String label;
  final String? path;

  Widget _preview(BuildContext context, Widget child, {String? selection}) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        SizedBox(height: 120, width: double.infinity, child: child),
      ],
    );
    return OutlinedButton(
      onPressed: selection == null
          ? null
          : () => Navigator.pop(context, selection),
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(8)),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = path;
    final unavailable = Center(
      child: Text(
        AppLocalizations.of(context).scrapeStatusUnavailable,
        textAlign: TextAlign.center,
      ),
    );
    if (location == null) return _preview(context, unavailable);
    return LayoutBuilder(
      builder: (context, constraints) => FrameImage.file(
        location,
        width: (constraints.maxWidth - 16).clamp(0.0, double.infinity),
        height: 120,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        frameBuilder: (context, child, frame, _) => frame == null
            ? _preview(
                context,
                const Center(child: CircularProgressIndicator()),
              )
            : _preview(context, child, selection: location),
        errorBuilder: (context, _, _) => _preview(context, unavailable),
      ),
    );
  }
}
