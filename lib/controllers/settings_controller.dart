import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_appearance.dart';
import '../core/database.dart';
import '../models/actress_label.dart';

enum WorksPageSize { small, large }

class SettingsController extends ChangeNotifier {
  SettingsController({required this.db});

  final AppDatabase db;

  static const String _themeModeKey = 'theme_mode';
  static const String _pureBlackKey = 'pure_black';
  static const String _customThemeKey = 'custom_theme';
  static const String _localeKey = 'app_locale';
  static const String _worksPageSizeKey = 'works_page_size';
  static const String _randomWorkStoredOnlyKey = 'random_work_stored_only';
  static const String _visualThemeKey = 'visual_theme';
  static const String _motionEnabledKey = 'motion_enabled';
  static const String _actressLabelBordersKey = 'actress_card_label_borders';

  ThemeMode themeMode = ThemeMode.system;
  bool isPureBlack = false;
  WorksPageSize _worksPageSize = WorksPageSize.small;
  bool _randomWorkStoredOnly = false;
  AppAppearance _appearance = defaultAppearance;
  bool _disposed = false;
  bool _preferencesLoaded = false;
  bool _actressLabelBorders = true;
  final _actressLabelColors = <ActressLabel, Color>{};

  String _themeModeString = 'system';
  String _localeString = 'system';

  String get themeModeString => _themeModeString;
  String get localeString => _localeString;

  bool get isCustomTheme => _themeModeString == 'custom';

  Locale? get appLocale => _localeFromString(_localeString);

  WorksPageSize get worksPageSize => _worksPageSize;
  bool get randomWorkStoredOnly => _randomWorkStoredOnly;

  AppAppearance get appearance => _appearance;
  bool get preferencesLoaded => _preferencesLoaded;
  bool get actressLabelBorders => _actressLabelBorders;

  Color actressLabelColor(ActressLabel label) =>
      _actressLabelColors[label] ?? label.defaultColor;

  static String _actressLabelColorKey(ActressLabel label) =>
      'actress_card_label_color_${label.name}';

  static AppAppearance _appearanceFromPrefs(SharedPreferences prefs) => (
    visualTheme: prefs.get(_visualThemeKey) == AppVisualTheme.frostedGlass.name
        ? AppVisualTheme.frostedGlass
        : AppVisualTheme.standard,
    motionEnabled: prefs.get(_motionEnabledKey) != false,
  );

  /// 提供 UI 使用的語言選項（分層用）
  List<String> getLocaleOptions() {
    return ['system', 'zh_TW', 'zh_CN', 'ja_JP', 'en'];
  }

  Map<String, Color> customColors = {
    'surface': Colors.black,
    'surfaceContainer': const Color(0xFF121212),
    'onSurface': Colors.white,
    'onSurfaceVariant': Colors.grey,
    'primary': Colors.blueGrey,
    'onPrimary': Colors.black,
    'outline': Colors.grey,
    'snackbarBackground': Colors.black,
  };

  // 讀取儲存在裝置中的外觀設定，並同步到目前狀態。
  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    final mode = prefs.getString(_themeModeKey) ?? 'system';
    final pure = prefs.getBool(_pureBlackKey) ?? false;
    final locale = prefs.getString(_localeKey) ?? 'system';
    final worksPageSize = prefs.getString(_worksPageSizeKey);

    _themeModeString = mode;
    themeMode = _themeModeFromString(mode);
    isPureBlack = pure;
    _localeString = locale;
    _worksPageSize = _worksPageSizeFromString(worksPageSize);
    _randomWorkStoredOnly = prefs.get(_randomWorkStoredOnlyKey) == true;
    _appearance = _appearanceFromPrefs(prefs);
    _actressLabelBorders = prefs.get(_actressLabelBordersKey) != false;
    _actressLabelColors
      ..clear()
      ..addEntries([
        for (final label in ActressLabel.values)
          if (prefs.get(_actressLabelColorKey(label)) case final int argb)
            MapEntry(label, Color(argb)),
      ]);
    _preferencesLoaded = true;

