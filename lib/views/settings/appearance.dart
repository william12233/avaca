part of '../settings_view.dart';

extension _AppearanceSettings on _SettingsViewState {
  Widget _buildThemeAndAppearance(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    final appearance = controller.appearance;
    final glass = appearance.visualTheme == AppVisualTheme.frostedGlass;
    final standardPalette = AppThemeResolver.resolve(
      options: AppThemeOptions(
        mode: switch (controller.themeModeString) {
          'light' => AppThemeMode.light,
          'dark' => AppThemeMode.dark,
          'custom' => AppThemeMode.custom,
          _ => AppThemeMode.system,
        },
        oledBlack: controller.isPureBlack,
        customPalette: controller.isCustomTheme
            ? AppPalettes.custom(controller.customColors)
            : null,
      ),
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    return ListView(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      children: [
        _settingsExpansionCard(
          context: context,
          tokens: tokens,
          feedbackId: 'visual-theme',
          title: l10n.visualTheme,
          child: AppThemeChoices(
            selected: appearance.visualTheme,
            standardPalette: standardPalette,
            tokens: tokens,
            onChanged: (theme) => _savePreference(
              context,
              () => controller.visualThemeChanged(theme),
            ),
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        if (glass)
          _settingsCard(
            context,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: ListTile(
              key: const ValueKey('appearance-locked'),
              enabled: false,
              minTileHeight: tokens.controlHeight,
              title: Text(l10n.appearance),
              subtitle: Text(
                l10n.appearanceLockedForGlass,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          _themeModeSelector(context, tokens),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        AppMotionControl(
          enabled: appearance.motionEnabled,
          tokens: tokens,
          onChanged: (enabled) => _savePreference(
            context,
            () => controller.motionEnabledChanged(enabled),
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _actressLabelBorderSettings(context, tokens),
      ],
    );
  }

  Widget _actressLabelBorderSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);
    return _settingsCard(
      context,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Column(
        children: [
          SwitchListTile(
            key: const ValueKey('actress-label-borders-switch'),
            minTileHeight: tokens.controlHeight,
            title: Text(l10n.actressLabelBorders),
            value: controller.actressLabelBorders,
            onChanged: (enabled) => _savePreference(
              context,
              () => controller.actressLabelBordersChanged(enabled),
            ),
          ),
          if (controller.actressLabelBorders)
            for (final label in ActressLabel.values)
              _colorTile(
                tokens,
                name: label.localizedName(l10n),
                color: controller.actressLabelColor(label),
                onTap: () => _openColorPicker(
                  context,
                  initialColor: controller.actressLabelColor(label),
                  title: l10n.actressLabelColorPickerTitle(
                    label.localizedName(l10n),
                  ),
                  save: (color) =>
                      controller.actressLabelColorChanged(label, color),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _savePreference(
    BuildContext context,
    Future<bool> Function() save, {
    String? failureMessage,
  }) async {
    if (_savingPreference) return;
    _savingPreference = true;
    var saved = false;
    try {
      saved = await save();
    } on Exception catch (error) {
      debugPrint('Preference save failed: $error');
    } finally {
      _savingPreference = false;
    }
    if (!saved && context.mounted) {
      AppSnackBar.showError(
        context,
        failureMessage ?? AppLocalizations.of(context).appearanceSaveFailed,
      );
    }
  }

  Widget _buildInterfaceSettings(BuildContext context, AppLayoutTokens tokens) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _languageSelector(context, tokens),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _worksPageSizeSelector(context, tokens),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _randomWorkScopeSelector(context, tokens),
      ],
    );
  }

  Widget _themeModeSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.themeModeString;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasExpandableOption = isDark || controller.isCustomTheme;

    Widget radioOption(String value) => RadioListTile<String>(
      contentPadding: EdgeInsetsDirectional.only(
        end: hasExpandableOption
            ? AppLayoutTokens.settingsArrowInset +
                  AppLayoutTokens.settingsIconSize +
                  AppLayoutTokens.settingsTitleGap
            : AppLayoutTokens.settingsRadioInset,
      ),
      controlAffinity: ListTileControlAffinity.trailing,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      minTileHeight: tokens.controlHeight,
      title: Text(_themeModeLabel(context, value)),
      value: value,
    );

    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'theme-mode',
      title: AppLocalizations.of(context).appearance,
      child: RadioGroup<String>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.themeModeChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: [
            radioOption('system'),
            radioOption('light'),
            if (isDark && !controller.isCustomTheme)
              _expandableThemeModeOption(
                context,
                tokens: tokens,
                key: const PageStorageKey('theme-option-dark'),
                value: 'dark',
                child: _pureBlackSwitch(context, tokens),
              )
            else
              radioOption('dark'),
            if (controller.isCustomTheme)
              _expandableThemeModeOption(
                context,
                tokens: tokens,
                key: const PageStorageKey('theme-option-custom'),
                value: 'custom',
                child: _customThemeEditor(context, tokens),
              )
            else
              radioOption('custom'),
          ],
        ),
      ),
    );
  }

  Widget _expandableThemeModeOption(
    BuildContext context, {
    required AppLayoutTokens tokens,
    required Key key,
    required String value,
    required Widget child,
  }) {
    return ExpansionTile(
      key: key,
      title: Row(
        children: [
          Expanded(child: Text(_themeModeLabel(context, value))),
          Radio<String>(
            value: value,
            materialTapTargetSize: MaterialTapTargetSize.padded,
          ),
        ],
      ),
      tilePadding: const EdgeInsetsDirectional.only(
        end: AppLayoutTokens.settingsArrowInset,
      ),
      minTileHeight: tokens.controlHeight,
      childrenPadding: const EdgeInsets.symmetric(
        vertical: AppLayoutTokens.settingsOptionGap,
      ),
      backgroundColor: Colors.transparent,
      collapsedBackgroundColor: Colors.transparent,
      shape: const Border(),
      collapsedShape: const Border(),
      expansionAnimationStyle: AppMotion.expansionOf(context),
      children: [child],
    );
  }

  Widget _languageSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.localeString;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'language',
      title: AppLocalizations.of(context).language,
      child: RadioGroup<String>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.languageChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: controller.getLocaleOptions().map((value) {
            return RadioListTile<String>(
              contentPadding: const EdgeInsetsDirectional.only(
                end: AppLayoutTokens.settingsRadioInset,
              ),
              controlAffinity: ListTileControlAffinity.trailing,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              minTileHeight: tokens.controlHeight,
              title: Text(_localeLabel(context, value)),
              value: value,
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _worksPageSizeSelector(BuildContext context, AppLayoutTokens tokens) {
    final current = controller.worksPageSize;
    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'works-page-size',
      title: AppLocalizations.of(context).worksPageSize,
      child: RadioGroup<WorksPageSize>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected != null) {
            await controller.worksPageSizeChanged(selected);
          }
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: [
            RadioListTile<WorksPageSize>(
              key: const PageStorageKey('works-page-size-option-small'),
              contentPadding: const EdgeInsetsDirectional.only(
                end: AppLayoutTokens.settingsRadioInset,
              ),
              controlAffinity: ListTileControlAffinity.trailing,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              minTileHeight: tokens.controlHeight,
              title: Text(AppLocalizations.of(context).worksPageSizeSmall),
              value: WorksPageSize.small,
            ),
            RadioListTile<WorksPageSize>(
              key: const PageStorageKey('works-page-size-option-large'),
              contentPadding: const EdgeInsetsDirectional.only(
                end: AppLayoutTokens.settingsRadioInset,
              ),
              controlAffinity: ListTileControlAffinity.trailing,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              minTileHeight: tokens.controlHeight,
              title: Text(AppLocalizations.of(context).worksPageSizeLarge),
              value: WorksPageSize.large,
            ),
          ],
        ),
      ),
    );
  }

  Widget _randomWorkScopeSelector(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final l10n = AppLocalizations.of(context);

    Widget option({required bool storedOnly, required String title}) {
      return RadioListTile<bool>(
        contentPadding: const EdgeInsetsDirectional.only(
          end: AppLayoutTokens.settingsRadioInset,
        ),
        controlAffinity: ListTileControlAffinity.trailing,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        minTileHeight: tokens.controlHeight,
        title: Text(title),
        value: storedOnly,
      );
    }

    return _settingsExpansionCard(
      context: context,
      tokens: tokens,
      feedbackId: 'random-work-scope',
      title: l10n.randomWorkScope,
      child: RadioGroup<bool>(
        groupValue: controller.randomWorkStoredOnly,
        onChanged: (storedOnly) async {
          if (storedOnly == null) return;
          await _savePreference(
            context,
            () => controller.randomWorkStoredOnlyChanged(storedOnly),
            failureMessage: l10n.randomWorkScopeSaveFailed,
          );
        },
        child: Column(
          spacing: AppLayoutTokens.settingsOptionGap,
          children: [
            option(storedOnly: false, title: l10n.randomWorkScopeAll),
            option(storedOnly: true, title: l10n.randomWorkScopeSavedOnly),
          ],
        ),
      ),
    );
  }

  String _themeModeLabel(BuildContext context, String value) {
    return switch (value) {
      'system' => AppLocalizations.of(context).followSystem,
      'light' => AppLocalizations.of(context).lightTheme,
      'dark' => AppLocalizations.of(context).darkTheme,
      'custom' => AppLocalizations.of(context).customTheme,
      _ => value,
    };
  }

  String _localeLabel(BuildContext context, String value) {
    return switch (value) {
      'system' => AppLocalizations.of(context).followSystem,
      'zh_TW' => AppLocalizations.of(context).traditionalChineseTaiwan,
      'zh_CN' => AppLocalizations.of(context).simplifiedChinese,
      'ja_JP' => AppLocalizations.of(context).japanese,
      'en' => AppLocalizations.of(context).english,
      _ => value,
    };
  }

  Widget _pureBlackSwitch(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: tokens.controlHeight,
      title: Text(l10n.pureBlackAmoled),
      subtitle: Text(l10n.pureBlackOnlyDark),
      value: controller.isPureBlack,
      onChanged: (value) async {
        await controller.pureBlackChanged(value);
      },
    );
  }

  Widget _customThemeEditor(BuildContext context, AppLayoutTokens tokens) {
    final l10n = AppLocalizations.of(context);
    return Column(
      spacing: AppLayoutTokens.settingsOptionGap,
      children: [
        for (final entry in controller.customColors.entries)
          _colorTile(
            tokens,
            name: _colorLabel(context, entry.key),
            color: entry.value,
            contentPadding: EdgeInsets.zero,
            onTap: () => _openColorPicker(
              context,
              initialColor: entry.value,
              title: l10n.adjustColorTitle(_colorLabel(context, entry.key)),
              save: (color) async {
                await controller.saveCustomTheme(
                  colors: {...controller.customColors, entry.key: color},
                );
                return true;
              },
            ),
          ),
      ],
    );
  }

  Widget _colorTile(
    AppLayoutTokens tokens, {
    required String name,
    required Color color,
    required VoidCallback onTap,
    EdgeInsetsGeometry? contentPadding,
  }) {
    return ListTile(
      minTileHeight: tokens.controlHeight,
      contentPadding: contentPadding,
      title: Text(name),
      trailing: CenteredSettingsControl(child: _colorPreview(color)),
      onTap: onTap,
    );
  }

  Widget _colorPreview(Color color) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black26),
      ),
    );
  }

  String _colorLabel(BuildContext context, String key) {
    return switch (key) {
      'surface' => AppLocalizations.of(context).colorSurface,
      'surfaceContainer' => AppLocalizations.of(context).colorSurfaceContainer,
      'onSurface' => AppLocalizations.of(context).colorOnSurface,
      'onSurfaceVariant' => AppLocalizations.of(context).colorOnSurfaceVariant,
      'primary' => AppLocalizations.of(context).colorPrimary,
      'onPrimary' => AppLocalizations.of(context).colorOnPrimary,
      'outline' => AppLocalizations.of(context).colorOutline,
      'snackbarBackground' => AppLocalizations.of(
        context,
      ).colorSnackbarBackground,
      _ => key,
    };
  }

  Future<void> _openColorPicker(
    BuildContext context, {
    required Color initialColor,
    required String title,
    required Future<bool> Function(Color) save,
  }) async {
    var temp = initialColor;
    var saving = false;
    var failed = false;

    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => _SettingsTapFeedback(
          id: 'color-dialog',
          child: appAlertDialog(
            context,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                _SettingsViewState._settingsCardRadius,
              ),
              side: BorderSide(width: 1, color: temp),
            ),
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IgnorePointer(
                    ignoring: saving,
                    child: ColorPicker(
                      pickerColor: temp,
                      onColorChanged: (color) =>
                          setDialogState(() => temp = color),
                    ),
                  ),
                  if (failed)
                    Text(
                      AppLocalizations.of(context).appearanceSaveFailed,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.of(context).cancel),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() {
                          saving = true;
                          failed = false;
                        });
                        var saved = false;
                        try {
                          saved = await save(temp);
                        } on Exception catch (error) {
                          debugPrint('Color preference save failed: $error');
                        }
                        if (!context.mounted) return;
                        if (saved) {
                          Navigator.pop(context);
                        } else {
                          setDialogState(() {
                            saving = false;
                            failed = true;
                          });
                        }
                      },
                child: Text(AppLocalizations.of(context).apply),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
