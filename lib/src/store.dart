import 'package:url_launcher/url_launcher.dart';

/// No requests happen until the user chooses to visit the store.
abstract final class BadgeStore {
  static Uri product({String? partner}) {
    if (partner != null &&
        !RegExp(r'^[a-zA-Z0-9_-]{1,48}$').hasMatch(partner)) {
      throw ArgumentError('Use a short public partner slug.');
    }
    return Uri.https(
      'hype-muse.com',
      '/product/pixel-badge/',
      partner == null
          ? null
          : {
              'utm_source': partner,
              'utm_medium': 'app',
              'utm_campaign': 'badge_sdk',
            },
    );
  }

  static Future<bool> open({String? partner}) => launchUrl(
    product(partner: partner),
    mode: LaunchMode.externalApplication,
  );
}
