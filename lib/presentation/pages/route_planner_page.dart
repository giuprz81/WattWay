import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../../domain/entities/route_request.dart';
import '../../domain/entities/vehicle_profile.dart';
import '../../domain/repositories/route_repository.dart';
import '../../domain/services/route_comparison.dart';
import '../../domain/services/route_energy_estimator.dart';
import '../viewmodels/route_planner_view_model.dart';

class RoutePlannerPage extends StatefulWidget {
  const RoutePlannerPage({
    super.key,
    required this.viewModelFactory,
    required this.vehiclePageBuilder,
  });

  final RoutePlannerViewModel Function() viewModelFactory;
  final Widget Function() vehiclePageBuilder;

  @override
  State<RoutePlannerPage> createState() => _RoutePlannerPageState();
}

class _RoutePlannerPageState extends State<RoutePlannerPage> {
  final _formKey = GlobalKey<FormState>();
  final _originController = TextEditingController();
  final _destinationController = TextEditingController();
  late final RoutePlannerViewModel _viewModel;
  int _initialBatteryPercent = 80;
  int _minimumArrivalBatteryPercent = 15;

  bool get _profileLoading => _viewModel.isLoadingProfile;
  bool get _profileLoadFailed =>
      _viewModel.status == RoutePlannerStatus.profileError;
  bool get _findingRoutes => _viewModel.isLoadingRoutes;
  VehicleProfile? get _vehicleProfile => _viewModel.vehicleProfile;
  RouteComparison? get _comparison => _viewModel.comparison;
  RouteRequest? get _displayedRequest => _viewModel.displayedRequest;

  String? get _message {
    if (_viewModel.notice == RoutePlannerNotice.requestEdited) {
      return 'La consulta se descartó porque cambiaste sus datos. Vuelve a buscar rutas.';
    }
    if (_viewModel.status == RoutePlannerStatus.empty) {
      return 'El servicio no devolvió rutas para este trayecto.';
    }
    switch (_viewModel.failure) {
      case RoutePlannerFailure.missingVehicleProfile:
        return 'Registra un vehículo antes de calcular una ruta.';
      case RoutePlannerFailure.routeNotConfigured:
        return 'El servicio de rutas no está configurado. Falta indicar la URL del backend WattWay.';
      case RoutePlannerFailure.invalidRequest:
        return 'Revisa el origen, el destino y los porcentajes de batería.';
      case RoutePlannerFailure.locationNotFound:
        return '$_failureEndpointLabel no se encontró. Revisa la consulta e inténtalo de nuevo.';
      case RoutePlannerFailure.locationAmbiguous:
        return '$_failureEndpointLabel es ambiguo. Añade ciudad o provincia para precisarlo.';
      case RoutePlannerFailure.locationNotDrivable:
        return '$_failureEndpointLabel no se puede utilizar como punto de una ruta en vehículo.';
      case RoutePlannerFailure.rateLimited:
        return 'Se alcanzó el límite de consultas. Espera un momento e inténtalo de nuevo.';
      case RoutePlannerFailure.routeTimeout:
        return 'La consulta de rutas tardó demasiado. Inténtalo de nuevo.';
      case RoutePlannerFailure.invalidRouteResponse:
        return 'El servicio de rutas devolvió una respuesta inválida. Inténtalo más tarde.';
      case RoutePlannerFailure.routeUnavailable:
        return 'El servicio de rutas no está disponible temporalmente. Inténtalo de nuevo.';
      case RoutePlannerFailure.energyCalculation:
        return 'No se pudo calcular la estimación energética de la ruta.';
      case RoutePlannerFailure.profileLoad:
        return 'No se pudo cargar el perfil guardado.';
      case RoutePlannerFailure.routeService:
        return 'No fue posible consultar rutas. Inténtalo de nuevo.';
      case null:
        return null;
    }
  }

