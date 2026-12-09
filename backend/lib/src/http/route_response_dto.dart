import '../domain/route_request.dart';

class RouteResponseDto {
  const RouteResponseDto({required this.requestId, required this.routes});

  final String requestId;
  final List<RouteResponseOptionDto> routes;

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'routes': routes.map((route) => route.toJson()).toList(growable: false),
  };
}

class RouteResponseOptionDto {
  const RouteResponseOptionDto({
    required this.id,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  factory RouteResponseOptionDto.fromDomain(RouteOption route) =>
      RouteResponseOptionDto(
        id: route.id,
        distanceMeters: route.distanceMeters,
        durationSeconds: route.durationSeconds,
      );

  final String id;
  final int distanceMeters;
  final num durationSeconds;

  Map<String, Object> toJson() => {
    'id': id,
    'distanceMeters': distanceMeters,
    'durationSeconds': durationSeconds,
  };
}
