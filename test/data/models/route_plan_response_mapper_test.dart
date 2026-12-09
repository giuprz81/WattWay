import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/models/route_plan_response_dto.dart';
import 'package:wattway/data/models/route_plan_response_mapper.dart';

void main() {
  const mapper = RoutePlanResponseMapper();

  test('converts meters and seconds to domain units', () {
    final routes = mapper.toDomain(
      const RoutePlanResponseDto(
        requestId: 'req_1',
        routes: [
          RouteOptionDto(
            id: 'route-1',
            distanceMeters: 100000,
            durationSeconds: 7200,
          ),
        ],
      ),
    );

    expect(routes.single.id, 'route-1');
    expect(routes.single.distanceKm, 100);
    expect(routes.single.duration, const Duration(hours: 2));
  });

  test('preserves an empty routes list', () {
    expect(
      mapper.toDomain(
        const RoutePlanResponseDto(requestId: 'req_1', routes: []),
      ),
      isEmpty,
    );
  });

  test('rejects blank and duplicate route ids', () {
    expect(
      () => mapper.toDomain(
        const RoutePlanResponseDto(
          requestId: 'req_1',
          routes: [
            RouteOptionDto(id: '  ', distanceMeters: 0, durationSeconds: 0),
          ],
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => mapper.toDomain(
        const RoutePlanResponseDto(
          requestId: 'req_1',
          routes: [
            RouteOptionDto(id: 'same', distanceMeters: 0, durationSeconds: 0),
            RouteOptionDto(id: 'same', distanceMeters: 1, durationSeconds: 1),
          ],
        ),
      ),
      throwsFormatException,
    );
  });

  test('rejects negative distance and duration', () {
    expect(
      () => mapper.toDomain(
        const RoutePlanResponseDto(
          requestId: 'req_1',
          routes: [
            RouteOptionDto(id: 'r1', distanceMeters: -1, durationSeconds: 0),
          ],
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => mapper.toDomain(
        const RoutePlanResponseDto(
          requestId: 'req_1',
          routes: [
            RouteOptionDto(id: 'r1', distanceMeters: 0, durationSeconds: -0.1),
          ],
        ),
      ),
      throwsFormatException,
    );
  });

  test('rejects non-finite and unsafe durations', () {
    for (final value in [double.nan, double.infinity, 9007199255.0]) {
      expect(
        () => mapper.toDomain(
          RoutePlanResponseDto(
            requestId: 'req_1',
            routes: [
              RouteOptionDto(
                id: 'r1',
                distanceMeters: 0,
                durationSeconds: value,
              ),
            ],
          ),
        ),
        throwsFormatException,
      );
    }
  });
}
