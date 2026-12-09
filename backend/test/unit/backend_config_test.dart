import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  test('uses safe defaults and Ecuador as a region preference', () {
    final config = BackendConfig.fromEnvironment(const {});

    expect(config.host, '127.0.0.1');
    expect(config.port, 8080);
    expect(config.allowedWebOrigins, isEmpty);
    expect(config.googleRoutesApiKey, isNull);
    expect(BackendConfig.regionCode, 'EC');
  });

  test(
    'reads port, allowlisted Web origins and secret value from environment',
    () {
      final config = BackendConfig.fromEnvironment(const {
        'HOST': 'localhost',
        'PORT': '9090',
        'ALLOWED_WEB_ORIGINS':
            ' https://wattway.example, http://localhost:5000 ',
        'GOOGLE_ROUTES_API_KEY': 'server-only-placeholder',
      });

      expect(config.port, 9090);
      expect(config.host, 'localhost');
      expect(config.allowedWebOrigins, [
        'https://wattway.example',
        'http://localhost:5000',
      ]);
      expect(config.googleRoutesApiKey, 'server-only-placeholder');
    },
  );

  test('rejects invalid ports and malformed origins', () {
    expect(
      () => BackendConfig.fromEnvironment(const {'PORT': '0'}),
      throwsFormatException,
    );
    expect(
      () => BackendConfig.fromEnvironment(const {
        'ALLOWED_WEB_ORIGINS': 'https://wattway.example/path',
      }),
      throwsFormatException,
    );
    expect(
      () => BackendConfig.fromEnvironment(const {'ALLOWED_WEB_ORIGINS': '*'}),
      throwsFormatException,
    );
    expect(
      () => BackendConfig.fromEnvironment(const {
        'ALLOWED_WEB_ORIGINS': 'https://user@wattway.example',
      }),
      throwsFormatException,
    );
  });
}
