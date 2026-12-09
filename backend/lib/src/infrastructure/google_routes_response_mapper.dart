import '../domain/route_request.dart';

class GoogleRoutesResponseMapper {
  const GoogleRoutesResponseMapper();

  static const int _maxSafeDurationMicroseconds = 9007199254740991;
  static final RegExp _durationPattern = RegExp(r'^(\d+)(?:\.(\d{1,9}))?s$');

  List<RouteOption> toDomain(Object? responseJson) {
    if (responseJson is! Map<String, dynamic>) {
      throw const FormatException('Routes response must be an object.');
    }
    final routes = responseJson['routes'];
    if (routes is! List) {
      throw const FormatException(
        'Routes response must contain a routes list.',
      );
    }

    return List.unmodifiable([
      for (var index = 0; index < routes.length; index++)
        _routeFromJson(routes[index], index),
    ]);
  }

  RouteOption _routeFromJson(Object? routeJson, int index) {
    if (routeJson is! Map<String, dynamic>) {
      throw const FormatException('Route item must be an object.');
    }
    final distanceMeters = routeJson['distanceMeters'];
    final durationValue = routeJson['duration'];
    if (distanceMeters is! int || distanceMeters < 0) {
      throw const FormatException('Route distanceMeters is invalid.');
    }
    if (durationValue is! String) {
      throw const FormatException('Route duration is invalid.');
    }

    final durationSeconds = _parseDurationSeconds(durationValue);
    return RouteOption(
      id: 'route-${index + 1}',
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
    );
  }

  num _parseDurationSeconds(String value) {
    final match = _durationPattern.firstMatch(value);
    if (match == null) {
      throw const FormatException('Route duration must use seconds format.');
    }
    final seconds = num.tryParse(value.substring(0, value.length - 1));
    if (seconds == null) {
      throw const FormatException('Route duration cannot be parsed.');
    }
    final secondsAsDouble = seconds.toDouble();
    final microseconds = secondsAsDouble * Duration.microsecondsPerSecond;
    if (!secondsAsDouble.isFinite ||
        secondsAsDouble < 0 ||
        !microseconds.isFinite ||
        microseconds > _maxSafeDurationMicroseconds) {
      throw const FormatException('Route duration is outside the safe range.');
    }
    return seconds;
  }
}
