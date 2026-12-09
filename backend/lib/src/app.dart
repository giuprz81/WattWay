import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';

import 'application/plan_routes.dart';
import 'config/backend_config.dart';
import 'domain/route_provider.dart';
import 'http/routes_handler.dart';
import 'infrastructure/google_routes_provider.dart';

const healthPath = '/health';

Handler createApp({
  required BackendConfig config,
  RouteProvider? routeProvider,
  http.Client? googleRoutesClient,
}) {
  final useCase = PlanRoutesUseCase(
    routeProvider ??
        GoogleRoutesProvider(
          apiKey: config.googleRoutesApiKey,
          client: googleRoutesClient,
        ),
  );
  final routesHandler = Pipeline()
      .addMiddleware(corsMiddleware(config.allowedWebOrigins))
      .addHandler(createRoutesHandler(planRoutes: useCase));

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
