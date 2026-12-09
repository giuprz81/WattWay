import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'vehicle_profile_form_page.dart';
import '../widgets/connector_type_label.dart';
import '../../domain/entities/vehicle_profile.dart';
import '../../domain/entities/connector_type.dart';
import '../../domain/usecases/load_vehicle_profile_use_case.dart';
import '../../domain/usecases/save_vehicle_profile_use_case.dart';

class VehiclePage extends StatefulWidget {
  const VehiclePage({
    super.key,
    required this.loadVehicleProfile,
    required this.saveVehicleProfile,
  });

  final LoadVehicleProfileUseCase loadVehicleProfile;
  final SaveVehicleProfileUseCase saveVehicleProfile;

  @override
  State<VehiclePage> createState() => _VehiclePageState();
}

class _VehiclePageState extends State<VehiclePage> {
  VehicleProfile? _profile;
  Object? _loadError;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final profile = await widget.loadVehicleProfile();
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  Future<void> _openForm() async {
    final profile = await Navigator.of(context).push<VehicleProfile>(
      MaterialPageRoute<VehicleProfile>(
        builder: (_) => VehicleProfileFormPage(initialProfile: _profile),
      ),
    );
    if (profile == null || !mounted) {
      return;
    }

    try {
      await widget.saveVehicleProfile(profile);
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = profile;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el perfil.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi vehículo')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _buildContent(context),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return _LoadError(onRetry: _loadProfile);
    }
    final profile = _profile;
    if (profile == null) {
      return _EmptyVehicleProfile(onAdd: _openForm);
    }
    return _VehicleSummary(profile: profile, onEdit: _openForm);
  }
}

class _EmptyVehicleProfile extends StatelessWidget {
  const _EmptyVehicleProfile({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.electric_car_outlined,
                color: AppTheme.darkGreen,
                size: 42,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Aún no registras un vehículo',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppTheme.darkGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Agrega los datos de tu vehículo eléctrico para tenerlos disponibles en WattWay.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant, height: 1.45),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Registrar vehículo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _VehicleSummary extends StatelessWidget {
  const _VehicleSummary({required this.profile, required this.onEdit});

  final VehicleProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Card(
          color: Colors.white,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.electric_car_rounded,
                        color: AppTheme.darkGreen,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${profile.brand} ${profile.model}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (profile.year != null)
                            Text(
                              profile.year.toString(),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 32),
                _ProfileValue(
                  label: 'Capacidad útil de batería',
                  value: '${_formatNumber(profile.batteryCapacityKwh)} kWh',
                ),
                _ProfileValue(
                  label: 'Consumo promedio',
                  value:
                      '${_formatNumber(profile.averageConsumptionKwhPer100Km)} kWh/100 km',
                ),
                if (profile.maxAcChargingPowerKw != null)
                  _ProfileValue(
                    label: 'Potencia máxima AC',
                    value: '${_formatNumber(profile.maxAcChargingPowerKw!)} kW',
                  ),
                if (profile.maxDcChargingPowerKw != null)
                  _ProfileValue(
                    label: 'Potencia máxima DC',
                    value: '${_formatNumber(profile.maxDcChargingPowerKw!)} kW',
                  ),
                const SizedBox(height: 18),
                Text(
                  'Conectores compatibles',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: profile.connectors.map((connector) {
                    final label = connector == ConnectorType.other
                        ? 'Otro: ${profile.otherConnectorName}'
                        : connector.label;
                    return Chip(label: Text(label));
                  }).toList(),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar vehículo'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatNumber(double value) => value.toString().replaceAll('.', ',');
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            const Text('No se pudo cargar el perfil del vehículo.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Intentar de nuevo'),
            ),
          ],
        ),
      ),
    );
  }
}
