import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_appearance.dart';
import '../core/app_motion.dart';
import '../core/layout.dart';
import '../core/shapes.dart';
import 'app_glass_surface.dart';

class AppPopupMenuButton<T> extends StatelessWidget {
  const AppPopupMenuButton({
    super.key,
    required this.icon,
    required this.onSelected,
    required this.itemBuilder,
    this.popUpAnimationStyle,
  });

  final Widget icon;
  final ValueChanged<T> onSelected;
  final PopupMenuItemBuilder<T> itemBuilder;
  final AnimationStyle? popUpAnimationStyle;

  @override
  Widget build(BuildContext context) {
    if (AppSurfaces.of(context).glass == 0) {
      return PopupMenuButton<T>(
        icon: icon,
        onSelected: onSelected,
        itemBuilder: itemBuilder,
        popUpAnimationStyle: popUpAnimationStyle,
      );
    }
    return _GlassMenu(
      alignment: AlignmentDirectional.bottomEnd,
      entries: [
        for (final entry in itemBuilder(context))
          if (entry is PopupMenuItem<T>)
            MenuItemButton(
              key: entry.key,
              onPressed: entry.enabled
                  ? () {
                      entry.onTap?.call();
                      final value = entry.value;
                      if (value != null) onSelected(value);
                    }
                  : null,
              child: entry.child,
            )
          else if (entry is PopupMenuDivider)
            const SizedBox(height: 8),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: MaterialLocalizations.of(context).showMenuTooltip,
        icon: icon,
        onPressed: () => _toggleMenu(controller),
      ),
    );
  }
}

/// A single-choice settings field whose options take up space below the field.
class AppDropdownField<T> extends StatefulWidget {
  const AppDropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.decoration,
    this.triggerColor,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final Color? triggerColor;

  static const triggerKey = Key('app-dropdown-trigger');
  static const panelKey = Key('app-dropdown-panel');

  @override
  State<AppDropdownField<T>> createState() => _AppDropdownFieldState<T>();
}

class _AppDropdownFieldState<T> extends State<AppDropdownField<T>> {
  static const _panelPadding = 4.0;

  final _expansion = ExpansibleController();
  // Keep the field's disclosure independent of its containing ExpansionTile.
  final _pageStorage = PageStorageBucket();
  final _triggerFocus = FocusNode(debugLabel: 'Dropdown trigger');

  bool get _enabled =>
      widget.onChanged != null && widget.items.any((item) => item.enabled);

