import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/connector_type_label.dart';
import '../../domain/entities/vehicle_profile.dart';
import '../../domain/entities/connector_type.dart';

class VehicleProfileFormPage extends StatefulWidget {
  const VehicleProfileFormPage({super.key, this.initialProfile});

  final VehicleProfile? initialProfile;

  @override
  State<VehicleProfileFormPage> createState() => _VehicleProfileFormPageState();
}

class _VehicleProfileFormPageState extends State<VehicleProfileFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _batteryCapacityController;
  late final TextEditingController _consumptionController;
  late final TextEditingController _acPowerController;
  late final TextEditingController _dcPowerController;
  late final TextEditingController _otherConnectorController;
  late final Set<ConnectorType> _selectedConnectors;

  String? _connectorError;

  bool get _isEditing => widget.initialProfile != null;
  bool get _hasOtherConnector =>
      _selectedConnectors.contains(ConnectorType.other);

  @override
  void initState() {
    super.initState();
    final profile = widget.initialProfile;
    _brandController = TextEditingController(text: profile?.brand ?? '');
    _modelController = TextEditingController(text: profile?.model ?? '');
    _yearController = TextEditingController(
      text: profile?.year?.toString() ?? '',
    );
    _batteryCapacityController = TextEditingController(
      text: profile?.batteryCapacityKwh.toString() ?? '',
    );
    _consumptionController = TextEditingController(
      text: profile?.averageConsumptionKwhPer100Km.toString() ?? '',
    );
    _acPowerController = TextEditingController(
      text: profile?.maxAcChargingPowerKw?.toString() ?? '',
    );
    _dcPowerController = TextEditingController(
      text: profile?.maxDcChargingPowerKw?.toString() ?? '',
    );
    _otherConnectorController = TextEditingController(
      text: profile?.otherConnectorName ?? '',
    );
    _selectedConnectors = profile?.connectors.toSet() ?? {};
  }

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _batteryCapacityController.dispose();
    _consumptionController.dispose();
    _acPowerController.dispose();
    _dcPowerController.dispose();
    _otherConnectorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar vehículo' : 'Registrar vehículo'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                children: [
                  Text(
                    'Datos del vehículo',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('vehicle-brand'),
                    controller: _brandController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Marca'),
                    validator: _validateRequiredText,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('vehicle-model'),
                    controller: _modelController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Modelo'),
                    validator: _validateRequiredText,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('vehicle-year'),
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Año',
                      hintText: 'Opcional',
                    ),
                    validator: _validateYear,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Batería y consumo',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _numberField(
                    key: const ValueKey('vehicle-battery-capacity'),
                    controller: _batteryCapacityController,
                    label: 'Capacidad útil de batería',
                    unit: 'kWh',
                    requiredField: true,
                  ),
                  const SizedBox(height: 12),
                  _numberField(
                    key: const ValueKey('vehicle-consumption'),
                    controller: _consumptionController,
                    label: 'Consumo promedio',
                    unit: 'kWh/100 km',
                    requiredField: true,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Conectores compatibles',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Selecciona todos los que admite tu vehículo.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: ConnectorType.values.map((connector) {
                      return FilterChip(
                        label: Text(connector.label),
                        selected: _selectedConnectors.contains(connector),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedConnectors.add(connector);
                            } else {
                              _selectedConnectors.remove(connector);
                            }
                            _connectorError = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (_connectorError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _connectorError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (_hasOtherConnector) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const ValueKey('vehicle-other-connector'),
                      controller: _otherConnectorController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del otro conector',
                      ),
                      validator: (value) {
                        if (_hasOtherConnector &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Especifica el nombre del conector.';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Potencia máxima de carga',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _numberField(
                    key: const ValueKey('vehicle-ac-power'),
                    controller: _acPowerController,
                    label: 'Carga AC',
                    unit: 'kW',
                    requiredField: false,
                  ),
                  const SizedBox(height: 12),
                  _numberField(
                    key: const ValueKey('vehicle-dc-power'),
                    controller: _dcPowerController,
                    label: 'Carga DC',
                    unit: 'kW',
                    requiredField: false,
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Guardar perfil'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _numberField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required String unit,
    required bool requiredField,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(labelText: label, suffixText: unit),
      validator: (value) =>
          _validatePositiveNumber(value, requiredField: requiredField),
    );
  }

  String? _validateRequiredText(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Este campo es obligatorio.';
    }
    return null;
  }

  String? _validateYear(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final year = int.tryParse(value.trim());
    if (year == null || year <= 0) {
      return 'Ingresa un año válido.';
    }
    return null;
  }

  String? _validatePositiveNumber(
    String? value, {
    required bool requiredField,
  }) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) {
      return requiredField ? 'Este campo es obligatorio.' : null;
    }

    final number = _parseNumber(input);
    if (number == null || !number.isFinite || number <= 0) {
      return 'Ingresa un valor numérico mayor que cero.';
    }
    return null;
  }

  double? _parseNumber(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }

  double? _optionalNumber(TextEditingController controller) {
    if (controller.text.trim().isEmpty) {
      return null;
    }
    return _parseNumber(controller.text);
  }

  void _saveProfile() {
    final isFormValid = _formKey.currentState!.validate();
    setState(() {
      _connectorError = _selectedConnectors.isEmpty
          ? 'Selecciona al menos un conector.'
          : null;
    });
    if (!isFormValid || _connectorError != null) {
      return;
    }

    final profile = VehicleProfile(
      brand: _brandController.text.trim(),
      model: _modelController.text.trim(),
      year: int.tryParse(_yearController.text.trim()),
      batteryCapacityKwh: _parseNumber(_batteryCapacityController.text)!,
      averageConsumptionKwhPer100Km: _parseNumber(_consumptionController.text)!,
      connectors: ConnectorType.values
          .where(_selectedConnectors.contains)
          .toList(),
      maxAcChargingPowerKw: _optionalNumber(_acPowerController),
      maxDcChargingPowerKw: _optionalNumber(_dcPowerController),
      otherConnectorName: _hasOtherConnector
          ? _otherConnectorController.text.trim()
          : null,
    );

    Navigator.of(context).pop(profile);
  }
}