  String get _failureEndpointLabel => switch (_viewModel.failureEndpoint) {
    RouteRequestEndpoint.origin => 'El origen',
    RouteRequestEndpoint.destination => 'El destino',
    null => 'La ubicación',
  };

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModelFactory();
    _viewModel.addListener(_handleViewModelChange);
    _loadVehicleProfile();
  }

  void _handleViewModelChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _viewModel
      ..removeListener(_handleViewModelChange)
      ..dispose();
    super.dispose();
  }

  Future<void> _loadVehicleProfile() => _viewModel.loadProfile();

  Future<void> _openVehicleProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => widget.vehiclePageBuilder()),
    );
    if (mounted) await _loadVehicleProfile();
  }

  Future<void> _findRoutes() async {
    if (!_formKey.currentState!.validate()) return;
    final request = RouteRequest(
      origin: RouteLocation(_originController.text.trim()),
      destination: RouteLocation(_destinationController.text.trim()),
      initialBatteryPercent: _initialBatteryPercent,
      minimumArrivalBatteryPercent: _minimumArrivalBatteryPercent,
    );
    await _viewModel.findRoutes(request);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Planificar ruta')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text(
                  'Prepara tu viaje',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF18382A),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Usaremos los datos de tu vehículo para estimar la batería al llegar.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                _buildVehicleCard(context),
                const SizedBox(height: 14),
                _buildRouteForm(context),
                if (_findingRoutes) ...[
                  const SizedBox(height: 18),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  const Text('Consultando opciones de ruta…'),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 14),
                  _MessageCard(message: _message!),
                ],
                if (_viewModel.status == RoutePlannerStatus.success &&
                    _comparison != null &&
                    _displayedRequest != null) ...[
                  const SizedBox(height: 24),
                  _buildRouteResults(context, _comparison!, _displayedRequest!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleCard(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget content;
    if (_profileLoading) {
      content = const Row(
        children: [
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Expanded(child: Text('Cargando el perfil del vehículo…')),
        ],
      );
    } else if (_profileLoadFailed) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('No se pudo cargar el perfil guardado.'),
          TextButton.icon(
            onPressed: _loadVehicleProfile,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Volver a intentar'),
          ),
        ],
      );
    } else if (_vehicleProfile case final profile?) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.electric_car_rounded, color: AppTheme.green),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${profile.brand} ${profile.model}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatNumber(profile.batteryCapacityKwh)} kWh útiles · '
                  '${_formatNumber(profile.averageConsumptionKwhPer100Km)} '
                  'kWh/100 km',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Aún no hay un vehículo guardado. Registra el perfil para estimar '
            'el consumo y la batería al llegar.',
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _openVehicleProfile,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Registrar vehículo'),
          ),
        ],
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tu vehículo',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.darkGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            content,
          ],
        ),
      ),
    );
  }

  Widget _buildRouteForm(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trayecto',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.darkGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('route-origin'),
                controller: _originController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Origen',
                  hintText: 'Ciudad, dirección o lugar',
                  prefixIcon: Icon(Icons.trip_origin_rounded),
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresa un origen.'
                    : null,
                onChanged: (_) => _onRequestInputsChanged(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('route-destination'),
                controller: _destinationController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Destino',
                  hintText: 'Ciudad, dirección o lugar',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresa un destino.'
                    : null,
                onChanged: (_) => _onRequestInputsChanged(),
              ),
              const SizedBox(height: 18),
              _buildPercentageSlider(
                context,
                keyName: 'route-initial-battery',
                title: 'Batería al iniciar',
                value: _initialBatteryPercent,
                onChanged: (value) {
                  _onRequestInputsChanged(() {
                    _initialBatteryPercent = value.round();
                  });
                },
              ),
              const SizedBox(height: 8),
              _buildPercentageSlider(
                context,
                keyName: 'route-arrival-reserve',
                title: 'Reserva mínima al llegar',
                value: _minimumArrivalBatteryPercent,
                onChanged: (value) {
                  _onRequestInputsChanged(() {
                    _minimumArrivalBatteryPercent = value.round();
                  });
                },
              ),
              const SizedBox(height: 14),
              Text(
                'La reserva se usa para evaluar si la llegada cumple el margen '
                'que elegiste.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('route-search'),
                  onPressed:
                      _profileLoading ||
                          _vehicleProfile == null ||
                          _findingRoutes
                      ? null
                      : _findRoutes,
                  icon: const Icon(Icons.alt_route_rounded),
                  label: const Text('Buscar rutas'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPercentageSlider(
    BuildContext context, {
    required String keyName,
    required String title,
    required int value,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final label = Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            );
            final percentage = Text(
              '$value %',
              style: const TextStyle(
                color: AppTheme.darkGreen,
                fontWeight: FontWeight.w800,
              ),
            );
            final headerKey = ValueKey('$keyName-header');

            if (constraints.maxWidth < 240) {
              return Wrap(
                key: headerKey,
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 4,
                children: [label, percentage],
              );
            }

            return Row(
              key: headerKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: label),
                const SizedBox(width: 16),
                percentage,
              ],
            );
          },
        ),
        Slider(
          key: ValueKey(keyName),
          value: value.toDouble(),
          min: 0,
          max: 100,
          divisions: 100,
          label: '$value %',
          activeColor: AppTheme.green,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildRouteResults(
    BuildContext context,
    RouteComparison comparison,
    RouteRequest request,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Opciones recibidas',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppTheme.darkGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${request.origin.query} → ${request.destination.query} · '
          'Batería inicial ${request.initialBatteryPercent} % · '
          'reserva ${request.minimumArrivalBatteryPercent} %',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 6),
        if (comparison.routes.length == 1)
          Text(
            'El servicio devolvió una ruta. No se muestran alternativas que no hayan sido recibidas.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          Text(
            'La comparación equilibrada pondera duración y consumo estimado '
            'por igual, normalizados entre las rutas recibidas.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        const SizedBox(height: 12),
        for (var index = 0; index < comparison.routes.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _RouteOptionCard(
              evaluation: comparison.routes[index],
              badges: comparison.badgesFor(index),
              reservePercent: request.minimumArrivalBatteryPercent,
              index: index,
            ),
          ),
      ],
    );
  }

  void _onRequestInputsChanged([VoidCallback? update]) {
    _viewModel.invalidateRequest();
    setState(() => update?.call());
  }
}

