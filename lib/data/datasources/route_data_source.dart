import '../models/route_plan_request_dto.dart';
import '../models/route_plan_response_dto.dart';

abstract interface class RouteDataSource {
  Future<RoutePlanResponseDto> findRoutes(RoutePlanRequestDto request);
}

class RouteDataSourceException implements Exception {
  const RouteDataSourceException({
    this.statusCode,
    this.apiCode,
    this.endpoint,
  });

  final int? statusCode;
  final String? apiCode;
  final String? endpoint;
}
