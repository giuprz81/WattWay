import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/route_api_error_dto.dart';
import '../models/route_plan_request_dto.dart';
import '../models/route_plan_response_dto.dart';
import 'route_data_source.dart';

class HttpRouteDataSource implements RouteDataSource {
  HttpRouteDataSource({
    required Uri baseUri,
    required this.client,
    this.requestTimeout = const Duration(seconds: 20),
  }) : _routesUri = _routesEndpoint(baseUri);

  final http.Client client;
  final Uri _routesUri;
  final Duration requestTimeout;

  @override
  Future<RoutePlanResponseDto> findRoutes(RoutePlanRequestDto request) async {
    late final http.Response response;
    try {
      response = await client
          .post(
            _routesUri,
            headers: const {
              'accept': 'application/json',
              'content-type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      rethrow;
    } on http.ClientException {
      rethrow;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response);
    }

    try {
      return RoutePlanResponseDto.fromJson(jsonDecode(response.body));
    } on FormatException {
      throw RouteDataSourceException(
        statusCode: response.statusCode,
        apiCode: 'invalidResponse',
      );
    } on TypeError {
      throw RouteDataSourceException(
        statusCode: response.statusCode,
        apiCode: 'invalidResponse',
      );
    }
  }

  RouteDataSourceException _apiException(http.Response response) {
    try {
      final error = RouteApiErrorDto.fromJson(jsonDecode(response.body));
      return RouteDataSourceException(
        statusCode: response.statusCode,
        apiCode: error.code,
        endpoint: error.endpoint?.name,
      );
    } on FormatException {
      return RouteDataSourceException(statusCode: response.statusCode);
    } on TypeError {
      return RouteDataSourceException(statusCode: response.statusCode);
    }
  }

  static Uri _routesEndpoint(Uri baseUri) {
    if ((baseUri.scheme != 'http' && baseUri.scheme != 'https') ||
        baseUri.host.isEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment) {
      throw ArgumentError.value(
        baseUri,
        'baseUri',
        'Must be an HTTP(S) base URI.',
      );
    }
    return baseUri.resolve('/api/v1/routes');
  }
}