    _notifyIfActive();
  }

  Future<bool> visualThemeChanged(AppVisualTheme theme) async {
    final saved = await _writePreference(
      (prefs) => prefs.setString(_visualThemeKey, theme.name),
    );
    if (!saved) return false;
    _appearance = (
      visualTheme: theme,
      motionEnabled: _appearance.motionEnabled,
    );
    _notifyIfActive();
    return true;
  }

  Future<bool> motionEnabledChanged(bool enabled) async {
    final saved = await _writePreference(
      (prefs) => prefs.setBool(_motionEnabledKey, enabled),
    );
    if (!saved) return false;
    _appearance = (
      visualTheme: _appearance.visualTheme,
      motionEnabled: enabled,
    );
    _notifyIfActive();
    return true;
  }

  Future<bool> actressLabelBordersChanged(bool enabled) async {
    final saved = await _writePreference(
      (prefs) => prefs.setBool(_actressLabelBordersKey, enabled),
    );
    if (!saved) return false;
    _actressLabelBorders = enabled;
    _notifyIfActive();
    return true;
  }

  Future<bool> actressLabelColorChanged(ActressLabel label, Color color) async {
    final saved = await _writePreference(
      (prefs) => prefs.setInt(_actressLabelColorKey(label), color.toARGB32()),
    );
    if (!saved) return false;
    _actressLabelColors[label] = color;
    _notifyIfActive();
    return true;
  }

  Future<bool> randomWorkStoredOnlyChanged(bool storedOnly) async {
    final saved = await _writePreference(
      (prefs) => prefs.setBool(_randomWorkStoredOnlyKey, storedOnly),
    );
    if (!saved) return false;
    _randomWorkStoredOnly = storedOnly;
    _notifyIfActive();
    return true;
  }

  Future<bool> _writePreference(
    Future<bool> Function(SharedPreferences prefs) write,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (await write(prefs)) return true;
    } on Exception {
      await prefs.reload();
      rethrow;
    }
    await prefs.reload();
    return false;
  }

  // 更新主題模式，並將選擇結果寫入裝置儲存。
  Future<void> themeModeChanged(String mode) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_themeModeKey, mode);

    _themeModeString = mode;
    themeMode = _themeModeFromString(mode);

    _notifyIfActive();
  }

  // 更新語言，並將選擇結果寫入裝置儲存。
  Future<void> languageChanged(String locale) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_localeKey, locale);

    _localeString = locale;

    _notifyIfActive();
  }

  // 更新純黑模式，並將選擇結果寫入裝置儲存。
  Future<void> pureBlackChanged(bool value) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_pureBlackKey, value);

    isPureBlack = value;

    _notifyIfActive();
  }

  // 更新作品頁大小，並將選擇結果寫入裝置儲存。
  Future<void> worksPageSizeChanged(WorksPageSize value) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_worksPageSizeKey, _worksPageSizeToString(value));

    _worksPageSize = value;

    _notifyIfActive();
  }

  // 從資料庫讀取自訂主題色，並合併到預設色表。
  Future<void> loadCustomTheme() async {
    final raw = await db.getSetting(_customThemeKey);

    if (raw == null) return;

    Map<String, dynamic> decoded;
    try {
      final value = jsonDecode(raw);
      if (value is! Map) return;
      decoded = <String, dynamic>{};
      for (final entry in value.entries) {
        if (entry.key is String) {
          decoded[entry.key as String] = entry.value;
        }
      }
    } on FormatException {
      return;
    }
    final merged = Map<String, Color>.from(customColors);

    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is int && merged.containsKey(entry.key)) {
        merged[entry.key] = Color(value);
      }
    }

    customColors = merged;

    _notifyIfActive();
  }

  // 將目前的自訂主題色寫入資料庫。
  Future<void> saveCustomTheme({Map<String, Color>? colors}) async {
    final updated = colors ?? customColors;
    final encoded = jsonEncode(
      updated.map((key, value) => MapEntry(key, value.toARGB32())),
    );

    await db.setSetting(_customThemeKey, encoded);
    customColors = updated;

    _notifyIfActive();
  }

  void _notifyIfActive() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // 將儲存用字串轉成 Flutter 使用的主題模式。
  ThemeMode _themeModeFromString(String value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'custom' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  // 將儲存用字串轉成 Flutter 使用的 Locale。
  Locale? _localeFromString(String value) {
    return switch (value) {
      'zh_TW' => const Locale('zh', 'TW'),
      'zh_CN' => const Locale('zh', 'CN'),
      'ja_JP' => const Locale('ja', 'JP'),
      'en' => const Locale('en'),
      _ => null,
    };
  }

  WorksPageSize _worksPageSizeFromString(String? value) {
    return switch (value) {
      'large' => WorksPageSize.large,
      _ => WorksPageSize.small,
    };
  }

  String _worksPageSizeToString(WorksPageSize value) {
    return switch (value) {
      WorksPageSize.small => 'small',
      WorksPageSize.large => 'large',
    };
  }
}
