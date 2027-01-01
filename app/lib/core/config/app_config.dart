/// Default configuration for the companion YouTube Music backend.
///
/// Points to the hosted Render backend by default so fresh installs work
/// anywhere on Wi-Fi or mobile data. Users can still override it in Settings.
class AppConfig {
  AppConfig._();

  static const int defaultPort = 8000;
  static const String hostedBackendUrl = 'https://musica-backend-2pqf.onrender.com';

  static String get defaultBackendUrl => hostedBackendUrl;
}
