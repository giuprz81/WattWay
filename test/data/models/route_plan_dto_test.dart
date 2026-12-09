import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/models/route_api_error_dto.dart';
import 'package:wattway/data/models/route_plan_request_dto.dart';
import 'package:wattway/data/models/route_plan_response_dto.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/repositories/route_repository.dart';

void main() {
  group('RoutePlanRequestDto', () {
    test('serializes only text locations from the domain request', () {
      const request = RouteRequest(
        origin: RouteLocation(' Quito, Ecuador '),
        destination: RouteLocation('Cuenca, Ecuador'),
        initialBatteryPercent: 83,
        minimumArrivalBatteryPercent: 17,
      );

      expect(RoutePlanRequestDto.fromDomain(request).toJson(), {
        'origin': {'query': 'Quito, Ecuador'},
        'destination': {'query': 'Cuenca, Ecuador'},
      });
    });
  });

  group('RoutePlanResponseDto', () {
    test('parses route response fields', () {
      final response = RoutePlanResponseDto.fromJson({
        'requestId': 'req_1',
        'routes': [
          {'id': 'route-1', 'distanceMeters': 100000, 'durationSeconds': 7200},
        ],
      });

      expect(response.requestId, 'req_1');
      expect(response.routes.single.distanceMeters, 100000);
      expect(response.routes.single.durationSeconds, 7200);
    });

    test('accepts an empty routes list', () {
      final response = RoutePlanResponseDto.fromJson({
        'requestId': 'req_empty',
        'routes': <Object>[],
      });

      expect(response.routes, isEmpty);
    });

    test('rejects missing or malformed response fields', () {
      expect(
        () => RoutePlanResponseDto.fromJson({'requestId': '', 'routes': []}),
        throwsFormatException,
      );
      expect(
        () => RoutePlanResponseDto.fromJson({
          'requestId': 'req_1',
          'routes': [
            {'id': 'r1', 'distanceMeters': 1.5, 'durationSeconds': 5},
          ],
        }),
        throwsFormatException,
      );
    });
  });

  group('RouteApiErrorDto', () {
    test('reads semantic code and endpoint from error details', () {
      final error = RouteApiErrorDto.fromJson({
        'requestId': 'req_1',
        'error': {
          'code': 'locationNotFound',
          'message': 'Location could not be resolved',
          'retryable': false,
          'details': {'endpoint': 'destination'},
        },
      });

      expect(error.code, 'locationNotFound');
      expect(error.endpoint, RouteRequestEndpoint.destination);
      expect(error.message, 'Location could not be resolved');
    });

    test('also accepts endpoint at error level', () {
      final error = RouteApiErrorDto.fromJson({
        'error': {'code': 'locationAmbiguous', 'endpoint': 'origin'},
      });

      expect(error.endpoint, RouteRequestEndpoint.origin);
    });

    test('rejects an error without a semantic code', () {
      expect(
        () => RouteApiErrorDto.fromJson({
          'error': {'message': 'failed'},
        }),
        throwsFormatException,
      );
    });
  });
}