  @override
  void didUpdateWidget(covariant AppDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _expansion.isExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_enabled) _collapse();
      });
    }
  }

  @override
  void dispose() {
    _triggerFocus.dispose();
    _expansion.dispose();
    super.dispose();
  }

  void _collapse() {
    if (_expansion.isExpanded) _expansion.collapse();
  }

  void _select(DropdownMenuItem<T> item) {
    _triggerFocus.requestFocus();
    _collapse();
    if (item.value != widget.value) widget.onChanged?.call(item.value);
  }

  Widget _buildTrigger(BuildContext context, Animation<double> animation) {
    final selected = widget.items
        .where((item) => item.value == widget.value)
        .firstOrNull;
    final radius = BorderRadius.circular(AppShapeTokens.inputRadius);
    final triggerColor = widget.triggerColor;
    final arrow = RotationTransition(
      turns: Tween<double>(begin: 0, end: 0.5).animate(animation),
      child: const Icon(
        Icons.keyboard_arrow_down,
        size: AppLayoutTokens.settingsIconSize,
      ),
    );
    final trigger = Material(
      color: triggerColor == null
          ? Colors.transparent
          : AppSurfaces.of(context).clearForGlass(triggerColor),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        expanded: _expansion.isExpanded,
        child: InkWell(
          key: AppDropdownField.triggerKey,
          focusNode: _triggerFocus,
          borderRadius: radius,
          onFocusChange: (_) => setState(() {}),
          onTap: !_enabled
              ? null
              : () {
                  if (_expansion.isExpanded) {
                    _collapse();
                  } else {
                    _triggerFocus.requestFocus();
                    _expansion.expand();
                  }
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppLayoutTokens.settingsControlHeight,
            ),
            child: InputDecorator(
              decoration: widget.decoration.copyWith(
                enabled: _enabled,
                suffixIcon: ExcludeSemantics(
                  child: SizedBox(
                    width:
                        AppLayoutTokens.settingsControlWidth +
                        (triggerColor == null
                            ? 0
                            : AppLayoutTokens.settingsInset),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: triggerColor == null
                            ? 0
                            : AppLayoutTokens.settingsInset,
                      ),
                      child: Center(heightFactor: 1, child: arrow),
                    ),
                  ),
                ),
              ),
              isFocused: _triggerFocus.hasFocus,
              isEmpty: selected == null,
              child: selected?.child,
            ),
          ),
        ),
      ),
    );
    if (triggerColor == null) return trigger;
    return AppGlassSurface(
      color: triggerColor,
      borderRadius: radius,
      grouped: true,
      child: trigger,
    );
  }

  Widget _buildPanel(BuildContext context, Animation<double> animation) {
    const menuRadius = AppShapeTokens.popupMenuRadius;
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(menuRadius);
    final itemShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        AppShapeTokens.insetRadius(menuRadius, _panelPadding),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayoutTokens.settingsOptionGap,
        AppLayoutTokens.settingsOptionGap,
        AppLayoutTokens.settingsOptionGap,
        0,
      ),
      child: AppGlassSurface(
        key: AppDropdownField.panelKey,
        color: colors.surfaceContainerHighest,
        borderRadius: radius,
        grouped: true,
        child: Material(
          color: AppSurfaces.of(
            context,
          ).clearForGlass(colors.surfaceContainerHighest),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(_panelPadding),
            child: FocusTraversalGroup(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in widget.items)
                    ListTile(
                      key: item.key,
                      enabled:
                          _enabled && item.enabled && _expansion.isExpanded,
                      minTileHeight: AppLayoutTokens.settingsControlHeight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      shape: itemShape,
                      selected: item.value == widget.value,
                      selectedColor: colors.onSurface,
                      selectedTileColor: colors.onSurface.withValues(
                        alpha: 0.10,
                      ),
                      title: item.child,
                      trailing: SizedBox(
                        width: 20,
                        child: item.value == widget.value
                            ? const Icon(Icons.check, size: 20)
                            : null,
                      ),
                      onTap:
                          !_enabled || !item.enabled || !_expansion.isExpanded
                          ? null
                          : () => _select(item),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageStorage(
      bucket: _pageStorage,
      child: Expansible(
        controller: _expansion,
        animationStyle: AppMotion.expansionOf(context),
        maintainState: false,
        headerBuilder: _buildTrigger,
        bodyBuilder: _buildPanel,
        expansibleBuilder: (context, header, body, animation) =>
            CallbackShortcuts(
              bindings: {
                if (_expansion.isExpanded)
                  const SingleActivator(LogicalKeyboardKey.escape): () {
                    _triggerFocus.requestFocus();
                    _collapse();
                  },
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [header, body],
              ),
            ),
      ),
    );
  }
}

void _toggleMenu(MenuController controller) {
  if (controller.isOpen) {
    controller.close();
  } else {
    controller.open();
  }
}

class _GlassMenu extends StatelessWidget {
  const _GlassMenu({
    required this.alignment,
    required this.entries,
    required this.builder,
  });

  final AlignmentDirectional alignment;
  final List<Widget> entries;
  final MenuAnchorChildBuilder builder;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final radius = BorderRadius.circular(AppShapeTokens.popupMenuRadius);
    return MenuAnchor(
      animated: AppMotion.enabledOf(context),
      style: MenuStyle(
        alignment: alignment,
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        elevation: const WidgetStatePropertyAll(0),
        maximumSize: WidgetStatePropertyAll(
          Size(
            (viewport.width - 32).clamp(0, double.infinity),
            viewport.height * 0.67,
          ),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      builder: builder,
      menuChildren: [
        AppGlassSurface(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: radius,
          child: IntrinsicWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: entries,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
