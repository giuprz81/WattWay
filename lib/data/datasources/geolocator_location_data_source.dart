import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

import '../../domain/repositories/device_location_repository.dart';

typedef DevicePosition = ({double latitude, double longitude});

/// Narrow Data-layer boundary around the geolocator plugin.
///
/// Injecting this gateway keeps tests independent of physical device location.
abstract interface class GeolocatorPluginGateway {
  Future<bool> isLocationServiceEnabled();

  Future<LocationPermission> checkPermission();

  Future<LocationPermission> requestPermission();

  Future<DevicePosition> getCurrentPosition({required Duration timeLimit});
}

/// Acquires one current position and translates plugin failures to Domain.
class GeolocatorLocationDataSource {
  GeolocatorLocationDataSource({
    GeolocatorPluginGateway? pluginGateway,
    bool? isWeb,
    this.timeLimit = defaultTimeLimit,
  }) : _pluginGateway = pluginGateway ?? _GeolocatorPluginGateway(),
       _isWeb = isWeb ?? kIsWeb {
    if (timeLimit <= Duration.zero) {
      throw ArgumentError.value(timeLimit, 'timeLimit', 'Must be positive.');
    }
  }

  static const defaultTimeLimit = Duration(seconds: 15);

  final GeolocatorPluginGateway _pluginGateway;
  final bool _isWeb;
  final Duration timeLimit;

  Future<DevicePosition> getCurrentPosition() async {
    try {
      // The Web Geolocation API has no separate system location-service
      // switch. geolocator reports it as enabled there, so permission and
      // acquisition results are the meaningful signals.
      if (!_isWeb && !await _pluginGateway.isLocationServiceEnabled()) {
        throw const DeviceLocationException(
          DeviceLocationFailure.serviceUnavailable,
        );
      }

      if (_isWeb) {
        // Web checkPermission can report denied when the browser lacks the
        // Permissions API. getCurrentPosition triggers the browser prompt and
        // gives the authoritative result; requestPermission can collapse any
        // Web error into deniedForever, so it is deliberately not used here.
        return await _pluginGateway.getCurrentPosition(timeLimit: timeLimit);
      }

      var permission = await _pluginGateway.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _pluginGateway.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw const DeviceLocationException(
          DeviceLocationFailure.permissionDenied,
        );
      }
      return await _pluginGateway.getCurrentPosition(timeLimit: timeLimit);
    } on DeviceLocationException {
      rethrow;
    } on TimeoutException {
      throw const DeviceLocationException(DeviceLocationFailure.timeout);
    } on PermissionDeniedException {
      throw const DeviceLocationException(
        DeviceLocationFailure.permissionDenied,
      );
    } on LocationServiceDisabledException {
      throw const DeviceLocationException(
        DeviceLocationFailure.serviceUnavailable,
      );
    } catch (_) {
      // Keep plugin/platform details out of the Domain error exposed upward.
      throw const DeviceLocationException(DeviceLocationFailure.unexpected);
    }
  }
}

class _GeolocatorPluginGateway implements GeolocatorPluginGateway {
  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<DevicePosition> getCurrentPosition({
    required Duration timeLimit,
  }) async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: timeLimit,
      ),
    );
    return (latitude: position.latitude, longitude: position.longitude);
  }
}
