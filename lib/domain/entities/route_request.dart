class RouteLocation {
  const RouteLocation(this.query);

  final String query;
}

class RouteRequest {
  const RouteRequest({
    required this.origin,
    required this.destination,
    required this.initialBatteryPercent,
    required this.minimumArrivalBatteryPercent,
  });

  final RouteLocation origin;
  final RouteLocation destination;
  final int initialBatteryPercent;
  final int minimumArrivalBatteryPercent;

  void validate() {
    if (origin.query.trim().isEmpty) {
      throw const RouteRequestValidationException(
        RouteRequestFailure.missingOrigin,
      );
    }
    if (destination.query.trim().isEmpty) {
      throw const RouteRequestValidationException(
        RouteRequestFailure.missingDestination,
      );
    }
    if (initialBatteryPercent < 0 || initialBatteryPercent > 100) {
      throw const RouteRequestValidationException(
        RouteRequestFailure.invalidInitialBatteryPercent,
      );
    }
    if (minimumArrivalBatteryPercent < 0 ||
        minimumArrivalBatteryPercent > 100) {
      throw const RouteRequestValidationException(
        RouteRequestFailure.invalidMinimumArrivalBatteryPercent,
      );
    }
  }
}

enum RouteRequestFailure {
  missingOrigin,
  missingDestination,
  invalidInitialBatteryPercent,
  invalidMinimumArrivalBatteryPercent,
}

class RouteRequestValidationException implements Exception {
  const RouteRequestValidationException(this.failure);

  final RouteRequestFailure failure;

  @override
  String toString() => 'Route request validation failed: $failure';
}
