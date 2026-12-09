import 'package:flutter/foundation.dart';

import '../../domain/entities/emergency_charging_candidate.dart';
import '../../domain/entities/emergency_charging_search_result.dart';
import '../../domain/entities/geo_coordinate.dart';
import '../../domain/entities/vehicle_profile.dart';
import '../../domain/repositories/charging_station_repository.dart';
import '../../domain/repositories/device_location_repository.dart';
import '../../domain/usecases/emergency_charging_search_use_case.dart';
import '../../domain/usecases/get_current_location_use_case.dart';
import '../../domain/usecases/load_vehicle_profile_use_case.dart';

enum EmergencyChargingStatus {
  initial,
  loadingLocation,
  loadingVehicleProfile,
  searchingStations,
  success,
  noReliableRecommendations,
  empty,
  permissionDenied,
  locationUnavailable,
  locationError,
  profileMissing,
  profileError,
  stationsError,
}

enum EmergencyChargingFailure {
  permissionDenied,
  locationUnavailable,
  locationTimeout,
  invalidCoordinates,
  unexpectedLocation,
  unexpectedProfileLoad,
  invalidSearchCriteria,
  stationRepositoryUnavailable,
  stationRepositoryTimeout,
  invalidStationResponse,
  unexpectedStationSearch,
}

/// Coordinates location, saved-vehicle loading and the Domain emergency search.
class EmergencyChargingViewModel extends ChangeNotifier {
  EmergencyChargingViewModel(
    this._getCurrentLocation,
    this._loadVehicleProfile,
    this._searchEmergencyChargingStations,
  );

  final GetCurrentLocationUseCase _getCurrentLocation;
  final LoadVehicleProfileUseCase _loadVehicleProfile;
  final EmergencyChargingSearchUseCase _searchEmergencyChargingStations;

  EmergencyChargingStatus _status = EmergencyChargingStatus.initial;
  EmergencyChargingFailure? _failure;
  GeoCoordinate? _currentLocation;
  VehicleProfile? _vehicleProfile;
  EmergencyChargingSearchResult? _result;
  int _searchGeneration = 0;
  bool _disposed = false;

  EmergencyChargingStatus get status => _status;
  EmergencyChargingFailure? get failure => _failure;
  GeoCoordinate? get currentLocation => _currentLocation;
  VehicleProfile? get vehicleProfile => _vehicleProfile;
  EmergencyChargingSearchResult? get result => _result;
  List<EmergencyChargingCandidate> get recommendations =>
      _result?.recommendations ?? const [];
  List<EmergencyChargingCandidate> get candidatesWithWarnings {
    final result = _result;
    if (result == null) return const [];
    return List<EmergencyChargingCandidate>.unmodifiable([
      ...result.recommendations.where(
        (candidate) => candidate.requiresCustomerAccess,
      ),
      ...result.nonRecommendedCandidates,
    ]);
  }

  bool get isBusy => switch (_status) {
    EmergencyChargingStatus.loadingLocation ||
    EmergencyChargingStatus.loadingVehicleProfile ||
    EmergencyChargingStatus.searchingStations => true,
    _ => false,
  };

