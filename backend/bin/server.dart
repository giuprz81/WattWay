import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:wattway_routes_backend/wattway_routes_backend.dart';

Future<void> main() async {
  late final BackendConfig config;
  try {
    config = BackendConfig.fromEnvironment(Platform.environment);
  } on FormatException {
    stderr.writeln(
      'Invalid backend configuration. Check HOST, PORT, and ALLOWED_WEB_ORIGINS.',
    );
    exitCode = 78;
    return;
  }

  if (config.googleRoutesApiKey == null) {
    stderr.writeln(
      'GOOGLE_ROUTES_API_KEY is not configured; route requests will return a controlled service-unavailable response.',
    );
  }
  final handler = createApp(config: config);
  final server = await shelf_io.serve(handler, config.host, config.port);
  stdout.writeln(
    'WattWay routes backend listening on ${server.address.address}:${server.port}',
  );
}
