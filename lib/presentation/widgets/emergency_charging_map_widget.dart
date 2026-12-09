// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/entities/emergency_charging_candidate.dart';
import '../../domain/entities/geo_coordinate.dart';
import '../theme/app_theme.dart';
import 'map_tile_source_config.dart';

/// Renders only the data supplied by the completed emergency search.
///
/// It never reads location or queries the station repository. Selection is
/// owned by the parent Presentation page and does not mutate Domain results.
class EmergencyChargingMapWidget extends StatefulWidget {
  const EmergencyChargingMapWidget({
    super.key,
    required this.currentLocation,
    required this.recommendations,
    required this.warningCandidates,
    required this.selectedStationId,
    required this.onStationSelected,
    this.tileSource,
  });

  final GeoCoordinate currentLocation;
  final List<EmergencyChargingCandidate> recommendations;
  final List<EmergencyChargingCandidate> warningCandidates;
  final String? selectedStationId;
  final ValueChanged<EmergencyChargingCandidate> onStationSelected;
  final MapTileSourceConfig? tileSource;

  @override
  State<EmergencyChargingMapWidget> createState() =>
      _EmergencyChargingMapWidgetState();
}

class _EmergencyChargingMapWidgetState
    extends State<EmergencyChargingMapWidget> {
  static const _mapHeight = 380.0;
  static const _initialZoom = 12.5;
  static const _fitMaximumZoom = 14.0;

  final MapController _mapController = MapController();
  bool _mapReady = false;

  List<EmergencyChargingCandidate> get _allCandidates {
    final byId = <String, EmergencyChargingCandidate>{};
    for (final candidate in [
      ...widget.recommendations,
      ...widget.warningCandidates,
    ]) {
      byId.putIfAbsent(candidate.station.id, () => candidate);
    }
    return byId.values.toList(growable: false);
  }

  List<EmergencyChargingCandidate> get _mappedCandidates => _allCandidates
      .where((candidate) => _isValidCoordinate(candidate.station.coordinates))
      .toList(growable: false);

  int get _candidatesWithoutCoordinates =>
      _allCandidates.length - _mappedCandidates.length;

  @override
  void didUpdateWidget(covariant EmergencyChargingMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocation != widget.currentLocation ||
        _locationSignature(oldWidget) != _locationSignature(widget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitToSearchCoordinates();
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final currentPoint = _toLatLng(widget.currentLocation);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: _mapHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: currentPoint,
                    initialZoom: _initialZoom,
                    minZoom: 3,
                    maxZoom: 18,
                    backgroundColor: colors.surfaceContainerHighest,
                    onMapReady: _handleMapReady,
                  ),
                  children: [
                    if (widget.tileSource case final tileSource?)
                      TileLayer(
                        urlTemplate: tileSource.urlTemplate,
                        userAgentPackageName: tileSource.userAgentPackageName,
                      ),
                    MarkerLayer(
                      markers: [
                        _userLocationMarker(currentPoint),
                        for (final candidate in _mappedCandidates)
                          _stationMarker(candidate, colors),
                      ],
                    ),
                  ],
                ),
                if (widget.tileSource == null)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 70,
                    child: IgnorePointer(
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            'El proveedor de mapas no está configurado.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.white,
                    elevation: 2,
                    shape: const CircleBorder(),
                    child: IconButton(
                      key: const ValueKey('emergency-map-recenter'),
                      tooltip: 'Centrar en mi ubicación',
                      onPressed: () =>
                          _mapController.move(currentPoint, _initialZoom),
                      icon: const Icon(Icons.my_location_rounded),
                      color: AppTheme.darkGreen,
                    ),
                  ),
                ),
                if (widget.tileSource case final tileSource?)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Semantics(
                      label:
                          'Atribución del mapa: ${tileSource.attributionText}',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          child: Text(
                            tileSource.attributionText,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _LegendItem(color: AppTheme.green, label: 'Recomendación'),
            _LegendItem(color: colors.tertiary, label: 'Requiere atención'),
            const _LegendItem(color: Color(0xFF2878B8), label: 'Tu ubicación'),
          ],
        ),
        if (_candidatesWithoutCoordinates > 0) ...[
          const SizedBox(height: 8),
          Text(
            '$_candidatesWithoutCoordinates ${_candidatesWithoutCoordinates == 1 ? 'establecimiento no tiene coordenadas registradas y no aparece en el mapa.' : 'establecimientos no tienen coordenadas registradas y no aparecen en el mapa.'}',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Marker _userLocationMarker(LatLng point) => Marker(
    key: const ValueKey('emergency-search-location'),
    point: point,
    width: 42,
    height: 42,
    child: Tooltip(
      message: 'Tu ubicación de búsqueda',
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2878B8),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: const Icon(
          Icons.my_location_rounded,
          color: Colors.white,
          size: 21,
        ),
      ),
    ),
  );

  Marker _stationMarker(
    EmergencyChargingCandidate candidate,
    ColorScheme colors,
  ) {
    final id = candidate.station.id;
    final selected = widget.selectedStationId == id;
    final needsAttention =
        !candidate.isReliableRecommendation || candidate.requiresCustomerAccess;
    final color = needsAttention ? colors.tertiary : AppTheme.green;
    final name = candidate.station.name ?? 'Establecimiento';

    return Marker(
      key: ValueKey('charging-station-$id'),
      point: _toLatLng(candidate.station.coordinates!),
      width: selected ? 54 : 46,
      height: selected ? 60 : 52,
      alignment: Alignment.topCenter,
      child: Tooltip(
        message: name,
        child: Material(
          color: color,
          elevation: selected ? 7 : 3,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => widget.onStationSelected(candidate),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(
                Icons.ev_station_rounded,
                color: Colors.white,
                size: selected ? 27 : 24,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleMapReady() {
    _mapReady = true;
    _fitToSearchCoordinates();
  }

  void _fitToSearchCoordinates() {
    if (!_mapReady) return;
    final current = _toLatLng(widget.currentLocation);
    final candidates = _mappedCandidates
        .map((candidate) => _toLatLng(candidate.station.coordinates!))
        .toList(growable: false);
    if (candidates.isEmpty || candidates.every((point) => point == current)) {
      _mapController.move(current, _initialZoom);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: [current, ...candidates],
        padding: const EdgeInsets.all(54),
        maxZoom: _fitMaximumZoom,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

LatLng _toLatLng(GeoCoordinate coordinate) =>
    LatLng(coordinate.latitude, coordinate.longitude);

bool _isValidCoordinate(GeoCoordinate? coordinate) =>
    coordinate != null &&
    coordinate.latitude.isFinite &&
    coordinate.longitude.isFinite &&
    coordinate.latitude >= -90 &&
    coordinate.latitude <= 90 &&
    coordinate.longitude >= -180 &&
    coordinate.longitude <= 180;

String _locationSignature(EmergencyChargingMapWidget widget) => [
  for (final candidate in [
    ...widget.recommendations,
    ...widget.warningCandidates,
  ])
    '${candidate.station.id}:${candidate.station.coordinates?.latitude},${candidate.station.coordinates?.longitude}',
].join('|');
