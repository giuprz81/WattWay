import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';

import 'application/plan_routes.dart';
import 'config/backend_config.dart';
import 'domain/route_provider.dart';
import 'diagnostics/backend_diagnostic_logger.dart';
import 'http/routes_handler.dart';
import 'infrastructure/google_routes_provider.dart';

const healthPath = '/health';

Handler createApp({
  required BackendConfig config,
  RouteProvider? routeProvider,
  http.Client? googleRoutesClient,
  void Function(String message)? diagnosticWriter,
}) {
  final diagnostics = BackendDiagnosticLogger(
    sensitiveValues: [
      if (config.googleRoutesApiKey != null) config.googleRoutesApiKey!,
    ],
    writeLine: diagnosticWriter,
  );
  void reportPlanRoutesError(Object error, StackTrace stackTrace) {
    diagnostics.logUnexpected(
      context: 'PlanRoutesUseCase.call',
      error: error,
      stackTrace: stackTrace,
    );
  }

  final useCase = PlanRoutesUseCase(
    routeProvider ??
        GoogleRoutesProvider(
          apiKey: config.googleRoutesApiKey,
          client: googleRoutesClient,
          diagnosticLogger: diagnostics,
        ),
    onUnexpectedError: reportPlanRoutesError,
  );
  final routesHandler = Pipeline()
      .addMiddleware(corsMiddleware(config.allowedWebOrigins))
      .addHandler(
        createRoutesHandler(
          planRoutes: useCase,
          onUnexpectedError: (error, stackTrace) {
            diagnostics.logUnexpected(
              context: 'RoutesHandler',
              error: error,
              stackTrace: stackTrace,
            );
          },
        ),
      );

  return (request) async {
    if (request.url.pathSegments.join('/') == healthPath.substring(1)) {
      if (request.method != 'GET') {
        return Response(405, headers: const {'allow': 'GET'});
      }
      return Response.ok(
        '{"status":"ok"}',
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return routesHandler(request);
  };
}
