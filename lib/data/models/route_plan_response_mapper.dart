import '../../domain/entities/route_option.dart';
import 'route_plan_response_dto.dart';

class RoutePlanResponseMapper {
  const RoutePlanResponseMapper();

  static const int _maxSafeMicroseconds = 9007199254740991;

  List<RouteOption> toDomain(RoutePlanResponseDto response) {
    final ids = <String>{};
    return List.unmodifiable(
      response.routes.map((dto) {
        final id = dto.id;
        if (id.trim().isEmpty || !ids.add(id)) {
          throw const FormatException(
            'Route ids must be non-empty and unique.',
          );
        }
        if (dto.distanceMeters < 0) {
          throw const FormatException('Route distance must not be negative.');
        }

        final seconds = dto.durationSeconds.toDouble();
        final durationMicroseconds = seconds * Duration.microsecondsPerSecond;
        if (!seconds.isFinite ||
            seconds < 0 ||
            !durationMicroseconds.isFinite ||
            durationMicroseconds > _maxSafeMicroseconds) {
          throw const FormatException(
            'Route duration is outside the safe range.',
          );
        }

        final distanceKm = dto.distanceMeters / 1000.0;
        if (!distanceKm.isFinite) {
          throw const FormatException('Route distance cannot be represented.');
        }
        return RouteOption(
          id: id,
          distanceKm: distanceKm,
          duration: Duration(microseconds: durationMicroseconds.round()),
        );
      }),
    );
  }
}