  /// Starts a search and makes any earlier search result obsolete.
  ///
  /// The underlying futures are not cancelled; their results are ignored when
  /// a newer search starts or this view model is disposed. The Domain use case
  /// owns radius validation and search policies.
  Future<void> searchNearbyStations({required double radiusMeters}) async {
    if (_disposed) return;
    final generation = ++_searchGeneration;

    _failure = null;
    _currentLocation = null;
    _vehicleProfile = null;
    _result = null;
    _status = EmergencyChargingStatus.loadingLocation;
    notifyListeners();
    if (!_isCurrentSearch(generation)) return;

    try {
      final location = await _getCurrentLocation();
      if (!_isCurrentSearch(generation)) return;
      _currentLocation = location;
    } on DeviceLocationException catch (error) {
      _setLocationFailure(error.failure, generation);
      return;
    } catch (_) {
      _setFailure(
        EmergencyChargingStatus.locationError,
        EmergencyChargingFailure.unexpectedLocation,
        generation,
      );
      return;
    }

    _status = EmergencyChargingStatus.loadingVehicleProfile;
    notifyListeners();
    if (!_isCurrentSearch(generation)) return;
    try {
      final profile = await _loadVehicleProfile();
      if (!_isCurrentSearch(generation)) return;
      _vehicleProfile = profile;
    } catch (_) {
      _setFailure(
        EmergencyChargingStatus.profileError,
        EmergencyChargingFailure.unexpectedProfileLoad,
        generation,
      );
      return;
    }
    if (_vehicleProfile == null) {
      _status = EmergencyChargingStatus.profileMissing;
      notifyListeners();
      return;
    }

    _status = EmergencyChargingStatus.searchingStations;
    notifyListeners();
    if (!_isCurrentSearch(generation)) return;
    try {
      final result = await _searchEmergencyChargingStations(
        currentLocation: _currentLocation!,
        radiusMeters: radiusMeters,
        vehicle: _vehicleProfile!,
      );
      if (!_isCurrentSearch(generation)) return;
      _result = result;
      if (result.recommendations.isNotEmpty) {
        _status = EmergencyChargingStatus.success;
      } else if (result.nonRecommendedCandidates.isNotEmpty) {
        _status = EmergencyChargingStatus.noReliableRecommendations;
      } else {
        _status = EmergencyChargingStatus.empty;
      }
      notifyListeners();
    } on ChargingStationRepositoryException catch (error) {
      final failure = switch (error.failure) {
        ChargingStationRepositoryFailure.invalidCriteria =>
          EmergencyChargingFailure.invalidSearchCriteria,
        ChargingStationRepositoryFailure.unavailable =>
          EmergencyChargingFailure.stationRepositoryUnavailable,
        ChargingStationRepositoryFailure.timeout =>
          EmergencyChargingFailure.stationRepositoryTimeout,
        ChargingStationRepositoryFailure.invalidResponse =>
          EmergencyChargingFailure.invalidStationResponse,
        ChargingStationRepositoryFailure.unexpected =>
          EmergencyChargingFailure.unexpectedStationSearch,
      };
      _setFailure(EmergencyChargingStatus.stationsError, failure, generation);
    } on ArgumentError {
      _setFailure(
        EmergencyChargingStatus.stationsError,
        EmergencyChargingFailure.invalidSearchCriteria,
        generation,
      );
    } catch (_) {
      _setFailure(
        EmergencyChargingStatus.stationsError,
        EmergencyChargingFailure.unexpectedStationSearch,
        generation,
      );
    }
  }

  bool _isCurrentSearch(int generation) =>
      !_disposed && generation == _searchGeneration;

  void _setLocationFailure(DeviceLocationFailure failure, int generation) {
    switch (failure) {
      case DeviceLocationFailure.permissionDenied:
        _setFailure(
          EmergencyChargingStatus.permissionDenied,
          EmergencyChargingFailure.permissionDenied,
          generation,
        );
      case DeviceLocationFailure.serviceUnavailable:
        _setFailure(
          EmergencyChargingStatus.locationUnavailable,
          EmergencyChargingFailure.locationUnavailable,
          generation,
        );
      case DeviceLocationFailure.timeout:
        _setFailure(
          EmergencyChargingStatus.locationUnavailable,
          EmergencyChargingFailure.locationTimeout,
          generation,
        );
      case DeviceLocationFailure.invalidCoordinates:
        _setFailure(
          EmergencyChargingStatus.locationError,
          EmergencyChargingFailure.invalidCoordinates,
          generation,
        );
      case DeviceLocationFailure.unexpected:
        _setFailure(
          EmergencyChargingStatus.locationError,
          EmergencyChargingFailure.unexpectedLocation,
          generation,
        );
    }
  }

  void _setFailure(
    EmergencyChargingStatus status,
    EmergencyChargingFailure failure,
    int generation,
  ) {
    if (!_isCurrentSearch(generation)) return;
    _status = status;
    _failure = failure;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ++_searchGeneration;
    super.dispose();
  }
}
