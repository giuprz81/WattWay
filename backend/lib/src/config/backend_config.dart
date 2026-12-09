import 'dart:io' show Platform;

class BackendConfig {
  const BackendConfig({
    this.host = '127.0.0.1',
    this.port = 8080,
    this.allowedWebOrigins = const [],
    this.googleRoutesApiKey,
  });

  factory BackendConfig.fromEnvironment([Map<String, String>? environment]) {
    final values = environment ?? Platform.environment;
    final host = values['HOST']?.trim();
    if (host != null && host.isEmpty) {
      throw const FormatException('HOST must not be empty.');
    }
    final portText = values['PORT'];
    final port = portText == null || portText.trim().isEmpty
        ? 8080
        : int.tryParse(portText.trim());
    if (port == null || port < 1 || port > 65535) {
      throw const FormatException('PORT must be an integer from 1 to 65535.');
    }

    final origins = (values['ALLOWED_WEB_ORIGINS'] ?? '')
        .split(',')
        .map((origin) => origin.trim())
        .where((origin) => origin.isNotEmpty)
        .map(_validatedOrigin)
        .toSet()
        .toList(growable: false);

    final apiKey = values['GOOGLE_ROUTES_API_KEY']?.trim();
    return BackendConfig(
      host: host == null ? '127.0.0.1' : host,
      port: port,
      allowedWebOrigins: List.unmodifiable(origins),
      googleRoutesApiKey: apiKey == null || apiKey.isEmpty ? null : apiKey,
    );
  }

  static String _validatedOrigin(String origin) {
    final uri = Uri.tryParse(origin);
    if (origin == '*' ||
        uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        uri.path.isNotEmpty && uri.path != '/') {
      throw const FormatException(
        'ALLOWED_WEB_ORIGINS contains an invalid origin.',
      );
    }
    return uri.origin;
  }

  final String host;
  final int port;
  final List<String> allowedWebOrigins;
  final String? googleRoutesApiKey;

  /// Region bias for Google Routes; this is not a geographic boundary.
  static const String regionCode = 'EC';
}
