enum RouteEndpoint { origin, destination }

class RouteRequest {
  const RouteRequest({
    required this.originQuery,
    required this.destinationQuery,
  });

  final String originQuery;
  final String destinationQuery;

  RouteEndpoint? get invalidEndpoint {
    if (originQuery.trim().isEmpty) return RouteEndpoint.origin;
    if (destinationQuery.trim().isEmpty) return RouteEndpoint.destination;
    return null;
  }
}

class RouteOption {
  const RouteOption({
    required this.id,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final String id;
  final int distanceMeters;
  final num durationSeconds;
}
