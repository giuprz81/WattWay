import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wattway/data/datasources/geolocator_location_data_source.dart';
import 'package:wattway/domain/repositories/device_location_repository.dart';

void main() {
  test('returns a one-shot position after permission is granted', () async {
    final gateway = _FakeGeolocatorGateway();
    final source = GeolocatorLocationDataSource(pluginGateway: gateway);

    final position = await source.getCurrentPosition();

    expect(position, (latitude: -0.1807, longitude: -78.4678));
    expect(gateway.serviceChecks, 1);
    expect(gateway.permissionChecks, 1);
    expect(gateway.permissionRequests, 0);
    expect(gateway.positionRequests, 1);
    expect(gateway.requestedTimeLimit, const Duration(seconds: 15));
  });

  test('requests permission when Windows reports denied', () async {
    final gateway = _FakeGeolocatorGateway(
      permission: LocationPermission.denied,
      requestedPermission: LocationPermission.whileInUse,
    );
    final source = GeolocatorLocationDataSource(pluginGateway: gateway);

    await source.getCurrentPosition();

    expect(gateway.permissionRequests, 1);
    expect(gateway.positionRequests, 1);
  });

  test('maps a denied permission to the semantic failure', () async {
    final gateway = _FakeGeolocatorGateway(
      permission: LocationPermission.denied,
      requestedPermission: LocationPermission.denied,
    );
    final source = GeolocatorLocationDataSource(pluginGateway: gateway);

    await expectLater(
      source.getCurrentPosition(),
      throwsA(_failure(DeviceLocationFailure.permissionDenied)),
    );
    expect(gateway.positionRequests, 0);
  });

  test(
    'maps a disabled location service without requesting a position',
    () async {
      final gateway = _FakeGeolocatorGateway(serviceEnabled: false);
      final source = GeolocatorLocationDataSource(pluginGateway: gateway);

      await expectLater(
        source.getCurrentPosition(),
        throwsA(_failure(DeviceLocationFailure.serviceUnavailable)),
      );
      expect(gateway.permissionChecks, 0);
      expect(gateway.positionRequests, 0);
    },
  );

  test('maps acquisition timeout to the semantic failure', () async {
    final gateway = _FakeGeolocatorGateway(
      positionError: TimeoutException('plugin detail'),
    );
    final source = GeolocatorLocationDataSource(pluginGateway: gateway);

    await expectLater(
      source.getCurrentPosition(),
      throwsA(_failure(DeviceLocationFailure.timeout)),
    );
  });

  test('maps plugin permission and service exceptions', () async {
    for (final entry in <(Object, DeviceLocationFailure)>[
      (
        const PermissionDeniedException('private plugin message'),
        DeviceLocationFailure.permissionDenied,
      ),
      (
        const LocationServiceDisabledException(),
        DeviceLocationFailure.serviceUnavailable,
      ),
    ]) {
      final source = GeolocatorLocationDataSource(
        pluginGateway: _FakeGeolocatorGateway(positionError: entry.$1),
      );

      await expectLater(
        source.getCurrentPosition(),
        throwsA(_failure(entry.$2)),
      );
    }
  });

  test(
    'maps unexpected provider errors without exposing their detail',
    () async {
      final source = GeolocatorLocationDataSource(
        pluginGateway: _FakeGeolocatorGateway(
          positionError: StateError('private platform detail'),
        ),
      );

      await expectLater(
        source.getCurrentPosition(),
        throwsA(_failure(DeviceLocationFailure.unexpected)),
      );
    },
  );

  test('Web delegates permission prompting to getCurrentPosition', () async {
    final gateway = _FakeGeolocatorGateway(
      permission: LocationPermission.denied,
      serviceEnabled: false,
    );
    final source = GeolocatorLocationDataSource(
      pluginGateway: gateway,
      isWeb: true,
    );

    await source.getCurrentPosition();

    expect(gateway.serviceChecks, 0);
    expect(gateway.permissionChecks, 0);
    expect(gateway.permissionRequests, 0);
    expect(gateway.positionRequests, 1);
  });
}

Matcher _failure(DeviceLocationFailure failure) =>
    isA<DeviceLocationException>().having(
      (exception) => exception.failure,
      'failure',
      failure,
    );

class _FakeGeolocatorGateway implements GeolocatorPluginGateway {
  _FakeGeolocatorGateway({
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
    this.requestedPermission = LocationPermission.whileInUse,
    this.positionError,
  });

  final bool serviceEnabled;
  final LocationPermission permission;
  final LocationPermission requestedPermission;
  final Object? positionError;

  int serviceChecks = 0;
  int permissionChecks = 0;
  int permissionRequests = 0;
  int positionRequests = 0;
  Duration? requestedTimeLimit;

  @override
  Future<bool> isLocationServiceEnabled() async {
    serviceChecks++;
    return serviceEnabled;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    permissionChecks++;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    return requestedPermission;
  }

  @override
  Future<DevicePosition> getCurrentPosition({
    required Duration timeLimit,
  }) async {
    positionRequests++;
    requestedTimeLimit = timeLimit;
    if (positionError != null) throw positionError!;
    return (latitude: -0.1807, longitude: -78.4678);
  }
}
