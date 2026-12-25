/// Zentrale Konfiguration. Die Basis-URL kann beim Build überschrieben werden:
/// `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:31900/api/v1`
class AppConfig {
  const AppConfig._();

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://benconnect.cyou/api/v1',
  );
}