String _badgeLabel(RouteComparisonBadge badge) => switch (badge) {
  RouteComparisonBadge.fastest => 'Más rápida',
  RouteComparisonBadge.fastestTie => 'Empate en duración',
  RouteComparisonBadge.lowestConsumption => 'Menor consumo',
  RouteComparisonBadge.lowestConsumptionTie => 'Empate en consumo',
  RouteComparisonBadge.balanced => 'Equilibrada',
  RouteComparisonBadge.balancedTie => 'Empate equilibrado',
};

class _RouteOptionCard extends StatelessWidget {
  const _RouteOptionCard({
    required this.evaluation,
    required this.badges,
    required this.reservePercent,
    required this.index,
  });

  final RouteEvaluation evaluation;
  final Set<RouteComparisonBadge> badges;
  final int reservePercent;
  final int index;

  @override
  Widget build(BuildContext context) {
    final route = evaluation.route;
    final energy = evaluation.energy;
    final colors = Theme.of(context).colorScheme;
    final duration = route.duration.inHours > 0
        ? '${route.duration.inHours} h ${route.duration.inMinutes.remainder(60)} min'
        : '${route.duration.inMinutes} min';
    return Card(
      key: ValueKey('route-option-$index'),
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Opción ${index + 1}',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (badges.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: badges
                        .map(
                          (badge) => Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(_badgeLabel(badge)),
                            backgroundColor: colors.primaryContainer,
                            side: BorderSide.none,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_formatNumber(route.distanceKm)} km · $duration',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Divider(height: 24),
            _MetricRow(
              label: 'Energía estimada',
              value: '${_formatNumber(energy.energyRequiredKwh)} kWh',
            ),
            _MetricRow(
              label: 'Batería estimada al llegar',
              value: energy.hasEnoughEnergyToReach
                  ? '${_formatNumber(energy.estimatedArrivalBatteryPercent)} %'
                  : 'No alcanzaría el destino',
            ),
            _MetricRow(label: 'Reserva mínima', value: '$reservePercent %'),
            const SizedBox(height: 10),
            _RouteFeasibilityMessage(
              energy: energy,
              reservePercent: reservePercent,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.55,
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RouteFeasibilityMessage extends StatelessWidget {
  const _RouteFeasibilityMessage({
    required this.energy,
    required this.reservePercent,
  });

  final RouteEnergyEstimate energy;
  final int reservePercent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!energy.hasEnoughEnergyToReach) {
      return _FeasibilityBanner(
        color: colors.errorContainer,
        foreground: colors.onErrorContainer,
        icon: Icons.warning_amber_rounded,
        message:
            'Para completar la ruta conservando la reserva mínima de '
            '$reservePercent %, faltarían aproximadamente '
            '${_formatNumber(energy.energyDeficitKwh)} kWh. Esta ruta no es viable.',
      );
    }
    if (!energy.meetsArrivalReserve) {
      return _FeasibilityBanner(
        color: colors.errorContainer,
        foreground: colors.onErrorContainer,
        icon: Icons.warning_amber_rounded,
        message:
            'La batería estimada queda por debajo de la reserva de '
            '$reservePercent %. Esta ruta no cumple el margen elegido.',
      );
    }
    return _FeasibilityBanner(
      color: colors.primaryContainer,
      foreground: colors.onPrimaryContainer,
      icon: Icons.check_circle_outline_rounded,
      message: 'La estimación alcanza la reserva mínima configurada.',
    );
  }
}

class _FeasibilityBanner extends StatelessWidget {
  const _FeasibilityBanner({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.message,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('route-status-message'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: colors.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatNumber(double value) =>
    value.toStringAsFixed(1).replaceFirst('.', ',');
