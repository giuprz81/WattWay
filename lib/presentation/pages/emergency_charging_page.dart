// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/emergency_charging_candidate.dart';
import '../../domain/entities/emergency_charging_search_result.dart';
import '../theme/app_theme.dart';
import '../viewmodels/emergency_charging_view_model.dart';
import '../widgets/emergency_charging_map_widget.dart';
import '../widgets/emergency_charging_station_card.dart';
import '../widgets/map_tile_source_config.dart';

enum _EmergencyResultsView { map, list }

class EmergencyChargingPage extends StatefulWidget {
  const EmergencyChargingPage({
    super.key,
    required this.viewModelFactory,
    required this.vehiclePageBuilder,
    this.mapTileSource,
  });

  final EmergencyChargingViewModel Function() viewModelFactory;
  final Widget Function() vehiclePageBuilder;
  final MapTileSourceConfig? mapTileSource;

  @override
  State<EmergencyChargingPage> createState() => _EmergencyChargingPageState();
}

class _EmergencyChargingPageState extends State<EmergencyChargingPage> {
  late final EmergencyChargingViewModel _viewModel;
  int _radiusKm = 10;
  int? _resultRadiusKm;
  _EmergencyResultsView _resultsView = _EmergencyResultsView.map;
  EmergencyChargingCandidate? _selectedCandidate;

