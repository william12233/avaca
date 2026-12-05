import 'package:avaca/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

enum ActressLabel {
  censored(Color(0xFFB8A1B5), ['有碼', '有码', 'モザイクあり', 'censored']),
  uncensored(Color(0xFF96ADA1), ['無碼', '无码', '無修正', 'uncensored']),
  western(Color(0xFF97A9BE), ['歐美', '欧美', '洋物', 'western']),
  fc2(Color(0xFFC1AD92), ['fc2']),
  domestic(Color(0xFFC4A09C), ['國產', '国产', '国内', 'domestic']);

  const ActressLabel(this.defaultColor, this._aliases);

  final Color defaultColor;
  final List<String> _aliases;

  static final _byAlias = {
    for (final label in values)
      for (final alias in label._aliases) alias: label,
  };

  String localizedName(AppLocalizations l10n) => switch (this) {
    censored => l10n.attrCensored,
    uncensored => l10n.attrUncensored,
    western => l10n.attrWestern,
    fc2 => l10n.attrFc2,
    domestic => l10n.attrDomestic,
  };

  static Set<ActressLabel> fromCard(String value) => {
    for (final token in value.split(','))
      if (_byAlias[token.trim().toLowerCase()] case final ActressLabel label)
        label,
  };
}
