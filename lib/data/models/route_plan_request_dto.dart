import '../../domain/entities/route_request.dart';

class RoutePlanRequestDto {
  const RoutePlanRequestDto({
    required this.originQuery,
    required this.destinationQuery,
  });

  factory RoutePlanRequestDto.fromDomain(RouteRequest request) =>
      RoutePlanRequestDto(
        originQuery: request.origin.query.trim(),
        destinationQuery: request.destination.query.trim(),
      );

  final String originQuery;
  final String destinationQuery;

  Map<String, Object> toJson() => {
    'origin': {'query': originQuery},
    'destination': {'query': destinationQuery},
  };
}