  static const _radiusOptionsKm = [5, 10, 15, 25, 50];

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModelFactory()..addListener(_handleViewModelChange);
  }

  @override
  void dispose() {
    _viewModel
      ..removeListener(_handleViewModelChange)
      ..dispose();
    super.dispose();
  }

  void _handleViewModelChange() {
    if (mounted) setState(() {});
  }

  Future<void> _search() async {
    final radiusKm = _radiusKm;
    setState(() {
      _selectedCandidate = null;
      _resultRadiusKm = null;
      _resultsView = _EmergencyResultsView.map;
    });
    await _viewModel.searchNearbyStations(radiusMeters: radiusKm * 1000);
    if (!mounted) return;
    setState(() {
      _resultRadiusKm = _viewModel.result == null ? null : radiusKm;
    });
  }

  Future<void> _configureVehicle() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => widget.vehiclePageBuilder()),
    );
    if (mounted) await _search();
  }

  Future<void> _handlePrimaryAction() async {
    if (_viewModel.status == EmergencyChargingStatus.profileMissing) {
      await _configureVehicle();
    } else {
      await _search();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _viewModel.result;
    final isBusy = _viewModel.isBusy;

    return Scaffold(
      appBar: AppBar(title: const Text('Cargadores cercanos')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PageIntroduction(),
                  const SizedBox(height: 20),
                  _searchControls(context, isBusy),
                  const SizedBox(height: 16),
                  _statusPanel(context),
                  if (result != null &&
                      (result.recommendations.isNotEmpty ||
                          result.nonRecommendedCandidates.isNotEmpty)) ...[
                    const SizedBox(height: 20),
                    _resultsViewSelector(context, result),
                  ],
                  if (result != null &&
                      _resultsView == _EmergencyResultsView.list &&
                      _viewModel.recommendations.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _resultRadiusLabel(context),
                    const SizedBox(height: 8),
                    _sectionHeading(
                      context,
                      'Recomendaciones confiables',
                      '${_viewModel.recommendations.length}',
                    ),
                    const SizedBox(height: 10),
                    for (final candidate in _viewModel.recommendations) ...[
                      EmergencyChargingStationCard(candidate: candidate),
                      const SizedBox(height: 10),
                    ],
                  ],
                  if (_resultsView == _EmergencyResultsView.list &&
                      (result?.nonRecommendedCandidates.isNotEmpty ??
                          false)) ...[
                    const SizedBox(height: 20),
                    if (_viewModel.recommendations.isEmpty) ...[
                      _resultRadiusLabel(context),
                      const SizedBox(height: 8),
                    ],
                    _sectionHeading(
                      context,
                      'Establecimientos con advertencias',
                      '${result!.nonRecommendedCandidates.length}',
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Estos registros no cumplen todos los criterios para ser una recomendación confiable.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final candidate
                        in result.nonRecommendedCandidates) ...[
                      EmergencyChargingStationCard(candidate: candidate),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultsViewSelector(
    BuildContext context,
    EmergencyChargingSearchResult result,
  ) {
    final currentLocation = _viewModel.currentLocation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<_EmergencyResultsView>(
          segments: const [
            ButtonSegment(
              value: _EmergencyResultsView.map,
              icon: Icon(Icons.map_outlined),
              label: Text('Mapa'),
            ),
            ButtonSegment(
              value: _EmergencyResultsView.list,
              icon: Icon(Icons.view_list_rounded),
              label: Text('Lista'),
            ),
          ],
          selected: {_resultsView},
          onSelectionChanged: (selection) {
            setState(() {
              _resultsView = selection.first;
              _selectedCandidate = null;
            });
          },
        ),
        if (_resultsView == _EmergencyResultsView.map &&
            currentLocation != null) ...[
          const SizedBox(height: 12),
          _resultRadiusLabel(context),
          const SizedBox(height: 8),
          EmergencyChargingMapWidget(
            currentLocation: currentLocation,
            recommendations: _viewModel.recommendations,
            warningCandidates: result.nonRecommendedCandidates,
            selectedStationId: _selectedCandidate?.station.id,
            onStationSelected: (candidate) => setState(() {
              _selectedCandidate = candidate;
            }),
            tileSource: widget.mapTileSource,
          ),
          if (_selectedCandidate case final candidate?) ...[
            const SizedBox(height: 12),
            EmergencyChargingStationCard(candidate: candidate),
          ],
        ] else if (_resultsView == _EmergencyResultsView.map) ...[
          const SizedBox(height: 12),
          const Text('No se pudo obtener la ubicación de esta búsqueda.'),
        ],
      ],
    );
  }

  Widget _searchControls(BuildContext context, bool isBusy) {
    final isMissingProfile =
        _viewModel.status == EmergencyChargingStatus.profileMissing;
    final actionLabel = isBusy
        ? 'Buscando…'
        : isMissingProfile
        ? 'Configurar vehículo'
        : switch (_viewModel.status) {
            EmergencyChargingStatus.initial => 'Buscar cerca de mí',
            EmergencyChargingStatus.empty => 'Buscar de nuevo',
            EmergencyChargingStatus.success => 'Actualizar búsqueda',
            EmergencyChargingStatus.noReliableRecommendations =>
              'Buscar de nuevo',
            _ => 'Intentar de nuevo',
          };

    return Card(
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Radio de búsqueda',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: ValueKey(_radiusKm),
              initialValue: _radiusKm,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.radar_rounded),
              ),
              items: [
                for (final radius in _radiusOptionsKm)
                  DropdownMenuItem(value: radius, child: Text('$radius km')),
              ],
              onChanged: isBusy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _radiusKm = value);
                    },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isBusy ? null : _handlePrimaryAction,
              icon: isBusy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      isMissingProfile
                          ? Icons.electric_car_outlined
                          : Icons.my_location_rounded,
                    ),
              label: Text(actionLabel),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPanel(BuildContext context) {
    final status = _viewModel.status;
    final colors = Theme.of(context).colorScheme;
    final (icon, title, message, tone) = switch (status) {
      EmergencyChargingStatus.initial => (
        Icons.near_me_outlined,
        'Encuentra carga cerca de ti',
        'WattWay usará tu ubicación y el perfil guardado de tu vehículo para buscar establecimientos cercanos.',
        colors.primary,
      ),
      EmergencyChargingStatus.loadingLocation => (
        Icons.my_location_rounded,
        'Obteniendo ubicación',
        'Permite el acceso a la ubicación para continuar.',
        colors.primary,
      ),
      EmergencyChargingStatus.loadingVehicleProfile => (
        Icons.electric_car_outlined,
        'Cargando perfil del vehículo',
        'Se utilizará el perfil guardado para evaluar conectores compatibles.',
        colors.primary,
      ),
      EmergencyChargingStatus.searchingStations => (
        Icons.ev_station_rounded,
        'Consultando electrolineras',
        'Estamos revisando los establecimientos del catálogo dentro del radio seleccionado.',
        colors.primary,
      ),
      EmergencyChargingStatus.success => (
        Icons.check_circle_outline_rounded,
        'Búsqueda completada',
        'La distancia indicada es en línea recta. La disponibilidad operativa no está confirmada.',
        AppTheme.green,
      ),
      EmergencyChargingStatus.noReliableRecommendations => (
        Icons.warning_amber_rounded,
        'No hay recomendaciones confiables',
        'Se encontraron establecimientos que requieren atención. Revisa sus advertencias antes de considerarlos.',
        colors.tertiary,
      ),
      EmergencyChargingStatus.empty => (
        Icons.search_off_rounded,
        'No se encontraron establecimientos',
        'Prueba ampliando el radio de búsqueda y vuelve a consultar.',
        colors.onSurfaceVariant,
      ),
      EmergencyChargingStatus.permissionDenied => (
        Icons.location_disabled_outlined,
        'Permiso de ubicación denegado',
        'Habilita la ubicación para WattWay en los permisos del sitio de Chrome o en la configuración de privacidad y ubicación de Windows.',
        colors.error,
      ),
      EmergencyChargingStatus.locationUnavailable => (
        Icons.location_off_outlined,
        'Ubicación no disponible',
        _locationUnavailableMessage(),
        colors.error,
      ),
      EmergencyChargingStatus.locationError => (
        Icons.location_searching_rounded,
        'No se pudo obtener la ubicación',
        _locationErrorMessage(),
        colors.error,
      ),
      EmergencyChargingStatus.profileMissing => (
        Icons.electric_car_outlined,
        'Configura tu vehículo',
        'Guarda un perfil de vehículo con sus conectores antes de buscar opciones compatibles.',
        colors.tertiary,
      ),
      EmergencyChargingStatus.profileError => (
        Icons.error_outline_rounded,
        'No se pudo cargar el perfil',
        'Vuelve a intentarlo. La búsqueda no se ejecutó.',
        colors.error,
      ),
      EmergencyChargingStatus.stationsError => (
        Icons.error_outline_rounded,
        'No se pudo consultar el catálogo',
        _stationErrorMessage(),
        colors.error,
      ),
    };
    final busy = _viewModel.isBusy;

    return Card(
      color: tone.withValues(alpha: 0.06),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: tone.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (busy)
              SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: tone),
              )
            else
              Icon(icon, color: tone, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(message, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _locationErrorMessage() => switch (_viewModel.failure) {
    EmergencyChargingFailure.locationTimeout =>
      'La solicitud tardó demasiado. Vuelve a intentarlo.',
    EmergencyChargingFailure.invalidCoordinates =>
      'La ubicación recibida no es válida. Inténtalo de nuevo.',
    _ => 'Ocurrió un problema al determinar tu ubicación. Inténtalo de nuevo.',
  };

  String _locationUnavailableMessage() => switch (_viewModel.failure) {
    EmergencyChargingFailure.locationTimeout =>
      'La ubicación tardó demasiado en obtenerse. Vuelve a intentarlo.',
    _ => 'Revisa que el servicio de ubicación del dispositivo esté activado. En Chrome, comprueba también el permiso para este sitio.',
  };

  String _stationErrorMessage() => switch (_viewModel.failure) {
    EmergencyChargingFailure.invalidSearchCriteria =>
      'Revisa el radio seleccionado e inténtalo de nuevo.',
    EmergencyChargingFailure.stationRepositoryUnavailable =>
      'El catálogo no está disponible temporalmente. Inténtalo más tarde.',
    EmergencyChargingFailure.stationRepositoryTimeout =>
      'La consulta tardó demasiado. Vuelve a intentarlo.',
    EmergencyChargingFailure.invalidStationResponse =>
      'No se pudo procesar la información del catálogo.',
    _ => 'Ocurrió un problema al consultar electrolineras. Inténtalo de nuevo.',
  };

  Widget _sectionHeading(BuildContext context, String title, String count) =>
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Text(count, style: Theme.of(context).textTheme.labelLarge),
        ],
      );

  Widget _resultRadiusLabel(BuildContext context) => Text(
    'Resultados para radio de ${_resultRadiusKm ?? _radiusKm} km',
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}

class _PageIntroduction extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CARGA DE EMERGENCIA',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppTheme.green,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Busca una opción para continuar',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: const Color(0xFF18382A),
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Compara establecimientos cercanos con la información de conectores disponible para tu vehículo.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: const Color(0xFF5E6E65), height: 1.45),
        ),
      ],
    );
  }
}
