import 'package:flutter/widgets.dart';
import 'catalog.g.dart';

/// Supply these locales to the host MaterialApp along with the Flutter localization delegates.
abstract final class BadgeText {
  static final supportedLocales = <Locale>[
    const Locale('en'),
    for (final tag in badgeCatalog.keys)
      if (tag == 'zh-Hant')
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
      else if (tag == 'zh')
        const Locale('zh')
      else if (tag == 'en-GB')
        const Locale('en', 'GB')
      else if (tag != 'en')
        Locale(tag),
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    for (final region in ['TW', 'HK', 'MO']) Locale('zh', region),
  ];

  static String lookup(Locale locale, String key) {
    final language = locale.languageCode.toLowerCase();
    final country = locale.countryCode?.toUpperCase();
    final script = locale.scriptCode?.toLowerCase();
    var tag = language;
    if (language == 'zh' || language == 'cmn') {
      tag =
          script == 'hant' ||
              (script != 'hans' && ['TW', 'MO', 'HK'].contains(country))
          ? 'zh-Hant'
          : 'zh';
    } else if (language == 'en' && country == 'GB') {
      tag = 'en-GB';
    } else if (language == 'in') {
      tag = 'id';
    }
    return badgeCatalog[tag]?[key] ?? badgeCatalog['en']![key] ?? key;
  }
}

extension BadgeTranslations on BuildContext {
  String badge(String key) =>
      BadgeText.lookup(Localizations.localeOf(this), key);
}

String badgeErrorKey(String code) => switch (code) {
  'PERMISSION' || 'PERMISSION_DENIED' || 'UNAUTHORIZED' => 'denied',
  'DISCONNECTED' || 'NOT_CONNECTED' => 'lost',
  'BAD_TARGET' || 'INVALID_ADDRESS' => 'invalid',
  'BUSY' || 'IN_PROGRESS' => 'busy',
  'TIMEOUT' || 'UNCONFIRMED' => 'noAck',
  'INVALID_PHOTO' || 'INVALID_IMAGE' || 'FORMAT' => 'photo',
  _ => 'retry',
};
