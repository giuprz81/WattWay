// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/emergency_charging_candidate.dart';
import '../../domain/entities/station_connector.dart';

/// Displays a source-evaluated observation without implying future operation.
class AvailabilityObservationIndicator extends StatelessWidget {
  const AvailabilityObservationIndicator({
    super.key,
    required this.availability,
    required this.observedAt,
    required this.scope,
  });

  final ConnectorAvailability availability;
  final DateTime? observedAt;
  final EmergencyChargingAvailabilityScope? scope;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUnknown = availability == ConnectorAvailability.unknown;
    final color =
        isUnknown || availability == ConnectorAvailability.outOfService
        ? colors.tertiary
        : colors.primary;
    final title = switch (availability) {
      ConnectorAvailability.unknown => 'Disponibilidad desconocida',
      ConnectorAvailability.available => 'Disponible según observación',
      ConnectorAvailability.occupied => 'Ocupado según observación',
      ConnectorAvailability.outOfService =>
        'Fuera de servicio según observación',
    };

    return Container(
      key: const ValueKey('availability-observation-indicator'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isUnknown
                    ? Icons.help_outline_rounded
                    : availability == ConnectorAvailability.available
                    ? Icons.check_circle_outline_rounded
                    : Icons.warning_amber_rounded,
                color: color,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (!isUnknown) ...[
            const SizedBox(height: 5),
            Text('Alcance: ${_scopeLabel(scope)}'),
            Text(
              observedAt == null
                  ? 'Fecha de observación no disponible'
                  : 'Observado: ${_formatUtc(observedAt!)} UTC',
            ),
          ] else ...[
            const SizedBox(height: 5),
            const Text(
              'No hay una observación que Domain pueda presentar como '
              'verificada y vigente.',
            ),
          ],
          const SizedBox(height: 5),
          Text(
            'Es una observación registrada, no una garantía de disponibilidad '
            'cuando llegues.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

String _scopeLabel(EmergencyChargingAvailabilityScope? scope) =>
    switch (scope) {
      EmergencyChargingAvailabilityScope.station => 'establecimiento',
      EmergencyChargingAvailabilityScope.compatibleConnectors =>
        'conectores compatibles',
      null => 'no especificado',
    };

String _formatUtc(DateTime date) {
  final utc = date.toUtc();
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(utc.day)}/${twoDigits(utc.month)}/${utc.year} '
      '${twoDigits(utc.hour)}:${twoDigits(utc.minute)}';
}
