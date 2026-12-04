import 'dart:convert';

import 'package:html/dom.dart';

/// Parses a duration from an explicitly identified runtime field.
int? parseWorkDurationMinutes(Object? value, {bool numericSeconds = false}) {
  if (value == null) return null;
  final text = value.toString().trim().replaceAll('：', ':');
  final number = int.tryParse(text);
  if (number != null) {
    if (number <= 0) return null;
    return numericSeconds ? (number / 60).ceil() : number;
  }

  final clock = RegExp(r'^(?:(\d+):)?(\d+):([0-5]\d)$').firstMatch(text);
  if (clock != null) {
    final hours = int.tryParse(clock[1] ?? '') ?? 0;
    final minutes = int.parse(clock[2]!);
    if (clock[1] != null && minutes >= 60) return null;
    final seconds = hours * 3600 + minutes * 60 + int.parse(clock[3]!);
    return seconds > 0 ? (seconds / 60).ceil() : null;
  }

  final iso = RegExp(
    r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    caseSensitive: false,
  ).firstMatch(text);
  final labeled = RegExp(
    r'^(?:(\d+)\s*(?:時間|hours?|h)\s*)?'
    r'(?:(\d+)\s*(?:分鐘|分钟|分|minutes?|mins?|m)\s*)?'
    r'(?:(\d+)\s*(?:秒|seconds?|secs?|s))?$',
    caseSensitive: false,
  ).firstMatch(text);
  final match = iso ?? labeled;
  if (match == null) return null;
  final seconds =
      (int.tryParse(match[1] ?? '') ?? 0) * 3600 +
      (int.tryParse(match[2] ?? '') ?? 0) * 60 +
      (int.tryParse(match[3] ?? '') ?? 0);
  return seconds > 0 ? (seconds / 60).ceil() : null;
}

int? structuredWorkDurationMinutes(Document page) {
  final durations = <int>{};
  for (final script in page.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    try {
      final data = jsonDecode(script.text);
      final rows = data is Map && data['@graph'] is List
          ? data['@graph'] as List
          : data is List
          ? data
          : [data];
      durations.addAll([
        for (final row in rows.whereType<Map>())
          if (row['@type'] == 'VideoObject' || row['@type'] == 'Movie')
            ?parseWorkDurationMinutes(row['duration']),
      ]);
    } on FormatException {
      continue;
    }
  }
  return durations.length == 1 ? durations.single : null;
}
