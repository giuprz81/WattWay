class RoutePlanResponseDto {
  const RoutePlanResponseDto({required this.requestId, required this.routes});

  factory RoutePlanResponseDto.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Route response must be a JSON object.');
    }
    final requestId = json['requestId'];
    final routes = json['routes'];
    if (requestId is! String || requestId.trim().isEmpty) {
      throw const FormatException('Route response requestId is invalid.');
    }
    if (routes is! List) {
      throw const FormatException('Route response routes must be a list.');
    }

    return RoutePlanResponseDto(
      requestId: requestId,
      routes: List.unmodifiable(routes.map(RouteOptionDto.fromJson)),
    );
  }

  final String requestId;
  final List<RouteOptionDto> routes;
}

class RouteOptionDto {
  const RouteOptionDto({
    required this.id,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  factory RouteOptionDto.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Route option must be a JSON object.');
    }
    final id = json['id'];
    final distanceMeters = json['distanceMeters'];
    final durationSeconds = json['durationSeconds'];
    if (id is! String || distanceMeters is! int || durationSeconds is! num) {
      throw const FormatException('Route option fields have invalid types.');
    }
    return RouteOptionDto(
      id: id,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
    );
  }

  final String id;
  final int distanceMeters;
  final num durationSeconds;
}
