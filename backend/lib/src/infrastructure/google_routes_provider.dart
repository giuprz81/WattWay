import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/backend_config.dart';
import '../diagnostics/backend_diagnostic_logger.dart';
import '../domain/route_provider.dart';
import '../domain/route_request.dart';
import 'google_routes_response_mapper.dart';

class GoogleRoutesProvider implements RouteProvider {
  GoogleRoutesProvider({
    required String? apiKey,
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 15),
    Uri? endpoint,
    this.responseMapper = const GoogleRoutesResponseMapper(),
    this.diagnosticLogger,
  }) : _apiKey = apiKey?.trim(),
       _client = client ?? _defaultClient(apiKey),
       endpoint = endpoint ?? _computeRoutesEndpoint;

  static final Uri _computeRoutesEndpoint = Uri.https(
    'routes.googleapis.com',
    '/directions/v2:computeRoutes',
  );

  final String? _apiKey;
  final http.Client? _client;
  final Duration requestTimeout;
  final Uri endpoint;
  final GoogleRoutesResponseMapper responseMapper;
  final BackendDiagnosticLogger? diagnosticLogger;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    final invalidEndpoint = request.invalidEndpoint;
    if (invalidEndpoint != null) {
      throw RouteFailureException(
        RouteFailure.requestInvalid,
        endpoint: invalidEndpoint,
      );
    }

    final apiKey = _apiKey;
    final client = _client;
    if (apiKey == null || apiKey.isEmpty || client == null) {
      throw const RouteFailureException(RouteFailure.routeServiceUnavailable);
    }

    late final http.Response response;
    try {
      response = await client
          .post(
            endpoint,
            headers: {
              'accept': 'application/json',
              'content-type': 'application/json; charset=utf-8',
              'x-goog-api-key': apiKey,
              'x-goog-fieldmask': 'routes.distanceMeters,routes.duration',
            },
            body: jsonEncode({
              'origin': {'address': request.originQuery.trim()},
              'destination': {'address': request.destinationQuery.trim()},
              'travelMode': 'DRIVE',
              'routingPreference': 'TRAFFIC_AWARE',
              'computeAlternativeRoutes': true,
              'regionCode': BackendConfig.regionCode,
            }),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const RouteFailureException(RouteFailure.routeServiceTimeout);
    } on http.ClientException {
      throw const RouteFailureException(RouteFailure.routeServiceUnavailable);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final failure = _failureForHttpStatus(response.statusCode);
      if (failure == RouteFailure.internalError) {
        diagnosticLogger?.logUpstreamHttpFailure(
          statusCode: response.statusCode,
          mappedFailure: failure.name,
        );
      }
      throw RouteFailureException(failure);
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return responseMapper.toDomain(decoded);
    } on FormatException {
      throw const RouteFailureException(
        RouteFailure.routeServiceInvalidResponse,
      );
    } on TypeError {
      throw const RouteFailureException(
        RouteFailure.routeServiceInvalidResponse,
      );
    }
  }

  static RouteFailure _failureForHttpStatus(int statusCode) {
    if (statusCode == 429) return RouteFailure.rateLimited;
    if (statusCode == 408 || statusCode == 504) {
      return RouteFailure.routeServiceTimeout;
    }
    if (statusCode == 401 || statusCode == 403) {
      return RouteFailure.routeServiceUnavailable;
    }
    if (statusCode >= 500 && statusCode <= 599) {
      return RouteFailure.routeServiceUnavailable;
    }
    // A valid WattWay request rejected by Google usually indicates an
    // upstream configuration/request problem. Do not mislabel it as a
    // location-specific failure without explicit evidence.
    return RouteFailure.internalError;
  }

  static http.Client? _defaultClient(String? apiKey) =>
      apiKey == null || apiKey.trim().isEmpty ? null : http.Client();
}
