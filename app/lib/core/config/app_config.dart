import 'package:flutter/foundation.dart';

/// Default configuration for the companion YouTube Music backend.
///
/// - Android emulator reaches host machine localhost via `http://10.0.2.2:8000`
/// - iOS simulator reaches host machine localhost via `http://127.0.0.1:8000`
/// - Physical devices should point to your computer's LAN IP (editable in Settings)
class AppConfig {
  AppConfig._();

  static const int defaultPort = 8000;

  static String get defaultBackendUrl {
    if (kIsWeb) return 'http://127.0.0.1:$defaultPort';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$defaultPort';
    }
    return 'http://127.0.0.1:$defaultPort';
  }
}
