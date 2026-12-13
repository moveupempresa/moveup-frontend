class ApiConfig {
  // Your computer's LAN IP — phone and computer must be on the same Wi-Fi.
  static const String serverUrl = 'http://13.60.213.176:3000';
  static const String baseUrl = '$serverUrl/api';

  // Universal/App Link domain (see home_screen.dart's deep-link handler),
  // not the API server — this is the public-facing link shared with others.
  static const String webUrl = 'https://atryumapp.com';

  static String mediaUrl(String relativePath) => '$serverUrl$relativePath';

  static String eventUrl(String eventId) => '$webUrl/evento/$eventId';
}
