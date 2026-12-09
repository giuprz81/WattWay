import 'dart:async';

import 'package:http/http.dart' as http;

import '../../domain/entities/route_option.dart';
import '../../domain/entities/route_request.dart';
import '../../domain/repositories/route_repository.dart';
import '../datasources/route_data_source.dart';
import '../models/route_plan_request_dto.dart';
import '../models/route_plan_response_mapper.dart';

class BackendRouteRepository implements RouteRepository {
  const BackendRouteRepository(
    this._dataSource, {
    this._responseMapper = const RoutePlanResponseMapper(),
  });

  final RouteDataSource _dataSource;
  final RoutePlanResponseMapper _responseMapper;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    try {
      request.validate();
    } on RouteRequestValidationException catch (error) {
      throw RouteRepositoryException(
        RouteRepositoryFailure.invalidRequest,
        endpoint: switch (error.failure) {
          RouteRequestFailure.missingOrigin => RouteRequestEndpoint.origin,
          RouteRequestFailure.missingDestination =>
            RouteRequestEndpoint.destination,
          _ => null,
        },
      );
    }

    try {
      final response = await _dataSource.findRoutes(
        RoutePlanRequestDto.fromDomain(request),
      );
      return _responseMapper.toDomain(response);
    } on RouteDataSourceException catch (error) {
      throw RouteRepositoryException(
        _mapApiFailure(error.apiCode, error.statusCode),
        endpoint: _mapEndpoint(error.endpoint),
      );
    } on TimeoutException {
      throw const RouteRepositoryException(RouteRepositoryFailure.timeout);
    } on http.ClientException {
      throw const RouteRepositoryException(RouteRepositoryFailure.unavailable);
    } on FormatException {
      throw const RouteRepositoryException(
        RouteRepositoryFailure.invalidResponse,
      );
    } catch (_) {
      throw const RouteRepositoryException(RouteRepositoryFailure.unexpected);
    }
  }

  static RouteRepositoryFailure _mapApiFailure(String? code, int? statusCode) {
    final normalized = code
        ?.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toLowerCase();
    final fromCode = switch (normalized) {
      'requestinvalid' ||
      'invalidrequest' => RouteRepositoryFailure.invalidRequest,
      'locationnotfound' => RouteRepositoryFailure.locationNotFound,
      'locationambiguous' => RouteRepositoryFailure.locationAmbiguous,
      'locationnotdrivable' => RouteRepositoryFailure.locationNotDrivable,
      'ratelimited' => RouteRepositoryFailure.rateLimited,
      'unavailable' ||
      'providerunavailable' ||
      'routeserviceunavailable' => RouteRepositoryFailure.unavailable,
      'timeout' ||
      'providertimeout' ||
      'routeservicetimeout' => RouteRepositoryFailure.timeout,
      'invalidresponse' ||
      'providerinvalidresponse' ||
      'routeserviceinvalidresponse' => RouteRepositoryFailure.invalidResponse,
      'unexpected' || 'internalerror' => RouteRepositoryFailure.unexpected,
      _ => null,
    };
    if (fromCode != null) return fromCode;

    return switch (statusCode) {
      400 || 422 => RouteRepositoryFailure.invalidRequest,
      408 || 504 => RouteRepositoryFailure.timeout,
      429 => RouteRepositoryFailure.rateLimited,
      502 || 503 => RouteRepositoryFailure.unavailable,
      _ => RouteRepositoryFailure.unexpected,
    };
  }

  static RouteRequestEndpoint? _mapEndpoint(String? endpoint) =>
      switch (endpoint?.toLowerCase()) {
        'origin' => RouteRequestEndpoint.origin,
        'destination' => RouteRequestEndpoint.destination,
        _ => null,
      };
}
